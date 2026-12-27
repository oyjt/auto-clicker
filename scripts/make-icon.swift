import AppKit

// Reference-led mark: two open rings and cursor, in readable green on a light gray-white tile.
let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
let tile = NSBezierPath(roundedRect: CGRect(x: 96, y: 96, width: 832, height: 832), xRadius: 184, yRadius: 184)
let shadow = NSShadow()
shadow.shadowColor = NSColor.black.withAlphaComponent(0.14)
shadow.shadowBlurRadius = 22
shadow.shadowOffset = NSSize(width: 0, height: -10)
shadow.set()
NSColor(srgbRed: 0.96, green: 0.97, blue: 0.96, alpha: 1).setFill()
tile.fill()
NSShadow().set()

let green = NSColor(srgbRed: 3 / 255, green: 125 / 255, blue: 62 / 255, alpha: 1)
for radius: CGFloat in [253, 142] {
    let ring = NSBezierPath()
    ring.appendArc(withCenter: CGPoint(x: 500, y: 545), radius: radius, startAngle: -4, endAngle: 244, clockwise: false)
    green.setStroke()
    ring.lineWidth = 52
    ring.lineCapStyle = .round
    ring.stroke()
}

let cursor = NSBezierPath()
cursor.move(to: CGPoint(x: 493, y: 553))
cursor.line(to: CGPoint(x: 501, y: 317))
cursor.line(to: CGPoint(x: 560, y: 376))
cursor.line(to: CGPoint(x: 618, y: 248))
cursor.line(to: CGPoint(x: 683, y: 278))
cursor.line(to: CGPoint(x: 625, y: 405))
cursor.line(to: CGPoint(x: 716, y: 410))
cursor.close()
green.setFill()
cursor.fill()
cursor.lineWidth = 14
cursor.lineJoinStyle = .round
green.setStroke()
cursor.stroke()
NSGraphicsContext.restoreGraphicsState()
try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
