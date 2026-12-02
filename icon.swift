// Draws AppIcon.icns. Run only to change the icon: swift icon.swift
import AppKit

func rounded(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> NSBezierPath {
    NSBezierPath(roundedRect: NSRect(x: x, y: y, width: w, height: h), xRadius: r, yRadius: r)
}

func draw() {  // 1024 x 1024 canvas, origin bottom-left
    NSGradient(starting: NSColor(srgbRed: 0.10, green: 0.16, blue: 0.36, alpha: 1),
               ending: NSColor(srgbRed: 0.25, green: 0.48, blue: 0.95, alpha: 1))!
        .draw(in: rounded(100, 100, 824, 824, 185), angle: 90)
    NSColor.white.setFill()
    rounded(212, 330, 600, 420, 44).fill()      // monitor
    rounded(462, 250, 100, 90, 0).fill()        // stand
    rounded(372, 226, 280, 40, 20).fill()       // base
    NSColor(srgbRed: 0.10, green: 0.16, blue: 0.36, alpha: 1).setFill()
    rounded(244, 362, 536, 356, 22).fill()      // screen
    NSColor(white: 1, alpha: 0.25).setFill()
    rounded(302, 378, 420, 88, 26).fill()       // Dock
    let tiles: [NSColor] = [.systemRed, .systemOrange, .systemGreen, .systemTeal, .systemPurple]
    for (i, c) in tiles.enumerated() { c.setFill(); rounded(322 + CGFloat(i) * 80, 392, 60, 60, 15).fill() }
    NSColor.white.set()
    let shackle = NSBezierPath()                // padlock
    shackle.lineWidth = 24
    shackle.move(to: NSPoint(x: 466, y: 590))
    shackle.line(to: NSPoint(x: 466, y: 630))
    shackle.appendArc(withCenter: NSPoint(x: 512, y: 630), radius: 46, startAngle: 180, endAngle: 0, clockwise: true)
    shackle.line(to: NSPoint(x: 558, y: 590))
    shackle.stroke()
    rounded(432, 492, 160, 112, 22).fill()
}

let set = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).iconset")
try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
for pt in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let px = pt * scale
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSGraphicsContext.current!.cgContext.scaleBy(x: CGFloat(px) / 1024, y: CGFloat(px) / 1024)
        draw()
        NSGraphicsContext.current!.flushGraphics()
        try rep.representation(using: .png, properties: [:])!
            .write(to: set.appendingPathComponent("icon_\(pt)x\(pt)\(scale == 2 ? "@2x" : "").png"))
    }
}
let p = try Process.run(URL(fileURLWithPath: "/usr/bin/iconutil"), arguments: ["-c", "icns", set.path, "-o", "AppIcon.icns"])
p.waitUntilExit()
try FileManager.default.removeItem(at: set)
exit(p.terminationStatus)
