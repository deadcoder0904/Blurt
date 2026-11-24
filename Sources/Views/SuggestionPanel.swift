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

    func present(
        items: [Snippet],
        highlight: Int,
        prefix: String,
        caret: CGRect,
        window: CGRect?,
        expansionKeySymbol: String = "⇥"
    ) {
        listView.items = items
        listView.highlight = highlight
        listView.prefix = prefix
        listView.expansionKeySymbol = expansionKeySymbol
        let size = NSSize(
            width: SuggestionListView.width,
            height: SuggestionListView.panelHeight(for: items.count)
        )
        let caretPoint = CGPoint(x: caret.midX, y: caret.midY)
        let screen = NSScreen.screens.first { $0.frame.contains(caretPoint) }
            ?? NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) }
            ?? NSScreen.main
            ?? NSScreen.screens.first
        let screenBounds = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 800, height: 600)
        let frame = SuggestionPlacement.frame(
            caret: caret,
            panelSize: size,
            screen: screenBounds,
            window: window
        )
        setFrame(frame, display: true)
        invalidateShadow()
        listView.needsDisplay = true
        orderFrontRegardless()
    }
}

final class SuggestionListView: NSView {
    static let cornerRadius: CGFloat = 11
    static let rowCornerRadius: CGFloat = 6
    static let rowHeight: CGFloat = 30
    static let rowSpacing: CGFloat = 2
    static let verticalPadding: CGFloat = 6
    static let horizontalPadding: CGFloat = 6
    static let footerHeight: CGFloat = 26
    static let width: CGFloat = 400

    static func panelHeight(for count: Int) -> CGFloat {
        guard count > 0 else { return 0 }
        let rowsHeight = CGFloat(count) * rowHeight
        let gapsHeight = CGFloat(max(0, count - 1)) * rowSpacing
        return verticalPadding * 2 + rowsHeight + gapsHeight + footerHeight
    }

    var items: [Snippet] = [] {
        didSet {
            if let hoveredRow, !items.indices.contains(hoveredRow) {
                self.hoveredRow = nil
            }
        }
    }
    var highlight = 0
    var prefix = "/"
    var expansionKeySymbol = "⇥"
    var onChoose: ((Int) -> Void)?

    private var hoveredRow: Int?
    private var trackingArea: NSTrackingArea?

    override var isFlipped: Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea {
            removeTrackingArea(trackingArea)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingArea = area
    }

    override func mouseMoved(with event: NSEvent) {
        let location = convert(event.locationInWindow, from: nil)
        let nextHover = rowIndex(at: location)
        if nextHover != hoveredRow {
            hoveredRow = nextHover
            needsDisplay = true
        }
    }

    override func mouseExited(with event: NSEvent) {
        if hoveredRow != nil {
            hoveredRow = nil
            needsDisplay = true
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        let isDark = effectiveAppearance.bestMatch(
            from: [.darkAqua, .vibrantDark, .accessibilityHighContrastDarkAqua]
        ) != nil
        drawBackground(isDark: isDark)
        for (index, item) in items.enumerated() {
            let rowY = Self.verticalPadding + CGFloat(index) * (Self.rowHeight + Self.rowSpacing)
            let row = NSRect(
                x: Self.horizontalPadding,
                y: rowY,
                width: bounds.width - Self.horizontalPadding * 2,
                height: Self.rowHeight
            )
            guard row.intersects(dirtyRect) else { continue }
            drawRow(
                item: item,
                in: row,
                selected: index == highlight,
                hovered: index == hoveredRow && index != highlight,
                isDark: isDark
            )
        }
        drawFooter(isDark: isDark)
        drawBorder(isDark: isDark)
    }

    private func drawBackground(isDark: Bool) {
        let panelPath = NSBezierPath(
            roundedRect: bounds,
            xRadius: Self.cornerRadius,
            yRadius: Self.cornerRadius
        )
        let tint = isDark
            ? NSColor(srgbRed: 0.102, green: 0.102, blue: 0.118, alpha: 0.72)
            : NSColor(srgbRed: 0.965, green: 0.965, blue: 0.976, alpha: 0.72)
        tint.setFill()
        panelPath.fill()
    }

    private func drawBorder(isDark: Bool) {
        let borderRect = bounds.insetBy(dx: 0.5, dy: 0.5)
        let borderPath = NSBezierPath(
            roundedRect: borderRect,
            xRadius: Self.cornerRadius - 0.5,
            yRadius: Self.cornerRadius - 0.5
        )
        borderPath.lineWidth = 1
        let strokeColor = isDark
            ? NSColor(white: 1, alpha: 0.12)
            : NSColor(white: 0, alpha: 0.10)
        strokeColor.setStroke()
        borderPath.stroke()
    }

    private func drawRow(item: Snippet, in row: NSRect, selected: Bool, hovered: Bool, isDark: Bool) {
        if selected {
            let rowPath = NSBezierPath(
                roundedRect: row,
                xRadius: Self.rowCornerRadius,
                yRadius: Self.rowCornerRadius
            )
            NSColor.controlAccentColor.setFill()
            rowPath.fill()
        } else if hovered {
            let rowPath = NSBezierPath(
                roundedRect: row,
                xRadius: Self.rowCornerRadius,
                yRadius: Self.rowCornerRadius
            )
            let hoverFill = isDark ? NSColor(white: 1, alpha: 0.06) : NSColor(white: 0, alpha: 0.045)
            hoverFill.setFill()
            rowPath.fill()
        }

        let contentX = row.minX + 10
        let rightReserved: CGFloat = selected ? 36 : 10

        let prefixColor = selected
            ? NSColor.white.withAlphaComponent(0.75)
            : (isDark ? NSColor(white: 1, alpha: 0.45) : NSColor(white: 0, alpha: 0.42))
        let triggerColor = selected ? NSColor.white : NSColor.labelColor
        let previewColor = selected ? NSColor.white.withAlphaComponent(0.84) : NSColor.secondaryLabelColor

        let triggerFont = NSFont.monospacedSystemFont(ofSize: 12, weight: .semibold)
        let titleAttr = NSMutableAttributedString(
            string: prefix,
            attributes: [
                .font: triggerFont,
                .foregroundColor: prefixColor,
                .paragraphStyle: paragraph
            ]
        )
        titleAttr.append(
            NSAttributedString(
                string: item.trigger,
                attributes: [
                    .font: triggerFont,
                    .foregroundColor: triggerColor,
                    .paragraphStyle: paragraph
                ]
            )
        )

        let measuredTitleWidth = ceil(titleAttr.size().width) + 2
        let maxTitleWidth = floor((row.width - 20) * 0.46)
        let titleWidth = min(measuredTitleWidth, maxTitleWidth)
        let titleHeight = ceil(titleAttr.size().height)
        let titleY = row.minY + floor((row.height - titleHeight) / 2)
        titleAttr.draw(in: NSRect(x: contentX, y: titleY, width: titleWidth, height: titleHeight))

        let previewX = contentX + titleWidth + 10
        let previewMaxX = row.maxX - rightReserved
        let previewWidth = previewMaxX - previewX
        if previewWidth > 16 {
            let previewText = item.body
                .replacingOccurrences(of: "\n", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines) as NSString
            let previewAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 11.5),
                .foregroundColor: previewColor,
                .paragraphStyle: paragraph
            ]
            let previewHeight = ceil(previewText.size(withAttributes: previewAttrs).height)
            let previewY = row.minY + floor((row.height - previewHeight) / 2)
            previewText.draw(
                in: NSRect(x: previewX, y: previewY, width: previewWidth, height: previewHeight),
                withAttributes: previewAttrs
            )
        }

