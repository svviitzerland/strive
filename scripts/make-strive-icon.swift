// Draws Strive's app icon: three open arcs (readiness, strain, sleep) on black.
//   swift scripts/make-strive-icon.swift Strive/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png
import AppKit

let size = 1024.0
let output = CommandLine.arguments.dropFirst().first ?? "AppIcon-1024.png"
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: Int(size), height: Int(size), bitsPerComponent: 8, bytesPerRow: 0,
                    space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!

// Background: near-black with a faint radial lift in the centre
ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))
let glow = CGGradient(colorsSpace: space, colors: [CGColor(red: 0.10, green: 0.11, blue: 0.13, alpha: 1),
                                                    CGColor(red: 0, green: 0, blue: 0, alpha: 1)] as CFArray, locations: [0, 1])!
ctx.drawRadialGradient(glow, startCenter: CGPoint(x: size / 2, y: size / 2), startRadius: 0,
                       endCenter: CGPoint(x: size / 2, y: size / 2), endRadius: size * 0.62, options: [])

let center = CGPoint(x: size / 2, y: size / 2)
let rings: [(radius: Double, fraction: Double, color: CGColor)] = [
    (330, 0.78, CGColor(red: 0.09, green: 0.93, blue: 0.47, alpha: 1)),   // readiness
    (232, 0.62, CGColor(red: 0.12, green: 0.56, blue: 1.0, alpha: 1)),    // strain
    (134, 0.86, CGColor(red: 0.55, green: 0.48, blue: 1.0, alpha: 1)),    // sleep
]
ctx.setLineCap(.round)
for ring in rings {
    let width = 74.0
    // dim track
    ctx.setLineWidth(width)
    ctx.setStrokeColor(ring.color.copy(alpha: 0.16)!)
    ctx.addArc(center: center, radius: ring.radius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
    ctx.strokePath()
    // arc from 12 o'clock, clockwise
    let start = Double.pi / 2
    let end = start - ring.fraction * 2 * .pi
    ctx.setStrokeColor(ring.color)
    ctx.setShadow(offset: .zero, blur: 28, color: ring.color.copy(alpha: 0.55))
    ctx.addArc(center: center, radius: ring.radius, startAngle: start, endAngle: end, clockwise: true)
    ctx.strokePath()
    ctx.setShadow(offset: .zero, blur: 0, color: nil)
}

let image = ctx.makeImage()!
let rep = NSBitmapImageRep(cgImage: image)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: output))
print("Wrote \(output)")
