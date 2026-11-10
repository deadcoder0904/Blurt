import AppKit
import Foundation

extension Bundle {
    static func moduleSafeResourceURL(named name: String, withExtension ext: String) -> URL? {
        if let mainURL = Bundle.main.url(forResource: name, withExtension: ext) {
            return mainURL
        }
        return Bundle.module.url(forResource: name, withExtension: ext)
    }
}

enum MenuBarIcon {
    /// Pre-rasterized 18x18 (@2x Retina) menu bar icon from AppIcon so the 1024x1024 asset is never retained in memory.
    @MainActor
    static let image: NSImage = {
        let iconSize: CGFloat = 18
        let sourceURL = Bundle.moduleSafeResourceURL(named: "AppIcon", withExtension: "svg")
            ?? Bundle.moduleSafeResourceURL(named: "AppIcon", withExtension: "icns")

        let rendered = NSImage(size: NSSize(width: iconSize, height: iconSize))
        if let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: Int(iconSize * 2),
            pixelsHigh: Int(iconSize * 2),
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) {
            rep.size = NSSize(width: iconSize, height: iconSize)
            NSGraphicsContext.saveGraphicsState()
            if let ctx = NSGraphicsContext(bitmapImageRep: rep) {
                NSGraphicsContext.current = ctx
                ctx.imageInterpolation = .high
                if let url = sourceURL, let srcImage = NSImage(contentsOf: url) {
                    srcImage.draw(
                        in: NSRect(x: 0, y: 0, width: iconSize, height: iconSize),
                        from: .zero,
                        operation: .sourceOver,
                        fraction: 1.0
                    )
                }
            }
            NSGraphicsContext.restoreGraphicsState()
            rendered.addRepresentation(rep)
        }
        rendered.isTemplate = false
        rendered.accessibilityDescription = "Blurt"
        return rendered
    }()
}
