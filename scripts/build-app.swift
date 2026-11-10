#!/usr/bin/env swift
import AppKit
import Foundation

let fm = FileManager.default
let scriptURL = URL(fileURLWithPath: CommandLine.arguments[0]).standardizedFileURL
let rootDir = scriptURL.deletingLastPathComponent().deletingLastPathComponent()
fm.changeCurrentDirectoryPath(rootDir.path)

@discardableResult
func run(_ executable: String, _ arguments: [String]) throws -> Int32 {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: executable)
    process.arguments = arguments
    try process.run()
    process.waitUntilExit()
    if process.terminationStatus != 0 {
        fputs("Command failed (\(process.terminationStatus)): \(executable) \(arguments.joined(separator: " "))\n", stderr)
        exit(process.terminationStatus)
    }
    return process.terminationStatus
}

func moveToTrashIfExists(_ url: URL) throws {
    if fm.fileExists(atPath: url.path) {
        try fm.trashItem(at: url, resultingItemURL: nil)
    }
}

// 1/4 Build Blurt executable
print("1/4 Building Blurt executable...")
try run("/usr/bin/swift", ["build", "-c", "release"])

let appDir = rootDir.appendingPathComponent("Blurt.app")
let contentsDir = appDir.appendingPathComponent("Contents")
let macosDir = contentsDir.appendingPathComponent("MacOS")
let resourcesDir = contentsDir.appendingPathComponent("Resources")
let iconsetDir = rootDir.appendingPathComponent(".build/AppIcon.iconset")

try moveToTrashIfExists(appDir)
try moveToTrashIfExists(iconsetDir)

try fm.createDirectory(at: macosDir, withIntermediateDirectories: true)
try fm.createDirectory(at: resourcesDir, withIntermediateDirectories: true)
try fm.createDirectory(at: iconsetDir, withIntermediateDirectories: true)

// 2/4 Convert AppIcon.svg -> AppIcon.iconset -> AppIcon.icns
print("2/4 Converting AppIcon.svg -> AppIcon.iconset -> AppIcon.icns...")
let svgURL = rootDir.appendingPathComponent("Sources/Resources/AppIcon.svg")

guard let svgImage = NSImage(contentsOf: svgURL) else {
    fputs("Failed to load AppIcon.svg\n", stderr)
    exit(1)
}

let sizes: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (filename, px) in sizes {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: px,
        pixelsHigh: px,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    svgImage.draw(in: NSRect(x: 0, y: 0, width: px, height: px))
    NSGraphicsContext.restoreGraphicsState()

    if let pngData = rep.representation(using: .png, properties: [:]) {
        try pngData.write(to: iconsetDir.appendingPathComponent(filename))
    }
}

try run("/usr/bin/iconutil", ["-c", "icns", iconsetDir.path, "-o", resourcesDir.appendingPathComponent("AppIcon.icns").path])

// 3/4 Assemble Blurt.app bundle
print("3/4 Assembling Blurt.app bundle...")
let releaseDir = rootDir.appendingPathComponent(".build/release")
try fm.copyItem(
    at: releaseDir.appendingPathComponent("Blurt"),
    to: macosDir.appendingPathComponent("Blurt")
)

let resourceFiles = [
    "AppIcon.svg",
    "default-snippets.json"
]
for file in resourceFiles {
    try fm.copyItem(
        at: rootDir.appendingPathComponent("Sources/Resources/\(file)"),
        to: resourcesDir.appendingPathComponent(file)
    )
}

let resolvedRelease = releaseDir.resolvingSymlinksInPath()
let releaseItems = try fm.contentsOfDirectory(at: resolvedRelease, includingPropertiesForKeys: nil)
for item in releaseItems where item.lastPathComponent.hasSuffix(".bundle") {
    let destination = resourcesDir.appendingPathComponent(item.lastPathComponent)
    print("Copying \(item.lastPathComponent)")
    try fm.copyItem(at: item, to: destination)
}

let infoPlist: [String: Any] = [
    "CFBundleExecutable": "Blurt",
    "CFBundleIconFile": "AppIcon",
    "CFBundleIdentifier": "app.blurt.Blurt",
    "CFBundleName": "Blurt",
    "CFBundleDisplayName": "Blurt",
    "CFBundlePackageType": "APPL",
    "CFBundleShortVersionString": "1.0.0",
    "CFBundleVersion": "1",
    "LSApplicationCategoryType": "public.app-category.utilities",
    "LSMinimumSystemVersion": "14.0",
    "LSUIElement": true,
    "NSHighResolutionCapable": true,
    "NSPrincipalClass": "NSApplication",
    "NSAccessibilityUsageDescription": "Blurt watches what you type so it can expand snippets in any text field."
]
let plistData = try PropertyListSerialization.data(fromPropertyList: infoPlist, format: .xml, options: 0)
try plistData.write(to: contentsDir.appendingPathComponent("Info.plist"), options: .atomic)

// 4/4 Sign Blurt.app and install to /Applications
print("4/4 Signing Blurt.app...")
try run("/usr/bin/codesign", ["--force", "--deep", "--sign", "-", appDir.path])

// Terminate all running Blurt processes (both bundle and raw executable)
let killProc = Process()
killProc.executableURL = URL(fileURLWithPath: "/usr/bin/killall")
killProc.arguments = ["-9", "Blurt"]
try? killProc.run()
killProc.waitUntilExit()

let runningInstances = NSRunningApplication.runningApplications(withBundleIdentifier: "app.blurt.Blurt")
for app in runningInstances {
    print("Stopping running Blurt instance (PID \(app.processIdentifier))...")
    kill(app.processIdentifier, SIGKILL)
}
Thread.sleep(forTimeInterval: 0.6)

let installedAppURL = URL(fileURLWithPath: "/Applications/Blurt.app")
try moveToTrashIfExists(installedAppURL)
try fm.copyItem(at: appDir, to: installedAppURL)

print("Done! Built \(appDir.path) and installed \(installedAppURL.path)")

// Reset stale ad-hoc TCC entries so macOS matches the freshly signed binary
_ = try? run("/usr/bin/tccutil", ["reset", "Accessibility", "app.blurt.Blurt"])
_ = try? run("/usr/bin/tccutil", ["reset", "ListenEvent", "app.blurt.Blurt"])

// Launch the freshly installed Blurt.app
print("Launching \(installedAppURL.path)...")
_ = try? run("/usr/bin/open", ["-a", installedAppURL.path])
