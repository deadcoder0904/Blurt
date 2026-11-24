import AppKit
import Defaults

final class ExpansionController: NSObject, @unchecked Sendable {
    static let shared = ExpansionController()

    private(set) var isTapInstalled = false
    private var engine = TypingEngine()
    private var config = TypingConfig()
    private var configUpdatesTask: Task<Void, Never>?
    private var panel: SuggestionPanel?
    private var activeCaret: CGRect?
    private var activeWindow: CGRect?
    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var retryTimer: Timer?
    private var mouseMonitor: Any?
    private var appSwitchObserver: NSObjectProtocol?
    private var isInserting = false

    private override init() {
        super.init()
        configUpdatesTask = Task { @MainActor [weak self] in
            for await _ in Defaults.updates([
                .enabled,
                .triggerPrefix,
                .expansionKeyCode,
                .suggestionsEnabled,
                .suggestionLimit,
                .snippets
            ]) {
                self?.refreshConfig()
            }
        }
    }

    func start() {
        refreshConfig()
        watchClicks()
        watchAppSwitches()
        guard tap == nil else { return }
        if installTap() {
            retryTimer?.invalidate()
            retryTimer = nil
            return
        }
        guard retryTimer == nil else { return }
        let timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] timer in
            guard let self else {
                timer.invalidate()
                return
            }
            if self.installTap() {
                timer.invalidate()
                self.retryTimer = nil
            }
        }
        timer.tolerance = 0.25
        retryTimer = timer
    }

    @discardableResult
    private func installTap() -> Bool {
        guard tap == nil else { return true }
        let mask = (1 << CGEventType.keyDown.rawValue)
            | (1 << CGEventType.leftMouseDown.rawValue)
            | (1 << CGEventType.rightMouseDown.rawValue)
            | (1 << CGEventType.otherMouseDown.rawValue)
        let callback: CGEventTapCallBack = { _, type, event, userInfo in
            guard let userInfo else { return Unmanaged.passUnretained(event) }
            let controller = Unmanaged<ExpansionController>.fromOpaque(userInfo).takeUnretainedValue()
            return controller.handle(type: type, event: event)
        }
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(mask),
            callback: callback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            isTapInstalled = false
            return false
        }
        self.tap = tap
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        isTapInstalled = true
        return true
    }

    func refreshConfig() {
        let oldPrefix = config.prefix
        let newPrefix = Defaults[.triggerPrefix].isEmpty ? "/" : Defaults[.triggerPrefix]
        config = TypingConfig(
            enabled: Defaults[.enabled],
            prefix: newPrefix,
            expansionKeyCode: Defaults[.expansionKeyCode],
            suggestionsEnabled: Defaults[.suggestionsEnabled],
            suggestionLimit: max(1, min(Defaults[.suggestionLimit], 20)),
            snippets: Defaults[.snippets]
        )
        if !config.enabled || oldPrefix != newPrefix {
            engine.clear()
        }
        syncPanel()
    }

    func dismiss() {
        engine.clear()
        hidePanel()
    }

    private func choose(_ index: Int) {
        guard let command = engine.choose(index: index, prefix: config.prefix),
              case .expand(let deleteCount, let snippetID) = command
        else { return }
        performExpand(deleteCount: deleteCount, snippetID: snippetID)
    }

    private func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return Unmanaged.passUnretained(event)
        }
        if type == .leftMouseDown || type == .rightMouseDown || type == .otherMouseDown {
            let point = NSEvent.mouseLocation
            if let panel, panel.frame.contains(point) {
                return Unmanaged.passUnretained(event)
            }
            CaretLocator.recordClick(at: point)
            if engine.state.visible {
                dismiss()
            }
            return Unmanaged.passUnretained(event)
        }
        if isInserting || NSApp.isActive {
            if NSApp.isActive { dismiss() }
            return Unmanaged.passUnretained(event)
        }
        CaretLocator.prepareFrontmostApp()

        let wasVisible = engine.state.visible
        let command = engine.handle(
            classify(event),
            snippets: config.snippets,
            prefix: config.prefix,
            suggestionsEnabled: config.suggestionsEnabled,
            limit: config.suggestionLimit,
            enabled: config.enabled
        )
        switch command {
        case .pass:
            if !wasVisible && !engine.state.visible {
                let keyCode = Int(event.getIntegerValueField(.keyboardEventKeycode))
                CaretLocator.recordKey(
                    keyCode: keyCode,
                    flags: event.flags,
                    character: character(from: event)
                )
            }
            if engine.state.visible {
                DispatchQueue.main.async { [weak self] in
                    self?.syncPanel()
                }
            } else {
                syncPanel()
            }
            return Unmanaged.passUnretained(event)
        case .consume:
            syncPanel()
            return nil
        case .expand(let deleteCount, let snippetID):
            DispatchQueue.main.async { [weak self] in
                self?.performExpand(deleteCount: deleteCount, snippetID: snippetID)
            }
            return nil
        }
    }

    private func performExpand(deleteCount: Int, snippetID: UUID) {
        hidePanel()
        guard let snippet = config.snippets.first(where: { $0.id == snippetID }) else { return }
        isInserting = true
        TextInserter.insert(body: snippet.body, deleting: deleteCount)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            self?.isInserting = false
        }
    }

    private func syncPanel() {
        guard engine.state.visible else {
            hidePanel()
            return
        }
        let isOpening = (self.panel == nil)
        let panel = self.panel ?? SuggestionPanel()
        if isOpening {
            panel.listView.onChoose = { [weak self] index in
                self?.choose(index)
            }
            self.panel = panel
            watchClicks()
        }
        if isOpening || activeCaret == nil {
            if let location = CaretLocator.location() {
                activeCaret = location.caret
                activeWindow = location.window
            } else {
                let mouse = NSEvent.mouseLocation
                activeCaret = CGRect(origin: mouse, size: CGSize(width: 1, height: 18))
                activeWindow = nil
            }
        }
        let caret = activeCaret ?? CGRect(origin: NSEvent.mouseLocation, size: CGSize(width: 1, height: 18))
        panel.present(
            items: engine.state.suggestions,
            highlight: engine.state.highlight,
            prefix: config.prefix,
            caret: caret,
            window: activeWindow,
            expansionKeySymbol: expansionKeySymbol(for: config.expansionKeyCode)
        )
    }

    private func hidePanel() {
        panel?.orderOut(nil)
        panel = nil
        activeCaret = nil
        activeWindow = nil
    }

    private func expansionKeySymbol(for keyCode: Int) -> String {
        switch keyCode {
        case 48: return "⇥"
        case 36: return "↩"
        case 49: return "␣"
        default: return "⇥"
        }
    }

    private func watchClicks() {
        guard mouseMonitor == nil else { return }
        mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) { [weak self] _ in
            CaretLocator.recordClick(at: NSEvent.mouseLocation)
            if self?.engine.state.visible == true {
                self?.dismiss()
            }
        }
    }

    private func watchAppSwitches() {
        guard appSwitchObserver == nil else { return }
        appSwitchObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            CaretLocator.resetAnchor(preserveRecentClick: true)
            self?.dismiss()
        }
    }

    private func classify(_ event: CGEvent) -> TypingInput {
        let flags = event.flags
        if flags.contains(.maskCommand) || flags.contains(.maskControl) {
            return .dismiss
        }
        let keyCode = Int(event.getIntegerValueField(.keyboardEventKeycode))
        if keyCode == config.expansionKeyCode { return .expand }
        switch keyCode {
        case 51: return .backspace
        case 53: return .escape
        case 126: return .up
        case 125: return .down
        default:
            guard let character = character(from: event), !character.isNewline else { return .other }
            return .character(character)
        }
    }

    private func character(from event: CGEvent) -> Character? {
        var units = [UniChar](repeating: 0, count: 8)
        var length = 0
        event.keyboardGetUnicodeString(maxStringLength: 8, actualStringLength: &length, unicodeString: &units)
        guard length > 0 else { return nil }
        let string = String(utf16CodeUnits: units, count: length)
        guard let character = string.first, !character.isNewline else { return nil }
        return character
    }
}

private struct TypingConfig {
    var enabled = true
    var prefix = "/"
    var expansionKeyCode = 48
    var suggestionsEnabled = true
    var suggestionLimit = 8
    var snippets: [Snippet] = []
}
