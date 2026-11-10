import AppKit
import ApplicationServices

enum CaretLocator {
    @_silgen_name("AXTextMarkerRangeCopyEndMarker")
    private static func copyEndMarker(_ range: CFTypeRef) -> CFTypeRef?

    private static var preparedPID: pid_t = 0
    private static var anchorPoint: CGPoint?
    private static var charOffsetX: CGFloat = 0
    private static var lineOffsetY: CGFloat = 0

    static func recordClick(at point: CGPoint) {
        anchorPoint = point
        charOffsetX = 0
        lineOffsetY = 0
    }

    static func recordKey(keyCode: Int, flags: CGEventFlags, character: Character?) {
        if flags.contains(.maskControl) {
            return
        }
        if anchorPoint == nil {
            anchorPoint = NSEvent.mouseLocation
            charOffsetX = 0
            lineOffsetY = 0
        }
        if flags.contains(.maskCommand) {
            switch keyCode {
            case 125:
                lineOffsetY -= 800
                charOffsetX = 0
            case 126:
                lineOffsetY += 800
                charOffsetX = 0
            case 123:
                charOffsetX = 0
            default:
                break
            }
            return
        }
        switch keyCode {
        case 51:
            charOffsetX = max(-400, charOffsetX - 8)
        case 36, 76:
            lineOffsetY -= 20
            charOffsetX = 0
        case 115:
            charOffsetX = 0
        case 116:
            lineOffsetY += 300
        case 119:
            lineOffsetY -= 600
        case 121:
            lineOffsetY -= 300
        case 123:
            charOffsetX = max(-400, charOffsetX - 8)
        case 124:
            charOffsetX = min(800, charOffsetX + 8)
        case 126:
            lineOffsetY += 20
        case 125:
            lineOffsetY -= 20
        default:
            if character != nil {
                charOffsetX = min(800, charOffsetX + 8)
            }
        }
    }

    static func prepareFrontmostApp() {
        guard let app = NSWorkspace.shared.frontmostApplication else { return }
        let pid = app.processIdentifier
        guard pid != preparedPID else { return }
        preparedPID = pid
        let appElement = AXUIElementCreateApplication(pid)
        AXUIElementSetAttributeValue(appElement, "AXManualAccessibility" as CFString, kCFBooleanTrue)
        AXUIElementSetAttributeValue(appElement, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue)
    }

    static func location() -> (caret: CGRect, window: CGRect?)? {
        prepareFrontmostApp()
        let system = AXUIElementCreateSystemWide()
        var focusedRef: CFTypeRef?
        let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier
        let appElement = pid.map { AXUIElementCreateApplication($0) }
        if AXUIElementCopyAttributeValue(system, kAXFocusedUIElementAttribute as CFString, &focusedRef) != .success,
           let appElement {
            AXUIElementCopyAttributeValue(appElement, kAXFocusedUIElementAttribute as CFString, &focusedRef)
        }
        let focused = focusedRef.map { $0 as! AXUIElement }
        let window = resolveWindowFrame(focused: focused, appElement: appElement, pid: pid)

        if let focused, let caret = boundsForSelection(of: focused, window: window) {
            updateAnchor(from: caret)
            return (caret, window)
        }
        if let appElement, let webCaret = boundsFromWebArea(appElement: appElement) {
            updateAnchor(from: webCaret.caret)
            return (webCaret.caret, webCaret.window ?? window)
        }
        let caret = fallbackCaret(window: window)
        return (caret, window)
    }

    private static func updateAnchor(from caret: CGRect) {
        anchorPoint = CGPoint(x: caret.minX, y: caret.minY)
        charOffsetX = 0
        lineOffsetY = 0
    }

    private static func fallbackCaret(window: CGRect?) -> CGRect {
        if let anchor = anchorPoint {
            let rawPoint = CGPoint(x: anchor.x + charOffsetX, y: anchor.y + lineOffsetY)
            if let window {
                if window.insetBy(dx: -16, dy: -16).contains(anchor) {
                    let clamped = clampPoint(rawPoint, in: window)
                    anchorPoint = clamped
                    charOffsetX = 0
                    lineOffsetY = 0
                    return CGRect(x: clamped.x, y: clamped.y, width: 1, height: 18)
                }
            } else {
                return CGRect(x: rawPoint.x, y: rawPoint.y, width: 1, height: 18)
            }
        }

        let mouse = NSEvent.mouseLocation
        if let window {
            let clamped = clampPoint(mouse, in: window)
            anchorPoint = clamped
            charOffsetX = 0
            lineOffsetY = 0
            return CGRect(x: clamped.x, y: clamped.y, width: 1, height: 18)
        }
        return CGRect(origin: mouse, size: CGSize(width: 1, height: 18))
    }

