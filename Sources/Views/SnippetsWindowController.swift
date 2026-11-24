import AppKit
import SwiftUI

@MainActor
final class SnippetsWindowController: NSObject, NSWindowDelegate {
    static let shared = SnippetsWindowController()

    private var window: NSWindow?

    var isVisible: Bool {
        window?.isVisible == true
    }

    func show() {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        let window = self.window ?? makeWindow()
        self.window = window
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
    }

    func windowWillClose(_ notification: Notification) {
        window = nil
        (NSApp.delegate as? AppDelegate)?.refreshActivationPolicy()
    }

    private func makeWindow() -> NSWindow {
        let host = NSHostingController(rootView: SnippetsView().environment(SnippetStore.shared))
        let window = NSWindow(contentViewController: host)
        window.title = "Snippets"
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.setContentSize(NSSize(width: 780, height: 520))
        window.minSize = NSSize(width: 640, height: 420)
        window.titlebarAppearsTransparent = true
        window.titlebarSeparatorStyle = .line
        window.backgroundColor = Palette.windowBackgroundNSColor
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        return window
    }
}
