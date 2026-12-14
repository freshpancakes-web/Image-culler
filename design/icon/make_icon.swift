// Draws Culler's app icon and writes every size into the asset catalog.
//
//   swift design/icon/make_icon.swift            (run from the repo folder)
//
// The icon: a dark rounded square (Apple's macOS icon grid: 824 pt body on a
// 1024 pt canvas, with a soft shadow), a warm camera aperture, and a green
// tick in the opening: "pick the keepers".
// To change the look, edit the colours and sizes in `Style` and run again.

import AppKit
import CoreGraphics

enum Style {
    // Background gradient (top → bottom).
    static let backgroundTop = rgb(0x323846)
    static let backgroundBottom = rgb(0x0D0F14)
    // Aperture blades: each blade gets a shade between these two.
    static let bladeLight = rgb(0xFFC15A)
    static let bladeDark = rgb(0xE8661C)
    // Lens ring around the blades.
    static let ring = rgb(0x1A1E26)
    static let ringHighlight = rgb(0x4A5160)
    // Opening and tick.
    static let opening = rgb(0x0B0D11)
    static let tick = rgb(0x5BE584)

    static let apertureRadius: CGFloat = 268   // blades, on the 1024 canvas
    static let ringWidth: CGFloat = 26
    static let openingRadius: CGFloat = 122    // corner radius of the hexagon opening
    static let bladeGap: CGFloat = 9
    static let bladeTwist: CGFloat = 12        // degrees
}

func rgb(_ hex: Int, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func mix(_ a: CGColor, _ b: CGColor, _ t: CGFloat) -> CGColor {
    let ca = a.components!, cb = b.components!
    return CGColor(srgbRed: ca[0] + (cb[0] - ca[0]) * t, green: ca[1] + (cb[1] - ca[1]) * t,
                   blue: ca[2] + (cb[2] - ca[2]) * t, alpha: 1)
}

/// Apple-style continuous rounded square, approximated by a superellipse.
func squircle(in rect: CGRect, exponent n: CGFloat = 5) -> CGPath {
    let path = CGMutablePath()
    let a = rect.width / 2, b = rect.height / 2, c = CGPoint(x: rect.midX, y: rect.midY)
    let steps = 720
    for i in 0...steps {
        let t = CGFloat(i) / CGFloat(steps) * 2 * .pi
        let ct = cos(t), st = sin(t)
        let x = c.x + a * copysign(pow(abs(ct), 2 / n), ct)
        let y = c.y + b * copysign(pow(abs(st), 2 / n), st)
        i == 0 ? path.move(to: CGPoint(x: x, y: y)) : path.addLine(to: CGPoint(x: x, y: y))
    }
    path.closeSubpath()
    return path
}

func point(_ c: CGPoint, _ r: CGFloat, _ degrees: CGFloat) -> CGPoint {
    let a = degrees * .pi / 180
    return CGPoint(x: c.x + r * cos(a), y: c.y + r * sin(a))
}

/// Where the ray from `p` in direction `d` leaves the circle (centre `c`, radius `r`).
func exitPoint(from p: CGPoint, direction d: CGVector, circle c: CGPoint, radius r: CGFloat) -> CGPoint {
    let fx = p.x - c.x, fy = p.y - c.y
    let b = fx * d.dx + fy * d.dy
    let cc = fx * fx + fy * fy - r * r
    let t = -b + sqrt(b * b - cc)
    return CGPoint(x: p.x + d.dx * t, y: p.y + d.dy * t)
}

/// Draws the icon on a 1024 × 1024 canvas (the context is already scaled).
func drawIcon(_ ctx: CGContext) {
    let canvas: CGFloat = 1024
    let body = CGRect(x: 100, y: 100, width: 824, height: 824)
    let centre = CGPoint(x: canvas / 2, y: canvas / 2)
    let space = CGColorSpace(name: CGColorSpace.sRGB)!

    // Body with shadow.
    let shape = squircle(in: body)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: rgb(0x000000, 0.45))
    ctx.addPath(shape)
    ctx.setFillColor(Style.backgroundBottom)
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(shape)
    ctx.clip()
    let bg = CGGradient(colorsSpace: space, colors: [Style.backgroundTop, Style.backgroundBottom] as CFArray,
                        locations: [0, 1])!
    ctx.drawLinearGradient(bg, start: CGPoint(x: 0, y: body.maxY), end: CGPoint(x: 0, y: body.minY), options: [])
    // Soft glow behind the lens.
    let glow = CGGradient(colorsSpace: space, colors: [rgb(0xFF9A3C, 0.16), rgb(0xFF9A3C, 0)] as CFArray,
                          locations: [0, 1])!
    ctx.drawRadialGradient(glow, startCenter: centre, startRadius: 0, endCenter: centre, endRadius: 420, options: [])
    // Thin top edge highlight.
    ctx.addPath(shape)
    ctx.setStrokeColor(rgb(0xFFFFFF, 0.10))
    ctx.setLineWidth(4)
    ctx.strokePath()
    ctx.restoreGState()

    // Lens ring.
    let outer = Style.apertureRadius + Style.ringWidth
    ctx.saveGState()
    ctx.addEllipse(in: CGRect(x: centre.x - outer, y: centre.y - outer, width: outer * 2, height: outer * 2))
    ctx.clip()
    let ring = CGGradient(colorsSpace: space, colors: [Style.ringHighlight, Style.ring, Style.ring] as CFArray,
                          locations: [0, 0.45, 1])!
    ctx.drawLinearGradient(ring, start: CGPoint(x: 0, y: centre.y + outer), end: CGPoint(x: 0, y: centre.y - outer),
                           options: [])
    ctx.restoreGState()

    // Aperture blades: six regions between the hexagonal opening and the circle.
    let r = Style.apertureRadius
    let hex = (0..<6).map { point(centre, Style.openingRadius, 90 + Style.bladeTwist + CGFloat($0) * 60) }
    var exits: [CGPoint] = []
    for k in 0..<6 {
        let a = hex[k], b = hex[(k + 1) % 6]
        let len = hypot(b.x - a.x, b.y - a.y)
        exits.append(exitPoint(from: b, direction: CGVector(dx: (b.x - a.x) / len, dy: (b.y - a.y) / len),
                               circle: centre, radius: r))
    }
    ctx.saveGState()
    ctx.addEllipse(in: CGRect(x: centre.x - r, y: centre.y - r, width: r * 2, height: r * 2))
    ctx.clip()
    for k in 0..<6 {
        let blade = CGMutablePath()
        let prev = exits[(k + 5) % 6]
        blade.move(to: hex[k])
        blade.addLine(to: hex[(k + 1) % 6])
        blade.addLine(to: exits[k])
        let from = atan2(exits[k].y - centre.y, exits[k].x - centre.x)
        let to = atan2(prev.y - centre.y, prev.x - centre.x)
        blade.addArc(center: centre, radius: r, startAngle: from, endAngle: to, clockwise: true)
        blade.closeSubpath()

        // Light from the top-left: blades facing up are brighter.
        let mid = point(centre, r * 0.6, 90 + Style.bladeTwist + CGFloat(k) * 60 + 30)
        let facing = (mid.y - centre.y) / (r * 0.6) * 0.5 + 0.5
        let light = mix(Style.bladeDark, Style.bladeLight, facing)
        let dark = mix(Style.bladeDark, Style.bladeLight, max(0, facing - 0.35))
        ctx.saveGState()
        ctx.addPath(blade)
        ctx.clip()
        let g = CGGradient(colorsSpace: space, colors: [light, dark] as CFArray, locations: [0, 1])!
        ctx.drawLinearGradient(g, start: hex[k], end: exits[k], options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        ctx.restoreGState()

        // Gap between blades.
        ctx.move(to: hex[(k + 1) % 6])
        ctx.addLine(to: exits[k])
        ctx.setStrokeColor(Style.ring)
        ctx.setLineWidth(Style.bladeGap)
        ctx.setLineCap(.round)
        ctx.strokePath()
    }
    ctx.restoreGState()

    // Opening.
    let opening = CGMutablePath()
    opening.addLines(between: hex)
    opening.closeSubpath()
    ctx.addPath(opening)
    ctx.setFillColor(Style.opening)
    ctx.fillPath()

    // Tick.
    let tick = CGMutablePath()
    tick.move(to: CGPoint(x: centre.x - 62, y: centre.y + 2))
    tick.addLine(to: CGPoint(x: centre.x - 18, y: centre.y - 42))
    tick.addLine(to: CGPoint(x: centre.x + 66, y: centre.y + 50))
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 22, color: rgb(0x5BE584, 0.55))
    ctx.addPath(tick)
    ctx.setStrokeColor(Style.tick)
    ctx.setLineWidth(30)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    ctx.strokePath()
    ctx.restoreGState()
}