        if selected {
            drawKeycap(in: row)
        }
    }

    private func drawKeycap(in row: NSRect) {
        let symbol = expansionKeySymbol as NSString
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 10.5, weight: .medium),
            .foregroundColor: NSColor.white
        ]
        let size = symbol.size(withAttributes: attrs)
        let keyWidth: CGFloat = 20
        let keyHeight: CGFloat = 18
        let keyRect = NSRect(
            x: row.maxX - 28,
            y: row.minY + (row.height - keyHeight) / 2,
            width: keyWidth,
            height: keyHeight
        )
        let keyPath = NSBezierPath(roundedRect: keyRect, xRadius: 4, yRadius: 4)
        NSColor.white.withAlphaComponent(0.22).setFill()
        keyPath.fill()
        symbol.draw(
            at: NSPoint(
                x: keyRect.minX + (keyRect.width - size.width) / 2,
                y: keyRect.minY + (keyRect.height - size.height) / 2
            ),
            withAttributes: attrs
        )
    }

    private func drawFooter(isDark: Bool) {
        guard !items.isEmpty else { return }
        let footerY = bounds.height - Self.footerHeight
        let pxHeight = 1 / max(1, window?.backingScaleFactor ?? 1)
        let dividerColor = isDark ? NSColor(white: 1, alpha: 0.08) : NSColor(white: 0, alpha: 0.08)
        dividerColor.setFill()
        NSRect(x: 0, y: footerY, width: bounds.width, height: pxHeight).fill()

        let counterText = "\(min(highlight + 1, items.count))/\(items.count)" as NSString
        let counterAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .regular),
            .foregroundColor: NSColor.secondaryLabelColor
        ]
        let counterSize = counterText.size(withAttributes: counterAttrs)
        let counterX = bounds.width - 10 - counterSize.width
        let counterY = footerY + floor((Self.footerHeight - counterSize.height) / 2)
        counterText.draw(at: NSPoint(x: counterX, y: counterY), withAttributes: counterAttrs)

        let hintText = "↑↓ move  ·  \(expansionKeySymbol) insert  ·  esc close" as NSString
        let hintAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 10.5),
            .foregroundColor: NSColor.secondaryLabelColor,
            .paragraphStyle: paragraph
        ]
        let hintHeight = ceil(hintText.size(withAttributes: hintAttrs).height)
        let hintY = footerY + floor((Self.footerHeight - hintHeight) / 2)
        let hintWidth = max(40, counterX - 18)
        hintText.draw(
            in: NSRect(x: 10, y: hintY, width: hintWidth, height: hintHeight),
            withAttributes: hintAttrs
        )
    }

    override func mouseDown(with event: NSEvent) {
        let location = convert(event.locationInWindow, from: nil)
        guard let row = rowIndex(at: location) else { return }
        highlight = row
        needsDisplay = true
        onChoose?(row)
    }

    private func rowIndex(at location: NSPoint) -> Int? {
        guard location.x >= Self.horizontalPadding,
              location.x <= bounds.width - Self.horizontalPadding
        else { return nil }
        let relativeY = location.y - Self.verticalPadding
        let rowsHeight = CGFloat(items.count) * Self.rowHeight + CGFloat(max(0, items.count - 1)) * Self.rowSpacing
        guard relativeY >= 0, relativeY < rowsHeight else { return nil }
        let stride = Self.rowHeight + Self.rowSpacing
        let row = Int(relativeY / stride)
        let offsetInRow = relativeY - CGFloat(row) * stride
        guard offsetInRow <= Self.rowHeight, items.indices.contains(row) else { return nil }
        return row
    }

    private var paragraph: NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.lineBreakMode = .byTruncatingTail
        return style
    }
}