    private static func clampPoint(_ point: CGPoint, in window: CGRect) -> CGPoint {
        let safe = window.insetBy(dx: 6, dy: 6)
        guard safe.width > 0, safe.height > 0 else { return point }
        return CGPoint(
            x: min(max(point.x, safe.minX), safe.maxX),
            y: min(max(point.y, safe.minY), safe.maxY)
        )
    }

    private static func boundsFromWebArea(appElement: AXUIElement) -> (caret: CGRect, window: CGRect?)? {
        var windowRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(appElement, kAXFocusedWindowAttribute as CFString, &windowRef) == .success,
              let windowRef
        else { return nil }
        let windowElement = windowRef as! AXUIElement
        let window = elementFrame(of: windowElement)
        guard let webArea = findWebArea(in: windowElement, depth: 0) else { return nil }
        var markerRangeRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(webArea, "AXSelectedTextMarkerRange" as CFString, &markerRangeRef) == .success,
              let markerRangeRef
        else { return nil }

        if let endMarker = copyEndMarker(markerRangeRef) {
            var targetRef: CFTypeRef?
            if AXUIElementCopyParameterizedAttributeValue(
                webArea,
                "AXUIElementForTextMarker" as CFString,
                endMarker,
                &targetRef
            ) == .success, let targetRef {
                let targetElement = targetRef as! AXUIElement
                if let caret = boundsForSelection(of: targetElement, window: window) {
                    return (caret, window)
                }
            }
        }

        var boundsRef: CFTypeRef?
        if AXUIElementCopyParameterizedAttributeValue(
            webArea,
            "AXBoundsForTextMarkerRange" as CFString,
            markerRangeRef,
            &boundsRef
        ) == .success, let boundsRef, let caret = rect(from: boundsRef),
           isValidCaret(caret, window: window) {
            return (caret, window)
        }
        return nil
    }

