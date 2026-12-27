import AppKit

// A1 master, in 1024-pixel coordinates with the origin at bottom left.
let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024,
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
let context = NSGraphicsContext.current!.cgContext
context.setShadow(offset: CGSize(width: 0, height: -9), blur: 21,
                  color: NSColor.black.withAlphaComponent(0.11).cgColor)
context.setFillColor(NSColor(srgbRed: 248/255, green: 250/255, blue: 249/255, alpha: 1).cgColor)
context.addPath(CGPath(roundedRect: CGRect(x: 96, y: 96, width: 832, height: 832),
                       cornerWidth: 184, cornerHeight: 184, transform: nil))
context.fillPath()
context.setShadow(offset: .zero, blur: 0, color: nil)

let green = NSColor(srgbRed: 0, green: 133/255, blue: 72/255, alpha: 1)
let mint = NSColor(srgbRed: 114/255, green: 206/255, blue: 157/255, alpha: 1)
context.translateBy(x: 507, y: 521)
context.setLineCap(.round)
let degree = CGFloat.pi / 180
func ring(radius: CGFloat, width: CGFloat, from: CGFloat, to: CGFloat, color: NSColor) {
    context.setStrokeColor(color.cgColor)
    context.setLineWidth(width)
    context.addArc(center: .zero, radius: radius, startAngle: from * degree,
                   endAngle: to * degree, clockwise: false)
    context.strokePath()
}
ring(radius: 266, width: 54, from: 64, to: 273, color: green)
let clearance = (20 + 27) / CGFloat(125.02) / degree
ring(radius: 125.02, width: 40, from: clearance - 18, to: 288 - clearance, color: mint)

context.setStrokeColor(green.cgColor)
context.setLineWidth(26)
for angle: CGFloat in [0, 24, 48] {
    let x = cos(angle * degree), y = sin(angle * degree)
    context.move(to: CGPoint(x: 176*x + 48, y: 176*y + 18))
    context.addLine(to: CGPoint(x: 243*x + 48, y: 243*y + 18))
    context.strokePath()
}

context.rotate(by: -45 * degree)
context.setLineJoin(.round)
context.setLineWidth(12)
context.setFillColor(green.cgColor)
context.move(to: .zero)
for (x, y): (CGFloat, CGFloat) in [(218, 109), (178.76, 26), (287.76, 26),
                                    (287.76, -26), (178.76, -26), (218, -109)] {
    context.addLine(to: CGPoint(x: x, y: y))
}
context.closePath()
context.drawPath(using: .fillStroke)
NSGraphicsContext.restoreGraphicsState()
try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
