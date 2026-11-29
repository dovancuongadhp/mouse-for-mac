import Foundation
import AppKit
import Carbon.HIToolbox

// MARK: - Button Trigger & Action Models

struct ButtonMapping: Identifiable, Codable, Equatable {
    var id: UUID
    var trigger: ButtonTrigger
    var dragDirection: DragDirection?
    var action: MappableAction
    var customShortcut: KeyboardShortcut?

    init(
        id: UUID = UUID(),
        trigger: ButtonTrigger = .click,
        dragDirection: DragDirection? = nil,
        action: MappableAction = .none,
        customShortcut: KeyboardShortcut? = nil
    ) {
        self.id = id
        self.trigger = trigger
        self.dragDirection = dragDirection
        self.action = action
        self.customShortcut = customShortcut
    }
}

enum ButtonTrigger: String, CaseIterable, Codable, Identifiable {
    case click = "Click"
    case doubleClick = "Double Click"
    case clickAndDrag = "Click and Drag"

    var id: String { rawValue }
}

enum DragDirection: String, CaseIterable, Codable, Identifiable {
    case up = "Up"
    case down = "Down"
    case left = "Left"
    case right = "Right"

    var id: String { rawValue }
}

enum MappableAction: String, CaseIterable, Codable, Identifiable {
    case none = "None / Pass-through"
    case missionControl = "Mission Control"
    case appExpose = "App Exposé"
    case showDesktop = "Show Desktop"
    case launchpad = "Launchpad"
    case lookUp = "Look Up & Quick Look"
    case moveLeftSpace = "Move Left a Space"
    case moveRightSpace = "Move Right a Space"
    case browserBack = "Browser Back (⌘[)"
    case browserForward = "Browser Forward (⌘])"
    case customShortcut = "Custom Keyboard Shortcut"

    var id: String { rawValue }
}

struct KeyboardShortcut: Codable, Equatable, Hashable {
    var keyCode: UInt16
    var modifiers: UInt64
    var characters: String

    var displayString: String {
        var parts: [String] = []
        let flags = CGEventFlags(rawValue: modifiers)
        if flags.contains(.maskControl) { parts.append("⌃") }
        if flags.contains(.maskAlternate) { parts.append("⌥") }
        if flags.contains(.maskShift) { parts.append("⇧") }
        if flags.contains(.maskCommand) { parts.append("⌘") }
        parts.append(characters.uppercased())
        return parts.joined()
    }

    var cgFlags: CGEventFlags {
        CGEventFlags(rawValue: modifiers)
    }
}

// MARK: - Action Executor

enum ActionExecutor {
    static func perform(_ action: MappableAction, customShortcut: KeyboardShortcut? = nil) {
        switch action {
        case .none:
            break

        case .customShortcut:
            if let shortcut = customShortcut {
                postKey(keyCode: CGKeyCode(shortcut.keyCode), flags: shortcut.cgFlags)
            }

        case .missionControl:
            // Prefer launching Mission Control.app — more reliable than synthesizing ⌃↑
            if openApp(at: "/System/Applications/Mission Control.app") { return }
            postKey(keyCode: CGKeyCode(kVK_UpArrow), flags: .maskControl)

        case .appExpose:
            // App Exposé / Mission Control current app — ⌃↓
            postKey(keyCode: CGKeyCode(kVK_DownArrow), flags: .maskControl)

        case .showDesktop:
            // Show Desktop — typically F11 (keycode 103) when bound in Keyboard settings
            postKey(keyCode: 103, flags: [])

        case .launchpad:
            if openApp(at: "/System/Applications/Launchpad.app") { return }
            postKey(keyCode: CGKeyCode(kVK_F4), flags: [])

        case .lookUp:
            postKey(keyCode: CGKeyCode(kVK_ANSI_D), flags: [.maskCommand, .maskControl])

        case .moveLeftSpace:
            postKey(keyCode: CGKeyCode(kVK_LeftArrow), flags: .maskControl)

        case .moveRightSpace:
            postKey(keyCode: CGKeyCode(kVK_RightArrow), flags: .maskControl)

        case .browserBack:
            postKey(keyCode: CGKeyCode(kVK_ANSI_LeftBracket), flags: .maskCommand)

        case .browserForward:
            postKey(keyCode: CGKeyCode(kVK_ANSI_RightBracket), flags: .maskCommand)
        }
    }

    @discardableResult
    private static func openApp(at path: String) -> Bool {
        let url = URL(fileURLWithPath: path)
        guard FileManager.default.fileExists(atPath: path) else { return false }
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
        return true
    }

    private static func postKey(keyCode: CGKeyCode, flags: CGEventFlags) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.02) {
            guard let source = CGEventSource(stateID: .combinedSessionState) else { return }
            let down = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true)
            let up = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false)
            down?.flags = flags
            up?.flags = flags
            down?.post(tap: .cgSessionEventTap)
            up?.post(tap: .cgSessionEventTap)
        }
    }
}
