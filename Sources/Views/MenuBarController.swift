import AppKit
import Defaults
import KeyboardShortcuts

@MainActor
final class MenuBarController: NSObject, NSMenuDelegate {
    private var statusItem: NSStatusItem?
    private let statusMenu = NSMenu()
    private var enabledTask: Task<Void, Never>?

    func install() {
        UserDefaults.standard.set(true, forKey: "NSStatusItem Visible Blurt")
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.autosaveName = "Blurt"
        item.isVisible = true
        statusMenu.autoenablesItems = false
        statusMenu.delegate = self
        item.menu = statusMenu
        if let button = item.button {
            button.image = MenuBarIcon.image
            button.imagePosition = .imageOnly
            button.title = ""
            button.toolTip = "Blurt"
            button.setAccessibilityIdentifier("Blurt")
            button.setAccessibilityTitle("Blurt")
            button.appearsDisabled = !Defaults[.enabled]
        }
        statusItem = item
        enabledTask = Task { @MainActor [weak self] in
            for await enabled in Defaults.updates(.enabled) {
                self?.statusItem?.button?.appearsDisabled = !enabled
            }
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.autoenablesItems = false
        menu.removeAllItems()
        let enabled = Defaults[.enabled]
        let toggleItem = item(
            enabled ? "Turn Blurt Off" : "Turn Blurt On",
            symbol: enabled ? "pause.circle" : "play.circle",
            action: #selector(toggleEnabled)
        )
        toggleItem.setShortcut(for: .toggleBlurt)
        menu.addItem(toggleItem)
        menu.addItem(.separator())
        let snippetsItem = item("Snippets…", symbol: "text.cursor", action: #selector(showSnippets))
        snippetsItem.setShortcut(for: .showSnippets)
        menu.addItem(snippetsItem)
        menu.addItem(item("Settings…", symbol: "gearshape", action: #selector(showSettings), key: ","))
        menu.addItem(.separator())
        menu.addItem(item("Quit Blurt", symbol: "power", action: #selector(quit), key: "q"))
    }

    func menuWillOpen(_ menu: NSMenu) {
        KeyboardShortcuts.isEnabled = false
    }

    func menuDidClose(_ menu: NSMenu) {
        KeyboardShortcuts.isEnabled = true
    }

    @objc private func toggleEnabled() {
        Defaults[.enabled].toggle()
        ExpansionController.shared.refreshConfig()
    }

    @objc private func showSnippets() {
        (NSApp.delegate as? AppDelegate)?.showSnippets()
    }

    @objc private func showSettings() {
        (NSApp.delegate as? AppDelegate)?.showSettings()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    private func item(_ title: String, symbol: String, action: Selector, key: String = "") -> NSMenuItem {
        let menuItem = NSMenuItem(title: title, action: action, keyEquivalent: key)
        menuItem.target = self
        menuItem.isEnabled = true
        let config = NSImage.SymbolConfiguration(pointSize: 13, weight: .medium)
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: title)?.withSymbolConfiguration(config)
        image?.isTemplate = true
        menuItem.image = image
        return menuItem
    }
}
