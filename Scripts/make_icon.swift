import Cocoa

guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: make_icon.swift <output-iconset-dir>\n", stderr)
    exit(1)
}

let iconsetURL = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: iconsetURL, withIntermediateDirectories: true)

func renderIcon(size: Int) -> Data? {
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
    let ctx = gfx.cgContext

    let scale = s / 1024.0
    ctx.scaleBy(x: scale, y: scale)

    // macOS squircle-like rounded rect (100px inset -> 824x824)
    let bgRect = CGRect(x: 100, y: 100, width: 824, height: 824)
    let bgPath = CGPath(roundedRect: bgRect, cornerWidth: 186, cornerHeight: 186, transform: nil)

    // Drop shadow behind icon plate
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -18), blur: 32, color: NSColor(calibratedWhite: 0, alpha: 0.45).cgColor)
    ctx.addPath(bgPath)
    ctx.setFillColor(NSColor(calibratedRed: 0.08, green: 0.10, blue: 0.18, alpha: 1.0).cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    // Clip to icon rounded rect & paint deep slate-indigo gradient
    ctx.saveGState()
    ctx.addPath(bgPath)
    ctx.clip()

    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bgColors = [
        NSColor(calibratedRed: 0.14, green: 0.17, blue: 0.28, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.07, green: 0.09, blue: 0.15, alpha: 1.0).cgColor
    ] as CFArray
    if let grad = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(grad, start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])
    }

    // Subtle inner rim highlight
    ctx.addPath(bgPath)
    ctx.setStrokeColor(NSColor(calibratedWhite: 1.0, alpha: 0.14).cgColor)
    ctx.setLineWidth(6)
    ctx.strokePath()

    // Back tilted accent sheet
    ctx.saveGState()
    ctx.translateBy(x: 512, y: 512)
    ctx.rotate(by: -0.09)
    let backSheet = CGRect(x: -205, y: -260, width: 410, height: 520)
    let backPath = CGPath(roundedRect: backSheet, cornerWidth: 26, cornerHeight: 26, transform: nil)
    ctx.setFillColor(NSColor(calibratedRed: 0.25, green: 0.34, blue: 0.56, alpha: 0.55).cgColor)
    ctx.addPath(backPath)
    ctx.fillPath()
    ctx.restoreGState()

    // Crisp white paper sheet
    let sheetRect = CGRect(x: 302, y: 242, width: 420, height: 540)
    let sheetPath = CGPath(roundedRect: sheetRect, cornerWidth: 28, cornerHeight: 28, transform: nil)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -14), blur: 28, color: NSColor(calibratedWhite: 0, alpha: 0.45).cgColor)
    ctx.addPath(sheetPath)
    ctx.setFillColor(NSColor(calibratedRed: 0.98, green: 0.985, blue: 0.995, alpha: 1.0).cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    // Artwork window inside paper sheet (warm coral-amber gradient)
    let artRect = CGRect(x: 344, y: 316, width: 336, height: 424)
    let artPath = CGPath(roundedRect: artRect, cornerWidth: 14, cornerHeight: 14, transform: nil)
    ctx.saveGState()
    ctx.addPath(artPath)
    ctx.clip()
    let artColors = [
        NSColor(calibratedRed: 0.99, green: 0.58, blue: 0.22, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.90, green: 0.22, blue: 0.36, alpha: 1.0).cgColor
    ] as CFArray
    if let artGrad = CGGradient(colorsSpace: colorSpace, colors: artColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(artGrad, start: CGPoint(x: 344, y: 740), end: CGPoint(x: 680, y: 316), options: [])
    }

    // Minimalist sun + mountain silhouette inside artwork
    ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.94, blue: 0.78, alpha: 0.92).cgColor)
    ctx.fillEllipse(in: CGRect(x: 530, y: 580, width: 88, height: 88))

    ctx.beginPath()
    ctx.move(to: CGPoint(x: 344, y: 316))
    ctx.addLine(to: CGPoint(x: 465, y: 495))
    ctx.addLine(to: CGPoint(x: 545, y: 410))
    ctx.addLine(to: CGPoint(x: 615, y: 475))
    ctx.addLine(to: CGPoint(x: 680, y: 380))
    ctx.addLine(to: CGPoint(x: 680, y: 316))
    ctx.closePath()
    ctx.setFillColor(NSColor(calibratedRed: 0.14, green: 0.12, blue: 0.24, alpha: 0.85).cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    // Precision crop / registration marks at corners
    ctx.setStrokeColor(NSColor(calibratedRed: 0.23, green: 0.51, blue: 0.96, alpha: 0.95).cgColor)
    ctx.setLineWidth(12)
    ctx.setLineCap(.round)
    let m: CGFloat = 34
    let pad: CGFloat = 24
    let corners: [(CGPoint, CGFloat, CGFloat)] = [
        (CGPoint(x: sheetRect.minX - pad, y: sheetRect.maxY + pad), 1, -1),
        (CGPoint(x: sheetRect.maxX + pad, y: sheetRect.maxY + pad), -1, -1),
        (CGPoint(x: sheetRect.minX - pad, y: sheetRect.minY - pad), 1, 1),
        (CGPoint(x: sheetRect.maxX + pad, y: sheetRect.minY - pad), -1, 1)
    ]
    for (pt, dx, dy) in corners {
        ctx.beginPath()
        ctx.move(to: CGPoint(x: pt.x, y: pt.y + dy * m))
        ctx.addLine(to: pt)
        ctx.addLine(to: CGPoint(x: pt.x + dx * m, y: pt.y))
        ctx.strokePath()
    }

    ctx.restoreGState()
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
    guard let png = renderIcon(size: px) else {
        fputs("Failed to render \(filename)\n", stderr)
        exit(1)
    }
    try png.write(to: iconsetURL.appendingPathComponent(filename))
}
print("Generated iconset at \(iconsetURL.path)")
