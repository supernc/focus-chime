import AppKit

func renderIcon(size: Int) -> NSImage {
    let img = NSImage(size: NSSize(width: size, height: size))
    img.lockFocus()

    let s = CGFloat(size)
    let rect = NSRect(x: 0, y: 0, width: s, height: s)
    let inset = s * 0.08
    let cardRect = rect.insetBy(dx: inset, dy: inset)
    let radius = cardRect.width * 0.225

    // Background squircle with serene teal-indigo gradient
    let path = NSBezierPath(roundedRect: cardRect, xRadius: radius, yRadius: radius)
    let gradient = NSGradient(
        starting: NSColor(calibratedRed: 0.16, green: 0.56, blue: 0.60, alpha: 1.0),
        ending: NSColor(calibratedRed: 0.18, green: 0.30, blue: 0.54, alpha: 1.0)
    )
    gradient?.draw(in: path, angle: -45)

    // Subtle inner highlight border
    NSColor.white.withAlphaComponent(0.18).setStroke()
    path.lineWidth = max(1.0, s * 0.012)
    path.stroke()

    let center = NSPoint(x: s / 2, y: s / 2)

    // Outer soft ripple ring
    let outerRadius = s * 0.29
    let outerRing = NSBezierPath(
        ovalIn: NSRect(
            x: center.x - outerRadius,
            y: center.y - outerRadius,
            width: outerRadius * 2,
            height: outerRadius * 2
        )
    )
    NSColor.white.withAlphaComponent(0.24).setStroke()
    outerRing.lineWidth = max(1.5, s * 0.028)
    outerRing.stroke()

    // Progress arc (75% serene arc)
    let arcPath = NSBezierPath()
    arcPath.appendArc(
        withCenter: center,
        radius: outerRadius,
        startAngle: 90,
        endAngle: -165,
        clockwise: true
    )
    arcPath.lineCapStyle = .round
    arcPath.lineWidth = max(2.0, s * 0.048)
    NSColor.white.withAlphaComponent(0.95).setStroke()
    arcPath.stroke()

    // Warm golden dot (the random chime moment)
    let dotRadius = s * 0.072
    let dotRect = NSRect(
        x: center.x - dotRadius,
        y: center.y - dotRadius,
        width: dotRadius * 2,
        height: dotRadius * 2
    )
    let dotPath = NSBezierPath(ovalIn: dotRect)
    NSColor(calibratedRed: 0.99, green: 0.80, blue: 0.44, alpha: 1.0).setFill()
    dotPath.fill()

    img.unlockFocus()
    return img
}

func savePNG(_ image: NSImage, to url: URL, pixelSize: Int) {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelSize,
        pixelsHigh: pixelSize,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { return }

    rep.size = NSSize(width: pixelSize, height: pixelSize)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    image.draw(in: NSRect(x: 0, y: 0, width: pixelSize, height: pixelSize))
    NSGraphicsContext.restoreGraphicsState()

    if let data = rep.representation(using: .png, properties: [:]) {
        try? data.write(to: url)
    }
}

let outputDir = URL(fileURLWithPath: CommandLine.arguments[1])
try? FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)

let specs: [(String, Int)] = [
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

for (name, px) in specs {
    let img = renderIcon(size: px)
    savePNG(img, to: outputDir.appendingPathComponent(name), pixelSize: px)
}
