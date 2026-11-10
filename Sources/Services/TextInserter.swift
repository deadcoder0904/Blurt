import AppKit

enum TextInserter {
    static func insert(body: String, deleting count: Int) {
        let pasteboard = NSPasteboard.general
        let archived = pasteboard.pasteboardItems?.map { item in
            item.types.compactMap { type -> (NSPasteboard.PasteboardType, Data)? in
                guard let data = item.data(forType: type) else { return nil }
                return (type, data)
            }
        } ?? []
        pasteboard.clearContents()
        pasteboard.setString(body, forType: .string)
        let changeCount = pasteboard.changeCount

        DispatchQueue.global(qos: .userInitiated).async {
            postDelete(count: max(count, 0))
            usleep(30_000)
            postCommandV()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                let pasteboard = NSPasteboard.general
                guard pasteboard.changeCount == changeCount else { return }
                pasteboard.clearContents()
                let items = archived.map { pairs -> NSPasteboardItem in
                    let item = NSPasteboardItem()
                    for (type, data) in pairs {
                        item.setData(data, forType: type)
                    }
                    return item
                }
                if !items.isEmpty {
                    pasteboard.writeObjects(items)
                }
            }
        }
    }

    private static func postDelete(count: Int) {
        let source = CGEventSource(stateID: .hidSystemState)
        for _ in 0..<count {
            guard let down = CGEvent(keyboardEventSource: source, virtualKey: 51, keyDown: true),
                  let up = CGEvent(keyboardEventSource: source, virtualKey: 51, keyDown: false)
            else { continue }
            down.post(tap: .cghidEventTap)
            up.post(tap: .cghidEventTap)
            usleep(1_500)
        }
    }

    private static func postCommandV() {
        let source = CGEventSource(stateID: .hidSystemState)
        guard let down = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: false)
        else { return }
        down.flags = .maskCommand
        up.flags = .maskCommand
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
    }
}
