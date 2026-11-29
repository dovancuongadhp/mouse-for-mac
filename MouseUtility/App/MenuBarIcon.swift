import AppKit

enum MenuBarIcon {
    /// Simple mouse outline for menu bar (no seam / wheel).
    static func make(locked: Bool = false) -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size, flipped: false) { rect in
            // Elongated mouse body (taller than wide), matching app icon silhouette
            let body = NSRect(x: 5, y: 1.5, width: 8, height: 15)
            let path = NSBezierPath(roundedRect: body, xRadius: 3.6, yRadius: 3.6)
            NSColor.black.setStroke()
            path.lineWidth = 1.5
            path.stroke()

            if locked {
                let badge = NSRect(x: rect.maxX - 7, y: rect.minY + 0.5, width: 6, height: 6)
                NSColor.black.setFill()
                NSBezierPath(ovalIn: badge).fill()
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}
