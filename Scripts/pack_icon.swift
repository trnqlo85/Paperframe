import Cocoa

guard CommandLine.arguments.count >= 3 else {
    fputs("Usage: pack_icon.swift <input-image> <output-iconset-dir> [preview-png] [ui-icon-png]\n", stderr)
    exit(1)
}

let inputURL = URL(fileURLWithPath: CommandLine.arguments[1])
let iconsetURL = URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true)
let previewURL = CommandLine.arguments.count >= 4 ? URL(fileURLWithPath: CommandLine.arguments[3]) : nil
let uiIconURL = CommandLine.arguments.count >= 5 ? URL(fileURLWithPath: CommandLine.arguments[4]) : nil

guard let sourceImage = NSImage(contentsOf: inputURL) else {
    fputs("Failed to load input image at \(inputURL.path)\n", stderr)
    exit(1)
}

try FileManager.default.createDirectory(at: iconsetURL, withIntermediateDirectories: true)

func renderSquircleBitmap(size: Int) -> NSBitmapImageRep? {
    let s = CGFloat(size)
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { return nil }

    rep.size = NSSize(width: s, height: s)
    NSGraphicsContext.saveGraphicsState()
    guard let gfx = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
    NSGraphicsContext.current = gfx
    gfx.imageInterpolation = .high
    let ctx = gfx.cgContext

    let scale = s / 1024.0
    ctx.scaleBy(x: scale, y: scale)

    // Standard macOS icon squircle geometry (100px inset -> 824x824, corner radius 185)
    let iconRect = CGRect(x: 100, y: 100, width: 824, height: 824)
    let iconPath = CGPath(roundedRect: iconRect, cornerWidth: 185, cornerHeight: 185, transform: nil)

    // Soft downward macOS icon drop shadow
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -16), blur: 28, color: NSColor(calibratedWhite: 0, alpha: 0.35).cgColor)
    ctx.addPath(iconPath)
    ctx.setFillColor(NSColor.black.cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    // Clip to squircle and draw full-canvas source artwork (which already aligns to the 824x824 macOS squircle)
    ctx.saveGState()
    ctx.addPath(iconPath)
    ctx.clip()

    let fullRect = CGRect(x: 0, y: 0, width: 1024, height: 1024)
    sourceImage.draw(
        in: fullRect,
        from: .zero,
        operation: .sourceOver,
        fraction: 1.0,
        respectFlipped: false,
        hints: [.interpolation: NSImageInterpolation.high]
    )
    ctx.restoreGState()

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

func renderTightUISquircle(size: Int) -> Data? {
    let s = CGFloat(size)
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { return nil }

    rep.size = NSSize(width: s, height: s)
    NSGraphicsContext.saveGraphicsState()
    guard let gfx = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
    NSGraphicsContext.current = gfx
    gfx.imageInterpolation = .high
    let ctx = gfx.cgContext

    let scale = s / 824.0
    ctx.scaleBy(x: scale, y: scale)
    ctx.translateBy(x: -100.0, y: -100.0)

    let iconRect = CGRect(x: 100, y: 100, width: 824, height: 824)
    let iconPath = CGPath(roundedRect: iconRect, cornerWidth: 185, cornerHeight: 185, transform: nil)
    ctx.addPath(iconPath)
    ctx.clip()

    let fullRect = CGRect(x: 0, y: 0, width: 1024, height: 1024)
    sourceImage.draw(
        in: fullRect,
        from: .zero,
        operation: .sourceOver,
        fraction: 1.0,
        respectFlipped: false,
        hints: [.interpolation: NSImageInterpolation.high]
    )

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

func renderContactSheet(sizes: [Int]) -> Data? {
    let padding = 32
    let gap = 28
    let maxH = sizes.max() ?? 512
    let sheetW = padding * 2 + sizes.reduce(0, +) + gap * max(0, sizes.count - 1)
    let sheetH = padding * 2 + maxH

    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: sheetW,
        pixelsHigh: sheetH,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { return nil }

    rep.size = NSSize(width: CGFloat(sheetW), height: CGFloat(sheetH))
    NSGraphicsContext.saveGraphicsState()
    guard let gfx = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
    NSGraphicsContext.current = gfx
    let ctx = gfx.cgContext

    // Dark Finder-like backdrop (#242426)
    ctx.setFillColor(NSColor(calibratedRed: 0.141, green: 0.141, blue: 0.149, alpha: 1.0).cgColor)
    ctx.fill(CGRect(x: 0, y: 0, width: sheetW, height: sheetH))

    var x = padding
    for sz in sizes {
        if let iconRep = renderSquircleBitmap(size: sz) {
            let iconImg = NSImage(size: NSSize(width: sz, height: sz))
            iconImg.addRepresentation(iconRep)
            let y = (sheetH - sz) / 2
            iconImg.draw(in: NSRect(x: x, y: y, width: sz, height: sz))
        }
        x += sz + gap
    }

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

let entries: [(String, Int)] = [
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

for (filename, px) in entries {
    guard let rep = renderSquircleBitmap(size: px),
          let png = rep.representation(using: .png, properties: [:]) else {
        fputs("Failed to render \(filename)\n", stderr)
        exit(1)
    }
    try png.write(to: iconsetURL.appendingPathComponent(filename))
}

if let previewURL {
    if let sheetPng = renderContactSheet(sizes: [512, 128, 64, 32]) {
        try sheetPng.write(to: previewURL)
    }
}

if let uiIconURL {
    if let uiPng = renderTightUISquircle(size: 256) {
        try uiPng.write(to: uiIconURL)
    }
}

print("Packed iconset at \(iconsetURL.path)")
