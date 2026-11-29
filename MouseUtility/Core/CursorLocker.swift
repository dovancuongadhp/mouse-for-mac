import AppKit
import CoreGraphics

/// 1) Confine cursor to one display (correct AppKit ↔ Quartz conversion)
/// 2) If pointer is still on another display, swallow clicks / drags / scrolls
final class CursorLocker {
    static let shared = CursorLocker()

    private(set) var isLocked: Bool = false
    private var lockedScreen: NSScreen?

    private let baseInset: CGFloat = 2
    private let adjacentInset: CGFloat = 8
    private var watchdog: Timer?

    private init() {
        if let source = CGEventSource(stateID: .combinedSessionState) {
            source.localEventsSuppressionInterval = 0
        }
        if let source = CGEventSource(stateID: .hidSystemState) {
            source.localEventsSuppressionInterval = 0
        }
        CGAssociateMouseAndMouseCursorPosition(1)
    }

    // MARK: - Lock / Unlock

    func lock(to screen: NSScreen? = nil) {
        lockedScreen = screen ?? screenContainingCursor() ?? NSScreen.main
        isLocked = lockedScreen != nil
        CGAssociateMouseAndMouseCursorPosition(1)
        startWatchdog()
        enforceBounds()
        notifyStateChange()
    }

    func unlock() {
        isLocked = false
        lockedScreen = nil
        stopWatchdog()
        CGAssociateMouseAndMouseCursorPosition(1)
        notifyStateChange()
    }

    func toggle() {
        if isLocked { unlock() } else { lock() }
    }

    // MARK: - Interaction block

    /// Block when the *event* (or live cursor) is outside the locked display.
    /// Do NOT treat "live cursor already warped back" as permission to click —
    /// watchdog warps first, which previously let right-clicks through.
    func shouldBlockInteraction(event: CGEvent, tempUnlockActive: Bool) -> Bool {
        guard isLocked, !tempUnlockActive, let locked = lockedScreen else { return false }
        let qFrame = Self.appKitRectToQuartz(locked.frame)
        // Event location is authoritative for the click/scroll being delivered.
        if !qFrame.insetBy(dx: -1, dy: -1).contains(event.location) {
            return true
        }
        // Also block if live pointer is already on another display.
        if !NSMouseInRect(NSEvent.mouseLocation, locked.frame, false) {
            return true
        }
        return false
    }

    /// Warp cursor back onto the locked display (used after swallowing a foreign click).
    func pullBackToLockedScreen() {
        guard isLocked, let screen = lockedScreen else { return }
        let boundsA = appKitClampRect(for: screen)
        let appKitLoc = NSEvent.mouseLocation
        if boundsA.contains(appKitLoc), NSMouseInRect(appKitLoc, screen.frame, false) {
            return
        }
        warpQuartz(Self.appKitToQuartz(nearestPoint(appKitLoc, in: boundsA)))
    }

    func isPointerOnForeignScreen() -> Bool {
        guard let locked = lockedScreen else { return false }
        return !NSMouseInRect(NSEvent.mouseLocation, locked.frame, false)
    }

    // MARK: - Confine from event tap (mouseMoved only ideally)

    func processMoveEvent(_ event: CGEvent, tempUnlockActive: Bool) -> Unmanaged<CGEvent>? {
        guard isLocked, !tempUnlockActive, let screen = lockedScreen else {
            return Unmanaged.passUnretained(event)
        }

        let boundsQ = quartzClampRect(for: screen)
        var loc = event.location

        if !boundsQ.contains(loc) {
            loc = nearestPoint(loc, in: boundsQ)
            event.location = loc
            warpQuartz(loc)
        }

        return Unmanaged.passUnretained(event)
    }

    // MARK: - Watchdog

    private func startWatchdog() {
        stopWatchdog()
        let timer = Timer(timeInterval: 1.0 / 120.0, repeats: true) { [weak self] _ in
            self?.enforceBounds()
        }
        RunLoop.main.add(timer, forMode: .common)
        watchdog = timer
    }

    private func stopWatchdog() {
        watchdog?.invalidate()
        watchdog = nil
    }

    private func enforceBounds() {
        guard isLocked, let screen = lockedScreen else { return }
        if isTempUnlockHeld() { return }

        let appKitLoc = NSEvent.mouseLocation
        let boundsA = appKitClampRect(for: screen)
        if boundsA.contains(appKitLoc), NSMouseInRect(appKitLoc, screen.frame, false) {
            return
        }
        warpQuartz(Self.appKitToQuartz(nearestPoint(appKitLoc, in: boundsA)))
    }

    private func isTempUnlockHeld() -> Bool {
        guard let flag = AppConfig.shared.tempUnlockModifier.cgFlag else { return false }
        let mods = NSEvent.modifierFlags
        switch flag {
        case .maskAlternate: return mods.contains(.option)
        case .maskCommand: return mods.contains(.command)
        case .maskControl: return mods.contains(.control)
        case .maskShift: return mods.contains(.shift)
        default: return false
        }
    }

    private func warpQuartz(_ quartzPoint: CGPoint) {
        CGWarpMouseCursorPosition(quartzPoint)
        CGAssociateMouseAndMouseCursorPosition(0)
        CGAssociateMouseAndMouseCursorPosition(1)
    }

    // MARK: - Coordinates

    private static var primaryHeight: CGFloat {
        let primary = NSScreen.screens.first { $0.frame.origin == .zero }
            ?? NSScreen.main
            ?? NSScreen.screens[0]
        return primary.frame.height
    }

    static func appKitToQuartz(_ p: CGPoint) -> CGPoint {
        CGPoint(x: p.x, y: primaryHeight - p.y)
    }

    static func quartzToAppKit(_ p: CGPoint) -> CGPoint {
        CGPoint(x: p.x, y: primaryHeight - p.y)
    }

    static func appKitRectToQuartz(_ r: CGRect) -> CGRect {
        CGRect(x: r.origin.x, y: primaryHeight - r.maxY, width: r.width, height: r.height)
    }

    private func quartzClampRect(for screen: NSScreen) -> CGRect {
        Self.appKitRectToQuartz(appKitClampRect(for: screen))
    }

    private func appKitClampRect(for screen: NSScreen) -> CGRect {
        let frame = screen.frame
        var left = baseInset, right = baseInset, bottom = baseInset, top = baseInset

        for other in NSScreen.screens where other !== screen {
            let o = other.frame
            if abs(frame.maxX - o.minX) < 4 && frame.minY < o.maxY && frame.maxY > o.minY {
                right = max(right, adjacentInset)
            }
            if abs(o.maxX - frame.minX) < 4 && frame.minY < o.maxY && frame.maxY > o.minY {
                left = max(left, adjacentInset)
            }
            if abs(frame.maxY - o.minY) < 4 && frame.minX < o.maxX && frame.maxX > o.minX {
                top = max(top, adjacentInset)
            }
            if abs(o.maxY - frame.minY) < 4 && frame.minX < o.maxX && frame.maxX > o.minX {
                bottom = max(bottom, adjacentInset)
            }
        }

        return CGRect(
            x: frame.minX + left,
            y: frame.minY + bottom,
            width: max(1, frame.width - left - right),
            height: max(1, frame.height - top - bottom)
        )
    }

    private func nearestPoint(_ point: CGPoint, in rect: CGRect) -> CGPoint {
        CGPoint(
            x: min(max(point.x, rect.minX), rect.maxX),
            y: min(max(point.y, rect.minY), rect.maxY)
        )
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
