import AppKit
import CoreGraphics
import Foundation

// Generates a crisp 1024x1024 Things-inspired macOS App Icon PNG & .iconset
let outputDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "dist/AppIcon.iconset"
let fm = FileManager.default
try? fm.removeItem(atPath: outputDir)
try fm.createDirectory(atPath: outputDir, withIntermediateDirectories: true)

func drawIcon(pixelSize: Int) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(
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
    )!
    let ctx = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = ctx
    let cg = ctx.cgContext
    let s = CGFloat(pixelSize)

    cg.clear(CGRect(x: 0, y: 0, width: s, height: s))

    // macOS squircle padding
    let inset = s * 0.09
    let rect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let corner = rect.width * 0.225
    let squircle = CGPath(roundedRect: rect, cornerWidth: corner, cornerHeight: corner, transform: nil)

    // Subtle outer drop shadow
    cg.saveGState()
    cg.setShadow(offset: CGSize(width: 0, height: -s * 0.015), blur: s * 0.04, color: CGColor(red: 0, green: 0.08, blue: 0.2, alpha: 0.28))
    cg.addPath(squircle)
    cg.setFillColor(CGColor(red: 0.14, green: 0.48, blue: 0.88, alpha: 1))
    cg.fillPath()
    cg.restoreGState()

    // Gradient background (Things blue)
    cg.saveGState()
    cg.addPath(squircle)
    cg.clip()
    let colors = [
        CGColor(red: 0.22, green: 0.62, blue: 0.99, alpha: 1.0),
        CGColor(red: 0.09, green: 0.41, blue: 0.80, alpha: 1.0)
    ] as CFArray
    let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.0, 1.0])!
    cg.drawLinearGradient(grad, start: CGPoint(x: s * 0.5, y: rect.maxY), end: CGPoint(x: s * 0.5, y: rect.minY), options: [])

    // Subtle top specular highlight
    let glowColors = [
        CGColor(red: 1, green: 1, blue: 1, alpha: 0.20),
        CGColor(red: 1, green: 1, blue: 1, alpha: 0.0)
    ] as CFArray
    let glow = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: glowColors, locations: [0.0, 1.0])!
    cg.drawRadialGradient(
        glow,
        startCenter: CGPoint(x: s * 0.5, y: rect.maxY),
        startRadius: 0,
        endCenter: CGPoint(x: s * 0.5, y: rect.maxY * 0.72),
        endRadius: rect.width * 0.75,
        options: []
    )
    cg.restoreGState()

    // Crisp white tilted rounded checkbox (Things 3 signature silhouette)
    cg.saveGState()
    cg.translateBy(x: s * 0.5, y: s * 0.5)
    cg.rotate(by: -0.07)
    let boxSize = s * 0.44
    let boxRect = CGRect(x: -boxSize / 2, y: -boxSize / 2, width: boxSize, height: boxSize)
    let boxPath = CGPath(roundedRect: boxRect, cornerWidth: boxSize * 0.24, cornerHeight: boxSize * 0.24, transform: nil)
    cg.setShadow(offset: CGSize(width: 0, height: -s * 0.015), blur: s * 0.03, color: CGColor(red: 0, green: 0.1, blue: 0.28, alpha: 0.24))
    cg.addPath(boxPath)
    cg.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.98))
    cg.fillPath()
    cg.restoreGState()

    // Crisp blue checkmark inside checkbox
    cg.saveGState()
    cg.translateBy(x: s * 0.5, y: s * 0.5)
    cg.rotate(by: -0.07)
    let check = CGMutablePath()
    check.move(to: CGPoint(x: -boxSize * 0.22, y: boxSize * 0.01))
    check.addLine(to: CGPoint(x: -boxSize * 0.05, y: -boxSize * 0.16))
    check.addLine(to: CGPoint(x: boxSize * 0.25, y: boxSize * 0.19))
    cg.addPath(check)
    cg.setStrokeColor(CGColor(red: 0.10, green: 0.44, blue: 0.82, alpha: 1.0))
    cg.setLineWidth(boxSize * 0.125)
    cg.setLineCap(.round)
    cg.setLineJoin(.round)
    cg.strokePath()
    cg.restoreGState()

    NSGraphicsContext.restoreGraphicsState()
    return rep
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

for (filename, size) in entries {
    let rep = drawIcon(pixelSize: size)
    let data = rep.representation(using: .png, properties: [:])!
    let url = URL(fileURLWithPath: outputDir).appendingPathComponent(filename)
    try data.write(to: url)
}
print("Generated iconset at \(outputDir)")
