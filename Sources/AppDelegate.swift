import AppKit
import Darwin
import Defaults
import Foundation
import KeyboardShortcuts
import Settings

extension KeyboardShortcuts.Name {
    static let showSnippets = Self("showSnippets", default: .init(.s, modifiers: [.control, .option]))
    static let toggleBlurt = Self("toggleBlurt", default: .init(.b, modifiers: [.control, .option]))
}

extension Settings.PaneIdentifier {
    static let general = Self("general")
    static let advanced = Self("advanced")
    static let snippets = Self("snippets")
    static let backup = Self("backup")
}

@main
enum BlurtMain {
    @MainActor private static var retainedDelegate: AppDelegate?
    private static var instanceLockFD: Int32 = -1

    private static func acquireSingleInstanceLock() -> Bool {
        let lockPath = "/tmp/app.blurt.Blurt.instance.lock"
        let fd = open(lockPath, O_CREAT | O_RDWR, 0o600)
        if fd >= 0 {
            if flock(fd, LOCK_EX | LOCK_NB) != 0 {
                close(fd)
                return false
            }
            instanceLockFD = fd
        }

        let currentPID = ProcessInfo.processInfo.processIdentifier
        if let bundleID = Bundle.main.bundleIdentifier {
            let others = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
                .filter { $0.processIdentifier != currentPID && !$0.isTerminated }
            if !others.isEmpty {
                return false
            }
        }
        return true
    }

