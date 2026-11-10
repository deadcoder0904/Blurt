import AppKit

final class SuggestionPanel: NSPanel {
    let listView = SuggestionListView()

    init() {
        super.init(
            contentRect: NSRect(
                x: 0,
                y: 0,
                width: SuggestionListView.width,
                height: SuggestionListView.panelHeight(for: 1)
            ),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        isFloatingPanel = true
        level = .statusBar
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = true
        appearance = NSAppearance(named: .darkAqua)
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]

        let effect = NSVisualEffectView(frame: contentRect(forFrameRect: frame))
        effect.material = .popover
        effect.blendingMode = .behindWindow
        effect.state = .active
        effect.wantsLayer = true
        effect.layer?.cornerRadius = SuggestionListView.cornerRadius
        effect.layer?.masksToBounds = true
        effect.autoresizingMask = [.width, .height]
        listView.frame = effect.bounds
        listView.autoresizingMask = [.width, .height]
        effect.addSubview(listView)
        contentView = effect
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func present(items: [Snippet], highlight: Int, prefix: String, caret: CGRect, window: CGRect?) {
        listView.items = items
        listView.highlight = highlight
        listView.prefix = prefix
        let size = NSSize(
            width: SuggestionListView.width,
            height: SuggestionListView.panelHeight(for: items.count)
        )
        let screen = NSScreen.screens.first { $0.frame.contains(CGPoint(x: caret.midX, y: caret.midY)) } ?? NSScreen.main
        let screenBounds = screen?.visibleFrame ?? NSScreen.screens.first?.visibleFrame ?? NSRect(x: 0, y: 0, width: 800, height: 600)
        let frame = SuggestionPlacement.frame(
            caret: caret,
            panelSize: size,
            screen: screenBounds,
            window: window
        )
        setFrame(frame, display: true)
        listView.needsDisplay = true
        orderFrontRegardless()
    }
}

final class SuggestionListView: NSView {
    static let cornerRadius: CGFloat = 10
    static let rowCornerRadius: CGFloat = 6
    static let rowHeight: CGFloat = 44
    static let rowSpacing: CGFloat = 2
    static let verticalPadding: CGFloat = 6
    static let horizontalPadding: CGFloat = 6
    static let width: CGFloat = 380

    static func panelHeight(for count: Int) -> CGFloat {
        guard count > 0 else { return 0 }
        let rowsHeight = CGFloat(count) * rowHeight
        let gapsHeight = CGFloat(max(0, count - 1)) * rowSpacing
        return verticalPadding * 2 + rowsHeight + gapsHeight
    }

    var items: [Snippet] = []
    var highlight = 0
    var prefix = "/"
    var onChoose: ((Int) -> Void)?

    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        drawBackground()
        for (index, item) in items.enumerated() {
            let rowY = Self.verticalPadding + CGFloat(index) * (Self.rowHeight + Self.rowSpacing)
            let row = NSRect(
                x: Self.horizontalPadding,
                y: rowY,
                width: bounds.width - Self.horizontalPadding * 2,
                height: Self.rowHeight
            )
            guard row.intersects(dirtyRect) else { continue }
            drawRow(item: item, in: row, selected: index == highlight)
        }
        drawBorder()
    }

    private func drawBackground() {
        let panelPath = NSBezierPath(
            roundedRect: bounds,
            xRadius: Self.cornerRadius,
            yRadius: Self.cornerRadius
        )
        NSColor(srgbRed: 0.20, green: 0.205, blue: 0.22, alpha: 0.96).setFill()
        panelPath.fill()
    }

    private func drawBorder() {
        let borderRect = bounds.insetBy(dx: 0.5, dy: 0.5)
        let borderPath = NSBezierPath(
            roundedRect: borderRect,
            xRadius: Self.cornerRadius - 0.5,
            yRadius: Self.cornerRadius - 0.5
        )
        borderPath.lineWidth = 1
        NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.10).setStroke()
        borderPath.stroke()
    }

    private func drawRow(item: Snippet, in row: NSRect, selected: Bool) {
        if selected {
            let rowPath = NSBezierPath(
                roundedRect: row,
                xRadius: Self.rowCornerRadius,
                yRadius: Self.rowCornerRadius
            )
            NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.11).setFill()
            rowPath.fill()
        }

        let contentX = row.minX + 10
        let rightReserved: CGFloat = selected ? 34 : 10
        let textWidth = max(40, row.width - 10 - rightReserved)

        let primary = selected
            ? NSColor.white
            : NSColor(srgbRed: 0.92, green: 0.93, blue: 0.95, alpha: 1.0)
        let secondary = selected
            ? NSColor(srgbRed: 0.80, green: 0.82, blue: 0.86, alpha: 1.0)
            : NSColor(srgbRed: 0.62, green: 0.64, blue: 0.69, alpha: 1.0)

        let title = (prefix + item.trigger) as NSString
        let preview = item.body
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines) as NSString

        title.draw(
            in: NSRect(x: contentX, y: row.minY + 5, width: textWidth, height: 18),
            withAttributes: [
                .font: NSFont.systemFont(ofSize: 13, weight: .semibold),
                .foregroundColor: primary,
                .paragraphStyle: paragraph
            ]
        )
        preview.draw(
            in: NSRect(x: contentX, y: row.minY + 23, width: textWidth, height: 16),
            withAttributes: [
                .font: NSFont.systemFont(ofSize: 11.5),
                .foregroundColor: secondary,
                .paragraphStyle: paragraph
            ]
        )

        if selected {
            drawTabKey(in: row)
        }
    }

    private func drawTabKey(in row: NSRect) {
        let symbol = "⇥" as NSString
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 11, weight: .medium),
            .foregroundColor: NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.78)
        ]
        let size = symbol.size(withAttributes: attrs)
        let keySize: CGFloat = 20
        let keyRect = NSRect(
            x: row.maxX - keySize - 8,
            y: row.minY + (row.height - keySize) / 2,
            width: keySize,
            height: keySize
        )
        let keyPath = NSBezierPath(roundedRect: keyRect, xRadius: 4, yRadius: 4)
        NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.10).setFill()
        keyPath.fill()
        symbol.draw(
            at: NSPoint(
                x: keyRect.minX + (keyRect.width - size.width) / 2,
                y: keyRect.minY + (keyRect.height - size.height) / 2
            ),
            withAttributes: attrs
        )
    }

    override func mouseDown(with event: NSEvent) {
        let location = convert(event.locationInWindow, from: nil)
        let relativeY = location.y - Self.verticalPadding
        guard relativeY >= 0 else { return }
        let stride = Self.rowHeight + Self.rowSpacing
        let row = Int(relativeY / stride)
        let offsetInRow = relativeY - CGFloat(row) * stride
        guard offsetInRow <= Self.rowHeight, items.indices.contains(row) else { return }
        highlight = row
        needsDisplay = true
        onChoose?(row)
    }

    private var paragraph: NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.lineBreakMode = .byTruncatingTail
        return style
    }
}
