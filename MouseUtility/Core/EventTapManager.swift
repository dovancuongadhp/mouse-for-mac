import AppKit
import CoreGraphics
import Carbon.HIToolbox
import QuartzCore

/// Central CGEventTap — scroll reverse, side-button remap, cursor lock.
/// Reverse scroll is independent of smoothness. Never changes pointer speed.
final class EventTapManager {
    static let shared = EventTapManager()

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private let smoothScroller = SmoothScroller()

    private var buttonDownTime: [Int32: CFTimeInterval] = [:]
    private var buttonDownLocation: [Int32: CGPoint] = [:]
    private var lastClickTime: [Int32: CFTimeInterval] = [:]
    private var clickCount: [Int32: Int] = [:]
    private var dragFired: Set<Int32> = []
    private var pendingClickWork: [Int32: DispatchWorkItem] = [:]
    private let dragThreshold: CGFloat = 20
    private let doubleClickInterval: CFTimeInterval = 0.28

    var isCaptureModeActive = false
    var onButtonCaptured: ((Int32) -> Void)?

    /// Last side-button CG number seen (for UI diagnostics).
    private(set) var lastSideButtonNumber: Int32?
    private(set) var isRunning: Bool = false

    private init() {}

    // MARK: - Lifecycle

    func start() {
        guard eventTap == nil else {
            if let tap = eventTap { CGEvent.tapEnable(tap: tap, enable: true) }
            isRunning = eventTap != nil
            return
        }
        guard AccessibilityHelper.isTrusted else {
            isRunning = false
            NSLog("[Mouse for Mac] Accessibility not trusted — event tap not installed.")
            return
        }

        let mask: CGEventMask =
            (1 << CGEventType.scrollWheel.rawValue) |
            (1 << CGEventType.leftMouseDown.rawValue) |
            (1 << CGEventType.leftMouseUp.rawValue) |
            (1 << CGEventType.rightMouseDown.rawValue) |
            (1 << CGEventType.rightMouseUp.rawValue) |
            (1 << CGEventType.otherMouseDown.rawValue) |
            (1 << CGEventType.otherMouseUp.rawValue) |
            (1 << CGEventType.otherMouseDragged.rawValue) |
            (1 << CGEventType.mouseMoved.rawValue) |
            (1 << CGEventType.leftMouseDragged.rawValue) |
            (1 << CGEventType.rightMouseDragged.rawValue) |
            (1 << CGEventType.keyDown.rawValue)

        let callback: CGEventTapCallBack = { _, type, event, refcon in
            guard let refcon else { return Unmanaged.passUnretained(event) }
            let manager = Unmanaged<EventTapManager>.fromOpaque(refcon).takeUnretainedValue()
            return manager.handle(type: type, event: event)
        }

        let tap =
            CGEvent.tapCreate(
                tap: .cgSessionEventTap,
                place: .headInsertEventTap,
                options: .defaultTap,
                eventsOfInterest: mask,
                callback: callback,
                userInfo: Unmanaged.passUnretained(self).toOpaque()
            )
            ?? CGEvent.tapCreate(
                tap: .cghidEventTap,
                place: .headInsertEventTap,
                options: .defaultTap,
                eventsOfInterest: mask,
                callback: callback,
                userInfo: Unmanaged.passUnretained(self).toOpaque()
            )

        guard let tap else {
            isRunning = false
            NSLog("[Mouse for Mac] Failed to create CGEventTap.")
            return
        }

        eventTap = tap
        runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        isRunning = true
        refreshSmoothScroll()
        NSLog("[Mouse for Mac] Event tap started.")
    }