    static func main() {
        guard acquireSingleInstanceLock() else {
            let currentPID = ProcessInfo.processInfo.processIdentifier
            let bundleID = Bundle.main.bundleIdentifier ?? "app.blurt.Blurt"
            if let existing = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
                .first(where: { $0.processIdentifier != currentPID && !$0.isTerminated }) {
                existing.activate()
            }
            Darwin.exit(0)
        }

        let app = NSApplication.shared
        let delegate = MainActor.assumeIsolated {
            let d = AppDelegate()
            retainedDelegate = d
            return d
        }
        app.delegate = delegate
        app.run()
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let menuBar = MenuBarController()
    private var settingsWindowController: SettingsWindowController?
    private var settingsCloseObserver: NSObjectProtocol?

    func applicationDidFinishLaunching(_ notification: Notification) {
        UserDefaults.standard.set(false, forKey: "NSQuitAlwaysKeepsWindows")
        UserDefaults.standard.removeObject(forKey: "NSToolbar Configuration SettingsToolbar")
        migrateConflictingShortcutsIfNeeded()
        setupMainMenu()
        _ = SnippetStore.shared
        menuBar.install()
        ExpansionController.shared.start()
        KeyboardShortcuts.onKeyUp(for: .showSnippets) { [weak self] in
            self?.showSnippets()
        }
        KeyboardShortcuts.onKeyUp(for: .toggleBlurt) {
            Defaults[.enabled].toggle()
            ExpansionController.shared.refreshConfig()
        }
        if !SystemPermissions.hasInputMonitoring {
            SystemPermissions.requestInputMonitoring()
        }
        if !SystemPermissions.hasAccessibility {
            SystemPermissions.requestAccessibility()
        }
        malloc_zone_pressure_relief(nil, 0)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showSnippets()
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    @objc func showSnippets() {
        openSettings(pane: .snippets)
    }

    @objc func showSettings() {
        openSettings(pane: .general)
    }

    func openSettings(pane: Settings.PaneIdentifier) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        let controller = settingsWindowController ?? makeSettings()
        settingsWindowController = controller
        controller.show(pane: pane)
        if let window = controller.window {
            window.titlebarAppearsTransparent = true
            window.titlebarSeparatorStyle = .line
            window.backgroundColor = Palette.windowBackgroundNSColor
            window.isOpaque = true
            window.makeKeyAndOrderFront(nil)
            window.orderFrontRegardless()
        }
        guard settingsCloseObserver == nil, let window = controller.window else { return }
        settingsCloseObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification,
            object: window,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if let observer = self.settingsCloseObserver {
                    NotificationCenter.default.removeObserver(observer)
                    self.settingsCloseObserver = nil
                }
                self.settingsWindowController = nil
                self.refreshActivationPolicy()
            }
        }
    }

    func refreshActivationPolicy() {
        let snippetsOpen = SnippetsWindowController.shared.isVisible
        let settingsOpen = settingsWindowController?.window?.isVisible == true
        if !snippetsOpen && !settingsOpen {
            NSApp.setActivationPolicy(.accessory)
            malloc_zone_pressure_relief(nil, 0)
        }
    }

    @objc private func quitClicked() {
        NSApplication.shared.terminate(nil)
    }

    private func migrateConflictingShortcutsIfNeeded() {
        let showShortcut = KeyboardShortcuts.getShortcut(for: .showSnippets)
        let toggleShortcut = KeyboardShortcuts.getShortcut(for: .toggleBlurt)
        if let showShortcut, showShortcut == toggleShortcut {
            KeyboardShortcuts.reset(.showSnippets)
            KeyboardShortcuts.reset(.toggleBlurt)
            Defaults[.enabled] = true
        }
    }

    private func setupMainMenu() {
        let mainMenu = NSMenu()

        // App menu
        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.autoenablesItems = false
        let snippetsItem = NSMenuItem(title: "Snippets…", action: #selector(showSnippets), keyEquivalent: "")
        snippetsItem.target = self
        snippetsItem.setShortcut(for: .showSnippets)
        appMenu.addItem(snippetsItem)
        let prefsItem = NSMenuItem(title: "Settings…", action: #selector(showSettings), keyEquivalent: ",")
        prefsItem.target = self
        appMenu.addItem(prefsItem)
        appMenu.addItem(.separator())
        let quitItem = NSMenuItem(title: "Quit Blurt", action: #selector(quitClicked), keyEquivalent: "q")
        quitItem.target = self
        appMenu.addItem(quitItem)
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)

        // Edit menu (enables Cmd+C, Cmd+V, Cmd+A, Undo/Redo in TextFields and TextEditors)
        let editMenuItem = NSMenuItem()
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenuItem.submenu = editMenu
        mainMenu.addItem(editMenuItem)

        // Window menu (enables Cmd+W)
        let windowMenuItem = NSMenuItem()
        let windowMenu = NSMenu(title: "Window")
        windowMenu.addItem(withTitle: "Close Window", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        windowMenuItem.submenu = windowMenu
        mainMenu.addItem(windowMenuItem)

        NSApplication.shared.mainMenu = mainMenu
    }

    private func makeSettings() -> SettingsWindowController {
        SettingsWindowController(
            panes: [
                Settings.Pane(
                    identifier: .general,
                    title: "General",
                    toolbarIcon: NSImage(systemSymbolName: "gearshape", accessibilityDescription: "General")!
                ) {
                    GeneralSettingsView()
                },
                Settings.Pane(
                    identifier: .advanced,
                    title: "Advanced",
                    toolbarIcon: NSImage(systemSymbolName: "gearshape.2", accessibilityDescription: "Advanced")!
                ) {
                    AdvancedSettingsView()
                },
                Settings.Pane(
                    identifier: .snippets,
                    title: "Snippets",
                    toolbarIcon: NSImage(systemSymbolName: "text.cursor", accessibilityDescription: "Snippets")!
                ) {
                    SnippetsView()
                        .environment(SnippetStore.shared)
                        .frame(width: 780, height: 520)
                },
                Settings.Pane(
                    identifier: .backup,
                    title: "Backup",
                    toolbarIcon: NSImage(systemSymbolName: "externaldrive", accessibilityDescription: "Backup")!
                ) {
                    BackupSettingsView()
                }
            ],
            hidesToolbarForSingleItem: false
        )
    }
}
