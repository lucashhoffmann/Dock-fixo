// Draws the installer window background. Usage: swift dmg-background.swift out.png
import AppKit
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1200, pixelsHigh: 800, bitsPerSample: 8, samplesPerPixel: 4,
    hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
rep.size = NSSize(width: 600, height: 400)  // 144 dpi: sharp on Retina
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
NSColor(srgbRed: 0.94, green: 0.96, blue: 1, alpha: 1).setFill()
NSRect(x: 0, y: 0, width: 600, height: 400).fill()
let blue = NSColor(srgbRed: 0.10, green: 0.16, blue: 0.36, alpha: 1)
let style = NSMutableParagraphStyle(); style.alignment = .center
("Arraste o DockFixo para Aplicativos" as NSString).draw(in: NSRect(x: 0, y: 318, width: 600, height: 34), withAttributes:
    [.font: NSFont.systemFont(ofSize: 22, weight: .semibold), .foregroundColor: blue, .paragraphStyle: style])
blue.setStroke()
let a = NSBezierPath(); a.lineWidth = 7; a.lineCapStyle = .round; a.lineJoinStyle = .round
a.move(to: NSPoint(x: 260, y: 200)); a.line(to: NSPoint(x: 340, y: 200))
a.move(to: NSPoint(x: 318, y: 222)); a.line(to: NSPoint(x: 340, y: 200)); a.line(to: NSPoint(x: 318, y: 178))
a.stroke()
NSGraphicsContext.current!.flushGraphics()
try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
