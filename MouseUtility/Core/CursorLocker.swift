import AppKit
import CoreGraphics

/// Clamps the cursor to the active (or designated) screen so it cannot escape
/// onto secondary monitors — useful for borderless / windowed games.
final class CursorLocker {
    static let shared = CursorLocker()

    private(set) var isLocked: Bool = false
    private var lockedScreen: NSScreen?

    /// Small inset: keeps hot-corners calm while still allowing LoL edge-pan.
    private let edgeInset: CGFloat = 2

    private init() {
        // Avoid the default ~0.25s mouse-event blackout after CGWarpMouseCursorPosition,
        // which makes the cursor feel stuck at screen edges.
        if let source = CGEventSource(stateID: .combinedSessionState) {
            source.localEventsSuppressionInterval = 0
        }
        if let source = CGEventSource(stateID: .hidSystemState) {
            source.localEventsSuppressionInterval = 0
        }
    }

    // MARK: - Lock Control

    func lock(to screen: NSScreen? = nil) {
        lockedScreen = screen ?? screenContainingCursor() ?? NSScreen.main
        isLocked = lockedScreen != nil
        // Clear any accumulated HID delta from before the lock.
        resetMouseDeltaAssociation()
        notifyStateChange()
    }

    func unlock() {
        isLocked = false
        lockedScreen = nil
        resetMouseDeltaAssociation()
        notifyStateChange()
    }

    func toggle() {
        if isLocked { unlock() } else { lock() }
    }

    // MARK: - Event Clamping

    /// Called from the CGEventTap callback for mouseMoved / *Dragged events.
    func processMoveEvent(_ event: CGEvent, tempUnlockActive: Bool) -> Unmanaged<CGEvent>? {
        guard isLocked, !tempUnlockActive, let screen = lockedScreen ?? screenContainingCursor() else {
            return Unmanaged.passUnretained(event)
        }

        let bounds = clampRect(for: screen)
        var loc = event.location

        var clamped = false
        if loc.x < bounds.minX { loc.x = bounds.minX; clamped = true }
        if loc.x > bounds.maxX { loc.x = bounds.maxX; clamped = true }
        if loc.y < bounds.minY { loc.y = bounds.minY; clamped = true }
        if loc.y > bounds.maxY { loc.y = bounds.maxY; clamped = true }

        if clamped {
            event.location = loc
            // Critical: warp alone leaves a huge "virtual" cursor past the edge.
            // Disconnect → warp → reconnect discards that accumulation so moving
            // back toward the center works immediately (no sticky edge).
            CGAssociateMouseAndMouseCursorPosition(0)
            CGWarpMouseCursorPosition(loc)
            CGAssociateMouseAndMouseCursorPosition(1)
        }

        return Unmanaged.passUnretained(event)
    }

    // MARK: - Helpers

    private func resetMouseDeltaAssociation() {
        CGAssociateMouseAndMouseCursorPosition(0)
        CGAssociateMouseAndMouseCursorPosition(1)
    }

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
