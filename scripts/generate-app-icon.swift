// Draws Slab's app icon (the "Main + 2" slab mark on a blue squircle) and
// writes every size the AppIcon asset catalog needs.
//
//   swiftc -O scripts/generate-app-icon.swift -o /tmp/slab-icon && /tmp/slab-icon
//
// Output: Resources/Assets.xcassets/AppIcon.appiconset/icon_*.png
// Geometry follows the macOS icon grid: an 824 pt body centred on a 1024 pt
// canvas, with room for the drop shadow.

import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let canvas: CGFloat = 1024
let body = CGRect(x: 100, y: 100, width: 824, height: 824)

/// Apple-style squircle: a superellipse, |x|^n + |y|^n = 1.
func squircle(in rect: CGRect, exponent n: CGFloat = 5) -> CGPath {
    let path = CGMutablePath()
    let a = rect.width / 2, b = rect.height / 2
    let steps = 720
    for i in 0...steps {
        let t = CGFloat(i) / CGFloat(steps) * 2 * .pi
        let c = cos(t), s = sin(t)
        let x = a * copysign(pow(abs(c), 2 / n), c)
        let y = b * copysign(pow(abs(s), 2 / n), s)
        let p = CGPoint(x: rect.midX + x, y: rect.midY + y)
        if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
    }
    path.closeSubpath()
    return path
}

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha)
}

func drawIcon(into ctx: CGContext) {
    let shape = squircle(in: body)

    // Drop shadow under the body.
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -14), blur: 30, color: color(0x000000, 0.32))
    ctx.addPath(shape)
    ctx.setFillColor(color(0x0B5FE0))
    ctx.fillPath()
    ctx.restoreGState()

    // Body: vertical blue gradient plus a soft top highlight.
    ctx.saveGState()
    ctx.addPath(shape)
    ctx.clip()
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let gradient = CGGradient(colorsSpace: space,
                              colors: [color(0x5AA8FF), color(0x1A6DF0), color(0x0A4FC4)] as CFArray,
                              locations: [0, 0.55, 1])!
    ctx.drawLinearGradient(gradient,
                           start: CGPoint(x: body.midX, y: body.maxY),
                           end: CGPoint(x: body.midX, y: body.minY),
                           options: [])
    let glow = CGGradient(colorsSpace: space,
                          colors: [color(0xFFFFFF, 0.28), color(0xFFFFFF, 0)] as CFArray,
                          locations: [0, 1])!
    ctx.drawRadialGradient(glow,
                           startCenter: CGPoint(x: body.midX, y: body.maxY + 60), startRadius: 0,
                           endCenter: CGPoint(x: body.midX, y: body.maxY + 60), endRadius: 620,
                           options: [])
    ctx.restoreGState()

    // Hairline inner edge, like light catching the rim.
    ctx.saveGState()
    ctx.addPath(squircle(in: body.insetBy(dx: 3, dy: 3)))
    ctx.setStrokeColor(color(0xFFFFFF, 0.22))
    ctx.setLineWidth(4)
    ctx.strokePath()
    ctx.restoreGState()

    // The mark: one tall slab and two stacked ones (same ratios as SlabMark).
    let pad = body.width * 0.17
    let gap = body.width * 0.062
    let content = body.insetBy(dx: pad, dy: pad)
    let mainW = (content.width - gap) * 0.58
    let sideW = content.width - gap - mainW
    let sideH = (content.height - gap) / 2
    let radius: CGFloat = 46

    let main = CGRect(x: content.minX, y: content.minY, width: mainW, height: content.height)
    let top = CGRect(x: main.maxX + gap, y: content.minY + sideH + gap, width: sideW, height: sideH)
    let bottom = CGRect(x: main.maxX + gap, y: content.minY, width: sideW, height: sideH)

    for (rect, alpha) in [(main, 1.0), (top, 0.82), (bottom, 0.62)] {
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -6), blur: 16, color: color(0x062A6B, 0.30))
        ctx.addPath(CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil))
        ctx.setFillColor(color(0xFFFFFF, alpha))
        ctx.fillPath()
        ctx.restoreGState()
    }
}

func render(size: Int) -> CGImage {
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                        space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.interpolationQuality = .high
    ctx.scaleBy(x: CGFloat(size) / canvas, y: CGFloat(size) / canvas)
    drawIcon(into: ctx)
    return ctx.makeImage()!
}

func writePNG(_ image: CGImage, to url: URL) {
    let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, image, nil)
    guard CGImageDestinationFinalize(dest) else { fatalError("Couldn't write \(url.path)") }
}

let scriptDir = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()
let repo = FileManager.default.fileExists(atPath: "project.yml")
    ? URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    : scriptDir.deletingLastPathComponent()
let out = repo.appendingPathComponent("Resources/Assets.xcassets/AppIcon.appiconset")

// (point size, scale) pairs the macOS AppIcon set expects.
let slots: [(Int, Int)] = [(16, 1), (16, 2), (32, 1), (32, 2), (128, 1), (128, 2), (256, 1), (256, 2), (512, 1), (512, 2)]
var images: [[String: String]] = []
for (points, scale) in slots {
    let pixels = points * scale
    let name = scale == 1 ? "icon_\(points)x\(points).png" : "icon_\(points)x\(points)@2x.png"
    writePNG(render(size: pixels), to: out.appendingPathComponent(name))
    images.append(["filename": name, "idiom": "mac", "scale": "\(scale)x", "size": "\(points)x\(points)"])
}

let contents: [String: Any] = ["images": images, "info": ["author": "xcode", "version": 1]]
let json = try JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
try json.write(to: out.appendingPathComponent("Contents.json"))
print("Wrote \(slots.count) icons to \(out.path)")
