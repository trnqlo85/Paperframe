import Cocoa

guard CommandLine.arguments.count >= 3 else {
    fputs("Usage: pack_icon.swift <input-image> <output-iconset-dir> [preview-png]\n", stderr)
    exit(1)
}

let inputURL = URL(fileURLWithPath: CommandLine.arguments[1])
let iconsetURL = URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true)
let previewURL = CommandLine.arguments.count >= 4 ? URL(fileURLWithPath: CommandLine.arguments[3]) : nil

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

    // Clip to squircle and draw source artwork aspect-fill (center-cropped)
    ctx.saveGState()
    ctx.addPath(iconPath)
    ctx.clip()

    let srcSize = sourceImage.size
    let aspect = srcSize.width / max(1, srcSize.height)
    let targetW = iconRect.width
    let targetH = iconRect.height
    var drawRect = iconRect
    if aspect > 1 {
        let w = targetH * aspect
        drawRect = CGRect(x: iconRect.midX - w / 2, y: iconRect.minY, width: w, height: targetH)
    } else if aspect < 1 {
        let h = targetW / aspect
        drawRect = CGRect(x: iconRect.minX, y: iconRect.midY - h / 2, width: targetW, height: h)
    }

    sourceImage.draw(
        in: drawRect,
        from: .zero,
        operation: .sourceOver,
        fraction: 1.0,
        respectFlipped: false,
        hints: [.interpolation: NSImageInterpolation.high]
    )

    // Minimalist thinner hollow matte-white paper frame (36px walls) letting the wave colors shine through
    let outerFrameRect = CGRect(x: 284, y: 210, width: 456, height: 604)
    let innerCutoutRect = outerFrameRect.insetBy(dx: 36, dy: 36)
    let outerFramePath = CGPath(roundedRect: outerFrameRect, cornerWidth: 26, cornerHeight: 26, transform: nil)
    let innerCutoutPath = CGPath(roundedRect: innerCutoutRect, cornerWidth: 10, cornerHeight: 10, transform: nil)

    let hollowFramePath = CGMutablePath()
    hollowFramePath.addPath(outerFramePath)
    hollowFramePath.addPath(innerCutoutPath)

    let paperWhite = NSColor(calibratedRed: 0.985, green: 0.978, blue: 0.962, alpha: 1.0)

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 24, color: NSColor(calibratedWhite: 0, alpha: 0.40).cgColor)
    ctx.addPath(hollowFramePath)
    ctx.setFillColor(paperWhite.cgColor)
    ctx.fillPath(using: .evenOdd)
    ctx.restoreGState()

    // Subtle inner cutout bevel & outer frame rim highlight
    ctx.addPath(innerCutoutPath)
    ctx.setStrokeColor(NSColor(calibratedWhite: 0.0, alpha: 0.14).cgColor)
    ctx.setLineWidth(1.5)
    ctx.strokePath()

    ctx.addPath(outerFramePath)
    ctx.setStrokeColor(NSColor(calibratedWhite: 1.0, alpha: 0.45).cgColor)
    ctx.setLineWidth(1.5)
    ctx.strokePath()

    // Interior 4-way layout-nudge emblem (↑ ← • → ↓) matching Paperframe's Nudge Position D-pad
    ctx.saveGState()
    let emblemColor = NSColor(calibratedRed: 0.985, green: 0.978, blue: 0.962, alpha: 0.96).cgColor
    ctx.setShadow(offset: CGSize(width: 0, height: -8), blur: 18, color: NSColor(calibratedWhite: 0, alpha: 0.38).cgColor)
    ctx.setFillColor(emblemColor)
    ctx.setStrokeColor(emblemColor)
    ctx.setLineWidth(24.0)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)

    let cx: CGFloat = 512
    let cy: CGFloat = 512
    let dotRadius: CGFloat = 14
    ctx.fillEllipse(in: CGRect(x: cx - dotRadius, y: cy - dotRadius, width: dotRadius * 2, height: dotRadius * 2))

    let tailOffset: CGFloat = 48
    let tipOffset: CGFloat = 124
    let headLength: CGFloat = 36
    let headSpread: CGFloat = 34
    let dirs: [(CGFloat, CGFloat)] = [(0, 1), (0, -1), (-1, 0), (1, 0)]

    for (dx, dy) in dirs {
        let px = -dy
        let py = dx
        let tail = CGPoint(x: cx + dx * tailOffset, y: cy + dy * tailOffset)
        let tip = CGPoint(x: cx + dx * tipOffset, y: cy + dy * tipOffset)
        let wingBase = CGPoint(x: tip.x - dx * headLength, y: tip.y - dy * headLength)

        ctx.beginPath()
        ctx.move(to: tail)
        ctx.addLine(to: tip)
        ctx.strokePath()

        ctx.beginPath()
        ctx.move(to: CGPoint(x: wingBase.x + px * headSpread, y: wingBase.y + py * headSpread))
        ctx.addLine(to: tip)
        ctx.addLine(to: CGPoint(x: wingBase.x - px * headSpread, y: wingBase.y - py * headSpread))
        ctx.strokePath()
    }
    ctx.restoreGState()

    // Subtle inner rim highlight for native macOS polish
    ctx.addPath(iconPath)
    ctx.setStrokeColor(NSColor(calibratedWhite: 1.0, alpha: 0.22).cgColor)
    ctx.setLineWidth(3.0)
    ctx.strokePath()
    ctx.restoreGState()

    NSGraphicsContext.restoreGraphicsState()
    return rep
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

print("Packed iconset at \(iconsetURL.path)")
