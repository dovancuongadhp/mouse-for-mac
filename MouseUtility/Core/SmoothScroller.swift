import Foundation
import CoreGraphics
import QuartzCore

/// Interpolates discrete (notched) mouse-wheel scroll deltas into a smooth curve
/// at 60 Hz or 120 Hz using CVDisplayLink / a high-frequency timer.
final class SmoothScroller {
    private var pendingDeltaY: Double = 0
    private var pendingDeltaX: Double = 0
    private var displayLink: CVDisplayLink?
    private var timer: Timer?
    private var lastFrameTime: CFTimeInterval = 0
    private let lock = NSLock()

    /// Decay factor per second — higher = snappier.
    private var decayPerSecond: Double = 12.0

    var isRunning: Bool { displayLink != nil || timer != nil }

    func configure(hz: Double) {
        stop()
        guard hz > 0 else { return }

        // Prefer CVDisplayLink when available; fall back to Timer.
        var link: CVDisplayLink?
        let status = CVDisplayLinkCreateWithActiveCGDisplays(&link)
        if status == kCVReturnSuccess, let link {
            displayLink = link
            let callback: CVDisplayLinkOutputCallback = { _, _, _, _, _, userInfo -> CVReturn in
                guard let userInfo else { return kCVReturnSuccess }
                let scroller = Unmanaged<SmoothScroller>.fromOpaque(userInfo).takeUnretainedValue()
                scroller.tick()
                return kCVReturnSuccess
            }
            CVDisplayLinkSetOutputCallback(link, callback, Unmanaged.passUnretained(self).toOpaque())
            CVDisplayLinkStart(link)
            lastFrameTime = CACurrentMediaTime()
        } else {
            let interval = 1.0 / hz
            timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
                self?.tick()
            }
            RunLoop.main.add(timer!, forMode: .common)
            lastFrameTime = CACurrentMediaTime()
        }
    }

    func stop() {
        if let link = displayLink {
            CVDisplayLinkStop(link)
            displayLink = nil
        }
        timer?.invalidate()
        timer = nil
        lock.lock()
        pendingDeltaY = 0
        pendingDeltaX = 0
        lock.unlock()
    }

    /// Enqueues a discrete scroll impulse (line-based mouse wheel).
    func enqueue(deltaY: Double, deltaX: Double) {
        lock.lock()
        pendingDeltaY += deltaY
        pendingDeltaX += deltaX
        lock.unlock()
    }

    private func tick() {
        let now = CACurrentMediaTime()
        let dt = max(now - lastFrameTime, 1.0 / 240.0)
        lastFrameTime = now

        lock.lock()
        let y = pendingDeltaY
        let x = pendingDeltaX
        guard abs(y) > 0.001 || abs(x) > 0.001 else {
            lock.unlock()
            return
        }

        // Exponential decay toward zero.
        let factor = exp(-decayPerSecond * dt)
        let emitY = y * (1.0 - factor)
        let emitX = x * (1.0 - factor)
        pendingDeltaY = y * factor
        pendingDeltaX = x * factor

        // Snap residual noise to zero.
        if abs(pendingDeltaY) < 0.01 { pendingDeltaY = 0 }
        if abs(pendingDeltaX) < 0.01 { pendingDeltaX = 0 }
        lock.unlock()

        postPixelScroll(deltaY: emitY, deltaX: emitX)
    }

    private func postPixelScroll(deltaY: Double, deltaX: Double) {
        // Continuously-flagged pixel scroll so macOS treats it like a trackpad flick.
        guard let event = CGEvent(
            scrollWheelEvent2Source: nil,
            units: .pixel,
            wheelCount: 2,
            wheel1: Int32(deltaY.rounded()),
            wheel2: Int32(deltaX.rounded()),
            wheel3: 0
        ) else { return }

        event.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
        event.post(tap: .cghidEventTap)
    }

    deinit {
        stop()
    }
}
