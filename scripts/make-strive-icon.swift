// Draws Strive's app icon: three rings (readiness, strain, sleep) in the app's palette on a soft white tile.
//   swift scripts/make-strive-icon.swift Strive/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png
import AppKit

let size = 1024.0
let output = CommandLine.arguments.dropFirst().first ?? "AppIcon-1024.png"
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: Int(size), height: Int(size), bitsPerComponent: 8, bytesPerRow: 0,
                    space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!

// Background: white with a faint cool tint towards the bottom, like the app's cards
let page = CGGradient(colorsSpace: space, colors: [CGColor(red: 1, green: 1, blue: 1, alpha: 1),
                                                    CGColor(red: 0.93, green: 0.95, blue: 0.96, alpha: 1)] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(page, start: CGPoint(x: 0, y: size), end: CGPoint(x: 0, y: 0), options: [])

let center = CGPoint(x: size / 2, y: size / 2)
let rings: [(radius: Double, fraction: Double, color: CGColor)] = [
    (318, 0.80, CGColor(red: 0x2B / 255.0, green: 0xB5 / 255.0, blue: 0x9A / 255.0, alpha: 1)),   // readiness, teal
    (222, 0.64, CGColor(red: 0xFF / 255.0, green: 0x7A / 255.0, blue: 0x45 / 255.0, alpha: 1)),   // strain, orange
    (126, 0.86, CGColor(red: 0x1C / 255.0, green: 0xB0 / 255.0, blue: 0xE8 / 255.0, alpha: 1)),   // sleep, sky
]
ctx.setLineCap(.round)
for ring in rings {
    let width = 72.0
    // pale track
    ctx.setLineWidth(width)
    ctx.setStrokeColor(ring.color.copy(alpha: 0.15)!)
    ctx.addArc(center: center, radius: ring.radius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
    ctx.strokePath()
    // arc from 12 o'clock, clockwise
    let start = Double.pi / 2
    let end = start - ring.fraction * 2 * .pi
    ctx.setStrokeColor(ring.color)
    ctx.addArc(center: center, radius: ring.radius, startAngle: start, endAngle: end, clockwise: true)
    ctx.strokePath()
}

// A white knob where each ring starts
for ring in rings {
    let knob = CGRect(x: center.x - 15, y: center.y + ring.radius - 15, width: 30, height: 30)
    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    ctx.fillEllipse(in: knob)
}

let image = ctx.makeImage()!
let rep = NSBitmapImageRep(cgImage: image)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: output))
print("Wrote \(output)")
