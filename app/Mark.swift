import AppKit

/// The menu bar icon: a worn stone. Filled when sound is on, outlined when it's off.
/// A template image, so macOS colors it for light and dark menu bars.
enum Mark {
    static let on = draw(true), off = draw(false)

    private static func draw(_ on: Bool) -> NSImage {
        let i = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            let stone = outline(), shine = NSBezierPath()
            shine.move(to: NSPoint(x: 4.9, y: 9.4))
            shine.curve(to: NSPoint(x: 9.2, y: 12.4), controlPoint1: NSPoint(x: 5.4, y: 11.2), controlPoint2: NSPoint(x: 7, y: 12.3))
            shine.lineWidth = 1.5; shine.lineCapStyle = .round; stone.lineWidth = 1.4
            NSColor.black.set()
            if on {
                stone.fill()
                NSGraphicsContext.current?.compositingOperation = .clear
                shine.stroke()
            } else { stone.stroke(); shine.stroke() }
            return true
        }
        i.isTemplate = true; i.accessibilityDescription = on ? "Seaglass, sound on" : "Seaglass, sound off"
        return i
    }
    private static func outline() -> NSBezierPath {
        let p = [(1.6, 8.2), (4.2, 13.4), (9.6, 15.2), (14.6, 13.2), (16.5, 8.6), (13.6, 4.2), (8.2, 2.9), (3.6, 4.4)].map { NSPoint(x: $0.0, y: $0.1) }
        let b = NSBezierPath(), n = p.count; b.move(to: p[0])
        for i in 0..<n {
            let a = p[(i + n - 1) % n], c = p[i], d = p[(i + 1) % n], e = p[(i + 2) % n]
            b.curve(to: d, controlPoint1: NSPoint(x: c.x + (d.x - a.x) / 6, y: c.y + (d.y - a.y) / 6),
                    controlPoint2: NSPoint(x: d.x - (e.x - c.x) / 6, y: d.y - (e.y - c.y) / 6))
        }
        b.close(); return b
    }
}
