// Renders the 1024 px app icon with Core Graphics: water gradient, a thick wave and a small fish.
// Usage: swift scripts/gen_icons.swift <output.png> [ocean|paper|midnight|clown]
import AppKit
import CoreGraphics

let size = 1024
let output = CommandLine.arguments.dropFirst().first ?? "icon.png"
let variant = CommandLine.arguments.dropFirst(2).first ?? "ocean"
// Colours per alternate icon (11): sky top, sky bottom, sea top, sea bottom, fish.
let palette: [String: [UInt32]] = [
    "ocean": [0xEAF4FF, 0xBFDDFF, 0x3B9BFF, 0x0B57D0, 0xFFA940],
    "paper": [0xFBF7EF, 0xF0E8D8, 0x2B4C7E, 0x0B2545, 0xFFA940],
    "midnight": [0x1A2A55, 0x0A1640, 0x1E4FA8, 0x020814, 0xFFC83D],
    "clown": [0xEAF4FF, 0xBFDDFF, 0x2FC6B4, 0x0B7A8C, 0xFF7A1A],
]
let colors = palette[variant] ?? palette["ocean"]!
let space = CGColorSpace(name: CGColorSpace.sRGB)!
guard let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                          space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { exit(1) }

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}
let s = CGFloat(size)

// Sky
let sky = CGGradient(colorsSpace: space, colors: [rgb(colors[0]), rgb(colors[1])] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(sky, start: CGPoint(x: 0, y: s), end: CGPoint(x: 0, y: s * 0.4), options: [])

// Water body with a thick wave top
let water = CGMutablePath()
let waveY = s * 0.56
water.move(to: CGPoint(x: 0, y: 0))
water.addLine(to: CGPoint(x: 0, y: waveY))
for x in stride(from: 0, through: s, by: 4) {
    water.addLine(to: CGPoint(x: x, y: waveY + sin(x / s * .pi * 2) * s * 0.05))
}
water.addLine(to: CGPoint(x: s, y: 0))
water.closeSubpath()
ctx.saveGState()
ctx.addPath(water)
ctx.clip()
let sea = CGGradient(colorsSpace: space, colors: [rgb(colors[2]), rgb(colors[3])] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(sea, start: CGPoint(x: 0, y: waveY + s * 0.05), end: CGPoint(x: 0, y: 0), options: [])
ctx.restoreGState()

// Fish: body ellipse, tail, eye
let center = CGPoint(x: s * 0.47, y: s * 0.30)
ctx.setFillColor(rgb(colors[4]))
ctx.fillEllipse(in: CGRect(x: center.x - s * 0.17, y: center.y - s * 0.10, width: s * 0.34, height: s * 0.20))
let tail = CGMutablePath()
tail.move(to: CGPoint(x: center.x + s * 0.14, y: center.y))
tail.addLine(to: CGPoint(x: center.x + s * 0.27, y: center.y + s * 0.09))
tail.addLine(to: CGPoint(x: center.x + s * 0.27, y: center.y - s * 0.09))
tail.closeSubpath()
ctx.addPath(tail)
ctx.fillPath()
if variant == "clown" {
    // White bands make it read as a clown fish.
    ctx.setFillColor(rgb(0xFFFFFF))
    ctx.fill(CGRect(x: center.x - s * 0.03, y: center.y - s * 0.095, width: s * 0.035, height: s * 0.19))
    ctx.fill(CGRect(x: center.x + s * 0.08, y: center.y - s * 0.07, width: s * 0.03, height: s * 0.14))
}
ctx.setFillColor(rgb(0x0B1220))
ctx.fillEllipse(in: CGRect(x: center.x - s * 0.11, y: center.y + s * 0.01, width: s * 0.04, height: s * 0.04))

// Bubbles
ctx.setStrokeColor(rgb(0xFFFFFF, 0.85))
ctx.setLineWidth(s * 0.012)
for (x, y, r) in [(0.25, 0.42, 0.03), (0.20, 0.48, 0.018)] as [(CGFloat, CGFloat, CGFloat)] {
    ctx.strokeEllipse(in: CGRect(x: s * (x - r), y: s * (y - r), width: s * r * 2, height: s * r * 2))
}

guard let image = ctx.makeImage() else { exit(1) }
let rep = NSBitmapImageRep(cgImage: image)
guard let data = rep.representation(using: .png, properties: [:]) else { exit(1) }
try data.write(to: URL(fileURLWithPath: output))