    func stop() {
        smoothScroller.stop()
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
            runLoopSource = nil
        }
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
            eventTap = nil
        }
        isRunning = false
    }

    func restart() {
        stop()
        start()
    }

    func refreshSmoothScroll() {
        let config = AppConfig.shared
        if let hz = config.scrollSmoothness.interpolationHz, config.isEnabled {
            smoothScroller.configure(hz: hz)
        } else {
            smoothScroller.stop()
        }
    }

    // MARK: - Dispatch

    private func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = eventTap { CGEvent.tapEnable(tap: tap, enable: true) }
            return Unmanaged.passUnretained(event)
        }

        let config = AppConfig.shared

        if type == .keyDown {
            return handleHotkey(event: event, config: config)
        }

        // Cursor lock: block interactions on foreign screens FIRST, then confine moves.
        if CursorLocker.shared.isLocked {
            let tempUnlock = isTempUnlockHeld(event: event, config: config)

            // Clicks / drags / scrolls on the other display → swallow (khóa thao tác)
            if isInteractionEvent(type),
               CursorLocker.shared.shouldBlockInteraction(event: event, tempUnlockActive: tempUnlock) {
                CursorLocker.shared.pullBackToLockedScreen()
                return nil
            }

            // mouseMoved (and remaining drags on the locked screen) → confine
            if isMoveOrDrag(type) {
                return CursorLocker.shared.processMoveEvent(event, tempUnlockActive: tempUnlock)
            }
        }

        guard config.isEnabled else {
            return Unmanaged.passUnretained(event)
        }

        switch type {
        case .scrollWheel:
            return handleScroll(event: event, config: config)
        case .otherMouseDown:
            return handleOtherMouseDown(event: event, config: config)
        case .otherMouseUp:
            return handleOtherMouseUp(event: event, config: config)
        case .otherMouseDragged:
            return handleOtherMouseDragged(event: event, config: config)
        default:
            return Unmanaged.passUnretained(event)
        }
    }

    private func isMoveOrDrag(_ type: CGEventType) -> Bool {
        type == .mouseMoved
            || type == .leftMouseDragged
            || type == .rightMouseDragged
            || type == .otherMouseDragged
    }

    private func isInteractionEvent(_ type: CGEventType) -> Bool {
        switch type {
        case .leftMouseDown, .leftMouseUp,
             .rightMouseDown, .rightMouseUp,
             .otherMouseDown, .otherMouseUp,
             .leftMouseDragged, .rightMouseDragged, .otherMouseDragged,
             .scrollWheel:
            return true
        default:
            return false
        }
    }

    private func isTempUnlockHeld(event: CGEvent, config: AppConfig) -> Bool {
        guard let flag = config.tempUnlockModifier.cgFlag else { return false }
        return event.flags.contains(flag)
    }

    // MARK: - Device filter

    private func isExternalMouseScroll(_ event: CGEvent) -> Bool {
        event.getIntegerValueField(.scrollWheelEventIsContinuous) == 0
    }

    private func isSideButton(_ buttonNumber: Int64) -> Bool {
        // CG: 3 = Button 4, 4 = Button 5 (also accept 5/6 from some drivers)
        buttonNumber >= 3 && buttonNumber <= 6
    }

    // MARK: - Scroll
    // Reverse is ALWAYS applied when enabled — smoothness only chooses delivery style.

    private func handleScroll(event: CGEvent, config: AppConfig) -> Unmanaged<CGEvent>? {
        guard isExternalMouseScroll(event) else {
            return Unmanaged.passUnretained(event)
        }

        let reverseV = config.reverseScrollVertical
        let reverseH = config.reverseScrollHorizontal
        let speed = config.scrollSpeedMultiplier
        let wantSmooth = config.scrollSmoothness != .off && smoothScroller.isRunning

        if !reverseV && !reverseH && abs(speed - 1.0) < 0.001 && !wantSmooth {
            return Unmanaged.passUnretained(event)
        }

        var lineY = event.getIntegerValueField(.scrollWheelEventDeltaAxis1)
        var lineX = event.getIntegerValueField(.scrollWheelEventDeltaAxis2)
        var pointY = event.getDoubleValueField(.scrollWheelEventPointDeltaAxis1)
        var pointX = event.getDoubleValueField(.scrollWheelEventPointDeltaAxis2)
        var fixedY = event.getIntegerValueField(.scrollWheelEventFixedPtDeltaAxis1)
        var fixedX = event.getIntegerValueField(.scrollWheelEventFixedPtDeltaAxis2)

        // Apply reverse (independent of smoothness)
        if reverseV {
            lineY = -lineY
            pointY = -pointY
            fixedY = -fixedY
        }
        if reverseH {
            lineX = -lineX
            pointX = -pointX
            fixedX = -fixedX
        }

        // Apply scroll-wheel speed multiplier (not pointer speed)
        if abs(speed - 1.0) > 0.001 {
            lineY = Int64((Double(lineY) * speed).rounded())
            lineX = Int64((Double(lineX) * speed).rounded())
            pointY *= speed
            pointX *= speed
            fixedY = Int64((Double(fixedY) * speed).rounded())
            fixedX = Int64((Double(fixedX) * speed).rounded())
        }

        // Optional smoothness: swallow discrete notch → interpolate pixels
        if wantSmooth {
            let emitY = pointY != 0 ? pointY : Double(lineY) * 20.0
            let emitX = pointX != 0 ? pointX : Double(lineX) * 20.0
            smoothScroller.enqueue(deltaY: emitY, deltaX: emitX)
            return nil
        }

        // Reverse / speed without smoothness:
        // Modify the live event in place across ALL delta fields, then also
        // re-post a clean line event so drivers that ignore in-place edits still reverse.
        event.setIntegerValueField(.scrollWheelEventDeltaAxis1, value: lineY)
        event.setIntegerValueField(.scrollWheelEventDeltaAxis2, value: lineX)
        event.setDoubleValueField(.scrollWheelEventPointDeltaAxis1, value: pointY)
        event.setDoubleValueField(.scrollWheelEventPointDeltaAxis2, value: pointX)
        event.setIntegerValueField(.scrollWheelEventFixedPtDeltaAxis1, value: fixedY)
        event.setIntegerValueField(.scrollWheelEventFixedPtDeltaAxis2, value: fixedX)

        // If the mouse only reports line deltas of ±1, in-place is enough.
        // If line is 0 but point/fixed carry the motion, posting a synthetic
        // line event from the point delta keeps reverse working after turning Smoothness Off.
        if lineY == 0 && lineX == 0 && (pointY != 0 || pointX != 0 || fixedY != 0 || fixedX != 0) {
            let synthY = pointY != 0 ? Int32((pointY / 10.0).rounded()) : Int32((Double(fixedY) / 65536.0).rounded())
            let synthX = pointX != 0 ? Int32((pointX / 10.0).rounded()) : Int32((Double(fixedX) / 65536.0).rounded())
            let y = synthY == 0 ? (pointY > 0 || fixedY > 0 ? Int32(1) : Int32(-1)) : synthY
            let x = synthX
            postDiscreteScroll(wheel1: y, wheel2: x)
            return nil
        }

        return Unmanaged.passUnretained(event)
    }

    private func postDiscreteScroll(wheel1: Int32, wheel2: Int32) {
        guard let source = CGEventSource(stateID: .combinedSessionState),
              let ev = CGEvent(
                scrollWheelEvent2Source: source,
                units: .line,
                wheelCount: 2,
                wheel1: wheel1,
                wheel2: wheel2,
                wheel3: 0
              ) else { return }
        ev.setIntegerValueField(.scrollWheelEventIsContinuous, value: 0)
        ev.post(tap: .cgSessionEventTap)
    }

    // MARK: - Side buttons

    private func handleOtherMouseDown(event: CGEvent, config: AppConfig) -> Unmanaged<CGEvent>? {
        let buttonNumber = event.getIntegerValueField(.mouseEventButtonNumber)

        // Capture mode: report any extra button
        if isCaptureModeActive {
            lastSideButtonNumber = Int32(buttonNumber)
            DispatchQueue.main.async { self.onButtonCaptured?(Int32(buttonNumber)) }
            return nil
        }

        guard isSideButton(buttonNumber) else {
            return Unmanaged.passUnretained(event)
        }

        let btn = Int32(buttonNumber)
        lastSideButtonNumber = btn

        let mappings = mappingsFor(button: btn, config: config)
        let hasRemap = mappings.contains { $0.action != .none }
        guard hasRemap else {
            return Unmanaged.passUnretained(event)
        }

        let now = CACurrentMediaTime()
        buttonDownTime[btn] = now
        buttonDownLocation[btn] = event.location
        dragFired.remove(btn)

        if let last = lastClickTime[btn], now - last < doubleClickInterval {
            clickCount[btn] = (clickCount[btn] ?? 1) + 1
        } else {
            clickCount[btn] = 1
        }
        lastClickTime[btn] = now

        // Cancel any pending single-click from a previous down
        pendingClickWork[btn]?.cancel()
        pendingClickWork[btn] = nil

        // Double-click: fire immediately on second down
        if (clickCount[btn] ?? 0) >= 2,
           let match = mappings.first(where: { $0.trigger == .doubleClick && $0.action != .none }) {
            clickCount[btn] = 0
            buttonDownTime.removeValue(forKey: btn)
            DispatchQueue.main.async {
                ActionExecutor.perform(match.action, customShortcut: match.customShortcut)
            }
            return nil
        }

        // Single-click mapping: fire on mouse-up (or after drag check). Swallow down.
        return nil
    }

    private func handleOtherMouseDragged(event: CGEvent, config: AppConfig) -> Unmanaged<CGEvent>? {
        let buttonNumber = event.getIntegerValueField(.mouseEventButtonNumber)
        guard isSideButton(buttonNumber) else {
            return Unmanaged.passUnretained(event)
        }

        let btn = Int32(buttonNumber)
        guard let startLoc = buttonDownLocation[btn], !dragFired.contains(btn) else {
            return Unmanaged.passUnretained(event)
        }

        let current = event.location
        let dx = current.x - startLoc.x
        let dy = current.y - startLoc.y

        if hypot(dx, dy) >= dragThreshold {
            let direction = abs(dx) > abs(dy)
                ? (dx > 0 ? DragDirection.right : .left)
                : (dy > 0 ? DragDirection.up : .down)
            let mappings = mappingsFor(button: btn, config: config)
            if let match = mappings.first(where: {
                $0.trigger == .clickAndDrag && $0.dragDirection == direction && $0.action != .none
            }) {
                dragFired.insert(btn)
                buttonDownTime.removeValue(forKey: btn)
                pendingClickWork[btn]?.cancel()
                DispatchQueue.main.async {
                    ActionExecutor.perform(match.action, customShortcut: match.customShortcut)
                }
            }
        }

        return Unmanaged.passUnretained(event)
    }

    private func handleOtherMouseUp(event: CGEvent, config: AppConfig) -> Unmanaged<CGEvent>? {
        let buttonNumber = event.getIntegerValueField(.mouseEventButtonNumber)
        guard isSideButton(buttonNumber) else {
            return Unmanaged.passUnretained(event)
        }

        let btn = Int32(buttonNumber)

        if dragFired.remove(btn) != nil {
            buttonDownLocation.removeValue(forKey: btn)
            return nil
        }

        guard buttonDownTime.removeValue(forKey: btn) != nil else {
            return Unmanaged.passUnretained(event)
        }
        buttonDownLocation.removeValue(forKey: btn)

        let mappings = mappingsFor(button: btn, config: config)
        // Only fire Click if this wasn't consumed as double-click
        if let match = mappings.first(where: { $0.trigger == .click && $0.action != .none }) {
            DispatchQueue.main.async {
                ActionExecutor.perform(match.action, customShortcut: match.customShortcut)
            }
            return nil
        }

        return Unmanaged.passUnretained(event)
    }

    private func mappingsFor(button: Int32, config: AppConfig) -> [ButtonMapping] {
        switch button {
        case 3: return config.button4Mappings
        case 4: return config.button5Mappings
        // Some drivers report Button 5 as 5
        case 5: return config.button5Mappings
        default: return []
        }
    }

    // MARK: - Hotkey

    private func handleHotkey(event: CGEvent, config: AppConfig) -> Unmanaged<CGEvent>? {
        let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
        let flags = event.flags
        let isOptCmdL =
            keyCode == Int64(kVK_ANSI_L) &&
            flags.contains(.maskAlternate) &&
            flags.contains(.maskCommand)
        let isF9 = keyCode == Int64(kVK_F9)

        if (isOptCmdL || isF9), config.cursorLockMode == .manual || config.cursorLockMode == .both {
            DispatchQueue.main.async {
                CursorLocker.shared.toggle()
            }
            return nil
        }
        return Unmanaged.passUnretained(event)
    }
}
