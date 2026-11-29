import AppKit

enum MenuBarIcon {
    /// - On: filled mouse
    /// - Off: outline only (full opacity — never faded)
    /// - Locked: + lock badge
    static func make(enabled: Bool, locked: Bool) -> NSImage {
        let size = NSSize(width: 22, height: 18)
        let image = NSImage(size: size, flipped: false) { _ in
            let body = NSRect(x: 6.5, y: 0.8, width: 9, height: 16.2)
            let wheel = NSRect(
                x: body.midX - 1.15,
                y: body.minY + body.height * 0.50,
                width: 2.3,
                height: 4.4
            )

            let bodyPath = NSBezierPath(roundedRect: body, xRadius: 4.2, yRadius: 4.2)
            let wheelPath = NSBezierPath(roundedRect: wheel, xRadius: 1.05, yRadius: 1.05)

            if enabled {
                let fillPath = NSBezierPath()
                fillPath.append(bodyPath)
                fillPath.append(wheelPath)
                fillPath.windingRule = .evenOdd
                NSColor.black.setFill()
                fillPath.fill()

                let seam = NSBezierPath()
                seam.move(to: NSPoint(x: body.midX, y: body.maxY - 1.4))
                seam.line(to: NSPoint(x: body.midX, y: wheel.maxY + 0.4))
                if let ctx = NSGraphicsContext.current?.cgContext {
                    ctx.setBlendMode(.destinationOut)
                    seam.lineWidth = 1.0
                    NSColor.black.setStroke()
                    seam.stroke()
                    ctx.setBlendMode(.normal)
                }
            } else {
                // Outline only — same stroke weight, full opacity (no alpha fade).
                NSColor.black.setStroke()
                bodyPath.lineWidth = 1.5
                bodyPath.stroke()
                wheelPath.lineWidth = 1.25
                wheelPath.stroke()
            }

            if locked {
                drawLockBadge(at: NSPoint(x: 14.8, y: 0.3))
            }

            return true
        }
        image.isTemplate = true
        return image
    }

    private static func drawLockBadge(at origin: NSPoint) {
        let bx = origin.x
        let by = origin.y

        let shackle = NSBezierPath()
        shackle.move(to: NSPoint(x: bx + 1.5, y: by + 4.0))
        shackle.line(to: NSPoint(x: bx + 1.5, y: by + 5.4))
        shackle.appendArc(
            withCenter: NSPoint(x: bx + 3.4, y: by + 5.4),
            radius: 1.9,
            startAngle: 180,
            endAngle: 0,
            clockwise: false
        )
        shackle.line(to: NSPoint(x: bx + 5.3, y: by + 4.0))
        NSColor.black.setStroke()
        shackle.lineWidth = 1.15
        shackle.stroke()

        let lockBody = NSRect(x: bx + 0.7, y: by + 0.35, width: 5.4, height: 3.9)
        NSColor.black.setFill()
        NSBezierPath(roundedRect: lockBody, xRadius: 0.8, yRadius: 0.8).fill()
    }
}
