import AppKit
import CoreGraphics

/// Clamps the cursor to the active (or designated) screen so it cannot escape
/// onto secondary monitors — useful for borderless / windowed games.
final class CursorLocker {
    static let shared = CursorLocker()

    /// When true, mouse-move / drag events are clamped.
    private(set) var isLocked: Bool = false

    /// Screen to confine the cursor to. Defaults to the screen containing the cursor.
    private var lockedScreen: NSScreen?

    /// 1-point inset so the cursor doesn't trip display-edge hot corners awkwardly.
    private let edgeInset: CGFloat = 1

    private init() {}

    // MARK: - Lock Control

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

    // MARK: - Event Clamping

    /// Called from the CGEventTap callback for mouseMoved / *Dragged events.
    /// Returns a possibly-warped event, or the original if unlocked / temp-unlocked.
    func processMoveEvent(_ event: CGEvent, tempUnlockActive: Bool) -> Unmanaged<CGEvent>? {
        guard isLocked, !tempUnlockActive, let screen = lockedScreen ?? screenContainingCursor() else {
            return Unmanaged.passUnretained(event)
        }

        let bounds = clampRect(for: screen)
        var loc = event.location

        // CGEvent uses bottom-left origin matching NSScreen.frame.
        var clamped = false
        if loc.x < bounds.minX { loc.x = bounds.minX; clamped = true }
        if loc.x > bounds.maxX { loc.x = bounds.maxX; clamped = true }
        if loc.y < bounds.minY { loc.y = bounds.minY; clamped = true }
        if loc.y > bounds.maxY { loc.y = bounds.maxY; clamped = true }

        if clamped {
            event.location = loc
            // Warp the hardware cursor so subsequent deltas stay coherent.
            CGWarpMouseCursorPosition(loc)
            // Prevent macOS from applying the delta that would escape.
            CGAssociateMouseAndMouseCursorPosition(boolean_t(1))
        }

        return Unmanaged.passUnretained(event)
    }

    // MARK: - Helpers

    private func clampRect(for screen: NSScreen) -> CGRect {
        screen.frame.insetBy(dx: edgeInset, dy: edgeInset)
    }

    private func screenContainingCursor() -> NSScreen? {
        let loc = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(loc, $0.frame, false) }
    }

    private func notifyStateChange() {
        DispatchQueue.main.async {
            AppConfig.shared.isCursorCurrentlyLocked = self.isLocked
            NotificationCenter.default.post(name: .cursorLockDidChange, object: nil, userInfo: ["locked": self.isLocked])
        }
    }
}

extension Notification.Name {
    static let cursorLockDidChange = Notification.Name("CursorLockDidChange")
}