    private static func findWebArea(in element: AXUIElement, depth: Int) -> AXUIElement? {
        if depth > 12 { return nil }
        var roleRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &roleRef) == .success,
           (roleRef as? String) == "AXWebArea" {
            return element
        }
        var childrenRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &childrenRef) == .success,
              let children = childrenRef as? [AXUIElement]
        else { return nil }
        for child in children {
            if let found = findWebArea(in: child, depth: depth + 1) {
                return found
            }
        }
        return nil
    }

    private static func boundsForSelection(of element: AXUIElement, window: CGRect?) -> CGRect? {
        if let markerBounds = boundsForTextMarkerSelection(of: element),
           isValidCaret(markerBounds, window: window) {
            return markerBounds
        }
        if let rangeBounds = boundsForRangeSelection(of: element),
           isValidCaret(rangeBounds, window: window) {
            return rangeBounds
        }
        if isTextInputElement(element),
           let elementBounds = elementFrame(of: element),
           isValidElementFallback(elementBounds, window: window) {
            return CGRect(
                x: elementBounds.minX + 12,
                y: elementBounds.minY + 8,
                width: 1,
                height: min(max(elementBounds.height - 16, 16), 24)
            )
        }
        return nil
    }

    private static func isTextInputElement(_ element: AXUIElement) -> Bool {
        guard let role = role(of: element) else { return false }
        return role == "AXTextField"
            || role == "AXTextArea"
            || role == "AXSearchField"
            || role == "AXComboBox"
    }

    private static func role(of element: AXUIElement) -> String? {
        var roleRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &roleRef) == .success else {
            return nil
        }
        return roleRef as? String
    }

    private static func boundsForTextMarkerSelection(of element: AXUIElement) -> CGRect? {
        var markerRangeRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, "AXSelectedTextMarkerRange" as CFString, &markerRangeRef) == .success,
              let markerRangeRef
        else { return nil }
        var boundsRef: CFTypeRef?
        guard AXUIElementCopyParameterizedAttributeValue(
            element,
            "AXBoundsForTextMarkerRange" as CFString,
            markerRangeRef,
            &boundsRef
        ) == .success, let boundsRef else { return nil }
        return rect(from: boundsRef)
    }

    private static func boundsForRangeSelection(of element: AXUIElement) -> CGRect? {
        var rangeRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &rangeRef) == .success,
              let rangeRef
        else { return nil }
        var boundsRef: CFTypeRef?
        if AXUIElementCopyParameterizedAttributeValue(
            element,
            kAXBoundsForRangeParameterizedAttribute as CFString,
            rangeRef,
            &boundsRef
        ) == .success, let boundsRef, let resolved = rect(from: boundsRef),
           resolved.height > 0 || resolved.width > 0 {
            return resolved
        }
        if let axRange = axValue(rangeRef) {
            var cfRange = CFRange(location: 0, length: 0)
            if AXValueGetValue(axRange, .cfRange, &cfRange), cfRange.length == 0 {
                var neighbor = CFRange(location: max(0, cfRange.location - 1), length: 1)
                if let neighborValue = AXValueCreate(.cfRange, &neighbor) {
                    var neighborBoundsRef: CFTypeRef?
                    if AXUIElementCopyParameterizedAttributeValue(
                        element,
                        kAXBoundsForRangeParameterizedAttribute as CFString,
                        neighborValue,
                        &neighborBoundsRef
                    ) == .success, let neighborBoundsRef, let resolved = rect(from: neighborBoundsRef) {
                        return resolved
                    }
                }
            }
        }
        return nil
    }

    private static func isValidCaret(_ caret: CGRect, window: CGRect?) -> Bool {
        guard caret.origin.x.isFinite, caret.origin.y.isFinite,
              caret.width.isFinite, caret.height.isFinite
        else { return false }
        if caret.width == 0 && caret.height == 0 {
            return false
        }
        if caret.height <= 0 || caret.height > 120 {
            return false
        }
        if let window {
            let expandedWindow = window.insetBy(dx: -40, dy: -40)
            let point = CGPoint(x: caret.minX, y: caret.midY)
            if !expandedWindow.contains(point) {
                return false
            }
        }
        return true
    }

    private static func isValidElementFallback(_ frame: CGRect, window: CGRect?) -> Bool {
        guard frame.width > 10, frame.height > 10, frame.height <= 240 else { return false }
        if let window {
            return window.insetBy(dx: -20, dy: -20).intersects(frame)
        }
        return true
    }

    private static func elementFrame(of element: AXUIElement) -> CGRect? {
        var positionRef: CFTypeRef?
        var sizeRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXPositionAttribute as CFString, &positionRef) == .success,
              AXUIElementCopyAttributeValue(element, kAXSizeAttribute as CFString, &sizeRef) == .success,
              let positionRef, let sizeRef
        else { return nil }
        var point = CGPoint.zero
        var size = CGSize.zero
        guard let position = Self.axValue(positionRef), let sizeValue = Self.axValue(sizeRef),
              AXValueGetValue(position, .cgPoint, &point), AXValueGetValue(sizeValue, .cgSize, &size)
        else { return nil }
        return cocoaRect(fromTopLeft: CGRect(origin: point, size: size))
    }

    private static func resolveWindowFrame(
        focused: AXUIElement?,
        appElement: AXUIElement?,
        pid: pid_t?
    ) -> CGRect? {
        if let focused {
            if role(of: focused) == "AXWindow", let frame = elementFrame(of: focused) {
                return frame
            }
            var windowRef: CFTypeRef?
            if AXUIElementCopyAttributeValue(focused, kAXWindowAttribute as CFString, &windowRef) == .success,
               let windowRef,
               let frame = elementFrame(of: windowRef as! AXUIElement) {
                return frame
            }
        }
        if let appElement {
            var windowRef: CFTypeRef?
            if AXUIElementCopyAttributeValue(appElement, kAXFocusedWindowAttribute as CFString, &windowRef) == .success,
               let windowRef,
               let frame = elementFrame(of: windowRef as! AXUIElement) {
                return frame
            }
            if AXUIElementCopyAttributeValue(appElement, kAXMainWindowAttribute as CFString, &windowRef) == .success,
               let windowRef,
               let frame = elementFrame(of: windowRef as! AXUIElement) {
                return frame
            }
        }
        if let pid {
            return cgWindowFrame(for: pid)
        }
        return nil
    }

    private static func cgWindowFrame(for pid: pid_t) -> CGRect? {
        guard let list = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[String: Any]] else {
            return nil
        }
        for info in list {
            guard let ownerPID = info[kCGWindowOwnerPID as String] as? pid_t,
                  ownerPID == pid,
                  let layer = info[kCGWindowLayer as String] as? Int,
                  layer == 0,
                  let boundsDict = info[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsDict),
                  bounds.width > 120,
                  bounds.height > 80
            else { continue }
            return cocoaRect(fromTopLeft: bounds)
        }
        return nil
    }

    private static func rect(from value: CFTypeRef) -> CGRect? {
        guard let axValue = axValue(value) else { return nil }
        var rect = CGRect.zero
        guard AXValueGetValue(axValue, .cgRect, &rect) else { return nil }
        return cocoaRect(fromTopLeft: rect)
    }

    private static func axValue(_ value: CFTypeRef) -> AXValue? {
        guard CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        return unsafeBitCast(value, to: AXValue.self)
    }

    /// Accessibility returns rectangles whose origin is the top left of the main display.
    private static func cocoaRect(fromTopLeft rect: CGRect) -> CGRect {
        guard let screen = NSScreen.screens.first else { return rect }
        var converted = rect
        converted.origin.y = screen.frame.maxY - rect.origin.y - rect.height
        return converted
    }
}
