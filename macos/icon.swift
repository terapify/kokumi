// Draws the app icon: a drop with layers, for a taste that gives body to the others. Usage: swift icon.swift OUT.iconset
import AppKit

let out = CommandLine.arguments[1]
try! FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)

func draw(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let u = Double(px) / 1024
    func at(_ x: Double, _ y: Double) -> NSPoint { NSPoint(x: x * u, y: (1024 - y) * u) }
    func fill(_ c: UInt32, _ path: NSBezierPath) {
        NSColor(srgbRed: Double(c >> 16 & 255) / 255, green: Double(c >> 8 & 255) / 255, blue: Double(c & 255) / 255, alpha: 1).set()
        path.fill()
    }
    /// Everything below a wavy line. `lift` is how much its first crest goes up.
    func layer(_ y: Double, _ lift: Double) -> NSBezierPath {
        let p = NSBezierPath()
        p.move(to: at(200, y))
        var x = 200.0, up = lift
        while x < 824 {
            p.curve(to: at(x + 156, y), controlPoint1: at(x + 52, y - up), controlPoint2: at(x + 104, y - up))
            x += 156
            up = -up
        }
        p.line(to: at(824, 900))
        p.line(to: at(200, 900))
        p.close()
        return p
    }
    fill(0xdccfff, NSBezierPath(roundedRect: NSRect(x: 100 * u, y: 100 * u, width: 824 * u, height: 824 * u), xRadius: 186 * u, yRadius: 186 * u))
    let drop = NSBezierPath()
    drop.move(to: at(512, 206))
    drop.curve(to: at(752, 604), controlPoint1: at(650, 380), controlPoint2: at(752, 486))
    drop.curve(to: at(512, 840), controlPoint1: at(752, 734), controlPoint2: at(645, 840))
    drop.curve(to: at(272, 604), controlPoint1: at(379, 840), controlPoint2: at(272, 734))
    drop.curve(to: at(512, 206), controlPoint1: at(272, 486), controlPoint2: at(374, 380))
    drop.close()
    drop.addClip()
    fill(0xffffff, drop)
    fill(0x0085ff, layer(500, 44))
    fill(0x10122e, layer(650, -44))
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

for size in [16, 32, 128, 256, 512] {
    try! draw(size).write(to: URL(fileURLWithPath: "\(out)/icon_\(size)x\(size).png"))
    try! draw(size * 2).write(to: URL(fileURLWithPath: "\(out)/icon_\(size)x\(size)@2x.png"))
}
