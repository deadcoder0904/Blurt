import CoreGraphics

enum SuggestionPlacement {
    static let margin: CGFloat = 12
    static let gap: CGFloat = 6

    enum Side: Equatable {
        case above
        case below
    }

    static func frame(caret: CGRect, panelSize: CGSize, screen: CGRect, window: CGRect?) -> CGRect {
        let container = containerBounds(screen: screen, window: window, panelSize: panelSize)
        let side = side(caret: caret, panelHeight: panelSize.height, container: container)
        var origin = CGPoint(
            x: caret.minX,
            y: side == .above ? caret.maxY + gap : caret.minY - gap - panelSize.height
        )
        let minX = container.minX + margin
        let maxX = container.maxX - margin - panelSize.width
        let minY = container.minY + margin
        let maxY = container.maxY - margin - panelSize.height
        if maxX >= minX {
            origin.x = min(max(origin.x, minX), maxX)
        } else {
            origin.x = container.midX - panelSize.width / 2
        }
        if maxY >= minY {
            origin.y = min(max(origin.y, minY), maxY)
        }
        return CGRect(origin: origin, size: panelSize)
    }

    static func side(caret: CGRect, panelHeight: CGFloat, container: CGRect) -> Side {
        let needed = panelHeight + gap + margin
        let spaceAbove = container.maxY - caret.maxY
        let spaceBelow = caret.minY - container.minY
        if spaceAbove >= needed { return .above }
        if spaceBelow >= needed { return .below }
        return spaceAbove >= spaceBelow ? .above : .below
    }

    static func containerBounds(screen: CGRect, window: CGRect?, panelSize: CGSize) -> CGRect {
        guard let window else { return screen }
        let intersection = screen.intersection(window)
        let neededHeight = panelSize.height + margin * 2 + gap
        let neededWidth = min(panelSize.width + margin * 2, screen.width)
        guard !intersection.isNull, !intersection.isEmpty,
              intersection.height >= neededHeight,
              intersection.width >= neededWidth
        else { return screen }
        return intersection
    }
}
