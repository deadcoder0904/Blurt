import CoreGraphics

enum SuggestionPlacement {
    static let margin: CGFloat = 14
    static let cornerClearance: CGFloat = 36
    static let gap: CGFloat = 8

    enum Side: Equatable {
        case above
        case below
    }

    static func frame(caret: CGRect, panelSize: CGSize, screen: CGRect, window: CGRect?) -> CGRect {
        let container = containerBounds(screen: screen, window: window, panelSize: panelSize)
        let side = side(caret: caret, panelHeight: panelSize.height, container: container)
        var origin = CGPoint(
            x: caret.minX + panelSize.width > container.maxX - margin
                ? caret.maxX - panelSize.width
                : caret.minX,
            y: side == .below ? caret.minY - gap - panelSize.height : caret.maxY + gap
        )

        let minX = container.minX + margin
        let maxX = container.maxX - margin - panelSize.width
        let minY = container.minY + margin
        let maxY = container.maxY - margin - panelSize.height

        origin.x = clamp(origin.x, min: minX, max: maxX, fallback: container.midX - panelSize.width / 2)
        origin.y = clamp(origin.y, min: minY, max: maxY, fallback: container.midY - panelSize.height / 2)

        let paddedCaret = caret.insetBy(dx: -4, dy: -4)

        let nearBottom = origin.y <= container.minY + cornerClearance
        let nearTop = origin.y + panelSize.height >= container.maxY - cornerClearance
        if nearBottom || nearTop {
            let tightMinX = container.minX + cornerClearance
            let tightMaxX = container.maxX - cornerClearance - panelSize.width
            if tightMaxX >= tightMinX {
                origin.x = min(max(origin.x, tightMinX), tightMaxX)
            }
        }

        let nearLeft = origin.x <= container.minX + cornerClearance
        let nearRight = origin.x + panelSize.width >= container.maxX - cornerClearance
        if nearLeft || nearRight {
            let tightMinY = container.minY + cornerClearance
            let tightMaxY = container.maxY - cornerClearance - panelSize.height
            if tightMaxY >= tightMinY {
                let candidateY = min(max(origin.y, tightMinY), tightMaxY)
                let candidateFrame = CGRect(x: origin.x, y: candidateY, width: panelSize.width, height: panelSize.height)
                if !candidateFrame.intersects(paddedCaret) {
                    origin.y = candidateY
                }
            }
        }

        if CGRect(origin: origin, size: panelSize).intersects(paddedCaret) {
            let spaceRight = (container.maxX - margin) - (caret.maxX + gap)
            let spaceLeft = (caret.minX - gap) - (container.minX + margin)
            let shiftedX = spaceRight >= spaceLeft
                ? caret.maxX + gap
                : caret.minX - gap - panelSize.width
            origin.x = clamp(shiftedX, min: minX, max: maxX, fallback: container.midX - panelSize.width / 2)
        }

        return CGRect(origin: origin, size: panelSize)
    }

    static func side(caret: CGRect, panelHeight: CGFloat, container: CGRect) -> Side {
        let needed = panelHeight + gap + margin
        let spaceBelow = caret.minY - container.minY
        let spaceAbove = container.maxY - caret.maxY
        if spaceBelow >= needed { return .below }
        if spaceAbove >= needed { return .above }
        return spaceBelow >= spaceAbove ? .below : .above
    }

    static func containerBounds(screen: CGRect, window: CGRect?, panelSize: CGSize) -> CGRect {
        screen
    }

    private static func clamp(_ value: CGFloat, min minValue: CGFloat, max maxValue: CGFloat, fallback: CGFloat) -> CGFloat {
        guard maxValue >= minValue else { return fallback }
        return Swift.min(Swift.max(value, minValue), maxValue)
    }
}