func png(size: Int) -> Data {
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.interpolationQuality = .high
    ctx.scaleBy(x: CGFloat(size) / 1024, y: CGFloat(size) / 1024)
    drawIcon(ctx)
    let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    return rep.representation(using: .png, properties: [:])!
}

// macOS app icon slots: (point size, scale).
let slots: [(Int, Int)] = [(16, 1), (16, 2), (32, 1), (32, 2), (128, 1), (128, 2), (256, 1), (256, 2), (512, 1), (512, 2)]
let out = URL(fileURLWithPath: "Culler/Assets.xcassets/AppIcon.appiconset", isDirectory: true)
try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)

var images: [String] = []
for (pt, scale) in slots {
    let name = "icon_\(pt)x\(pt)\(scale == 2 ? "@2x" : "").png"
    try png(size: pt * scale).write(to: out.appendingPathComponent(name))
    images.append("""
        { "filename" : "\(name)", "idiom" : "mac", "scale" : "\(scale)x", "size" : "\(pt)x\(pt)" }
    """)
}
let contents = """
{
  "images" : [
\(images.joined(separator: ",\n"))
  ],
  "info" : { "author" : "xcode", "version" : 1 }
}

"""
try contents.write(to: out.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)
try #"{ "info" : { "author" : "xcode", "version" : 1 } }"#.appending("\n")
    .write(to: URL(fileURLWithPath: "Culler/Assets.xcassets/Contents.json"), atomically: true, encoding: .utf8)
try png(size: 1024).write(to: URL(fileURLWithPath: "design/icon/icon-1024.png"))
print("Wrote \(slots.count) icon sizes to \(out.path) and design/icon/icon-1024.png")
