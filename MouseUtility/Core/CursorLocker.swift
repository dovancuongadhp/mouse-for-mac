import AppKit
import CoreGraphics

/// When locked: cursor may freely cross displays, but clicks / drags / scrolls
/// on any screen other than the one locked at enable-time are swallowed.
final class CursorLocker {
    static let shared = CursorLocker()

    private(set) var isLocked: Bool = false
    private var lockedScreen: NSScreen?

    private init() {}

    // MARK: - Lock / Unlock

    func lock(to screen: NSScreen? = nil) {
        lockedScreen = screen ?? screenContainingCursor() ?? NSScreen.main
        isLocked = lockedScreen != nil
        notifyStateChange()
    }

    func unlock() {
        isLocked = false
        lockedScreen = nil
        notifyStateChange()
    }

    func toggle() {
        if isLocked { unlock() } else { lock() }
    }

    // MARK: - Interaction block

    /// True when the event (or live cursor) is outside the locked display.
    func shouldBlockInteraction(event: CGEvent, tempUnlockActive: Bool) -> Bool {
        guard isLocked, !tempUnlockActive, let locked = lockedScreen else { return false }
        let qFrame = Self.appKitRectToQuartz(locked.frame)
        if !qFrame.insetBy(dx: -1, dy: -1).contains(event.location) {
            return true
        }
        if !NSMouseInRect(NSEvent.mouseLocation, locked.frame, false) {
            return true
        }
        return false
    }

    // MARK: - Coordinates

    private static var primaryHeight: CGFloat {
        let primary = NSScreen.screens.first { $0.frame.origin == .zero }
            ?? NSScreen.main
            ?? NSScreen.screens[0]
        return primary.frame.height
    }

    static func appKitRectToQuartz(_ r: CGRect) -> CGRect {
        CGRect(x: r.origin.x, y: primaryHeight - r.maxY, width: r.width, height: r.height)
    }

    private func screenContainingCursor() -> NSScreen? {
        let loc = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(loc, $0.frame, false) }
    }

    private func notifyStateChange() {
        DispatchQueue.main.async {
            AppConfig.shared.isCursorCurrentlyLocked = self.isLocked
            NotificationCenter.default.post(
                name: .cursorLockDidChange,
                object: nil,
                userInfo: ["locked": self.isLocked]
            )
        }
    }
}

extension Notification.Name {
    static let cursorLockDidChange = Notification.Name("CursorLockDidChange")
}
