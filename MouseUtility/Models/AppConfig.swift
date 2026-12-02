import Foundation
import SwiftUI
import Combine

// MARK: - Shared App Configuration (UserDefaults-backed)

final class AppConfig: ObservableObject {
    static let shared = AppConfig()

    private let defaults = UserDefaults.standard

    // MARK: General

    @Published var isEnabled: Bool {
        didSet { defaults.set(isEnabled, forKey: Keys.enable) }
    }
    @Published var launchAtLogin: Bool {
        didSet { defaults.set(launchAtLogin, forKey: Keys.launchAtLogin) }
    }
    @Published var showInMenuBar: Bool {
        didSet { defaults.set(showInMenuBar, forKey: Keys.showInMenuBar) }
    }

    // MARK: Scrolling

    @Published var reverseScrollVertical: Bool {
        didSet { defaults.set(reverseScrollVertical, forKey: Keys.reverseV) }
    }
    @Published var reverseScrollHorizontal: Bool {
        didSet { defaults.set(reverseScrollHorizontal, forKey: Keys.reverseH) }
    }
    @Published var scrollSmoothness: ScrollSmoothness {
        didSet { defaults.set(scrollSmoothness.rawValue, forKey: Keys.smoothness) }
    }
    @Published var scrollSpeedMultiplier: Double {
        didSet { defaults.set(scrollSpeedMultiplier, forKey: Keys.speed) }
    }

    // MARK: Buttons

    @Published var button4Mappings: [ButtonMapping] {
        didSet { saveMappings(button4Mappings, key: Keys.button4) }
    }
    @Published var button5Mappings: [ButtonMapping] {
        didSet { saveMappings(button5Mappings, key: Keys.button5) }
    }

    // MARK: Cursor Lock

    @Published var cursorLockMode: CursorLockMode {
        didSet { defaults.set(cursorLockMode.rawValue, forKey: Keys.lockMode) }
    }
    @Published var tempUnlockModifier: TempUnlockModifier {
        didSet { defaults.set(tempUnlockModifier.rawValue, forKey: Keys.tempUnlock) }
    }
    @Published var showLockHUD: Bool {
        didSet { defaults.set(showLockHUD, forKey: Keys.showHUD) }
    }
    @Published var autoLockBundleIDs: Set<String> {
        didSet {
            defaults.set(autoLockBundleIDs.sorted().joined(separator: ","), forKey: Keys.autoLockApps)
        }
    }

    /// Live lock state (runtime only — not persisted).
    @Published var isCursorCurrentlyLocked: Bool = false

    private enum Keys {
        static let enable = "enableMouseUtility"
        static let launchAtLogin = "launchAtLogin"
        static let showInMenuBar = "showInMenuBar"
        static let reverseV = "reverseScrollVertical"
        static let reverseH = "reverseScrollHorizontal"
        static let smoothness = "scrollSmoothness"
        static let speed = "scrollSpeedMultiplier"
        static let button4 = "button4Mappings"
        static let button5 = "button5Mappings"
        /// One-shot: drop the old factory Back/Forward seed that swallowed side buttons.
        static let clearedFactorySideButtons = "clearedFactorySideButtonMappings"
        static let lockMode = "cursorLockMode"
        static let tempUnlock = "tempUnlockModifier"
        static let showHUD = "showLockHUD"
        static let autoLockApps = "autoLockBundleIDs"
    }

    private init() {
        isEnabled = defaults.object(forKey: Keys.enable) as? Bool ?? true
        launchAtLogin = defaults.bool(forKey: Keys.launchAtLogin)
        showInMenuBar = defaults.object(forKey: Keys.showInMenuBar) as? Bool ?? true
        reverseScrollVertical = defaults.bool(forKey: Keys.reverseV)
        reverseScrollHorizontal = defaults.bool(forKey: Keys.reverseH)
        // Prefer Off — Reverse must work without smoothness.
        let storedSmooth = defaults.string(forKey: Keys.smoothness) ?? ""
        scrollSmoothness = ScrollSmoothness(rawValue: storedSmooth) ?? .off
        scrollSpeedMultiplier = defaults.object(forKey: Keys.speed) as? Double ?? 1.0
        let rawLock = defaults.string(forKey: Keys.lockMode) ?? ""
        cursorLockMode = CursorLockMode(rawValue: rawLock)
            ?? ([
                "Manual Toggle": CursorLockMode.manual,
                "Manual + Auto": CursorLockMode.both,
            ][rawLock] ?? .manual)
        // Default None so interaction-block on other screens always works unless user opts in.
        tempUnlockModifier = TempUnlockModifier(rawValue: defaults.string(forKey: Keys.tempUnlock) ?? "") ?? .none
        showLockHUD = defaults.object(forKey: Keys.showHUD) as? Bool ?? true

        let rawApps = defaults.string(forKey: Keys.autoLockApps) ?? ""
        autoLockBundleIDs = Set(rawApps.split(separator: ",").map(String.init).filter { !$0.isEmpty })

        button4Mappings = Self.loadMappings(key: Keys.button4, defaults: defaults)
        button5Mappings = Self.loadMappings(key: Keys.button5, defaults: defaults)
        // No factory remap. An empty list passes the real mouse button through,
        // so Back/Forward (or whatever the mouse already did) survives install.
        // Older builds seeded Browser Back/Forward in memory and sometimes on disk;
        // that seed swallows Button 4/5 and posts ⌘[ / ⌘], which drops the buttons
        // on a Mac where that shortcut is not the system action.
        if !defaults.bool(forKey: Keys.clearedFactorySideButtons) {
            if Self.isUneditedFactorySeed(button4Mappings, action: .browserBack) {
                button4Mappings = []
                saveMappings([], key: Keys.button4)
            }
            if Self.isUneditedFactorySeed(button5Mappings, action: .browserForward) {
                button5Mappings = []
                saveMappings([], key: Keys.button5)
            }
            defaults.set(true, forKey: Keys.clearedFactorySideButtons)
        }
    }

    /// True only for the single Click → Browser Back/Forward row this app used to insert.
    /// Anything the user edited (extra row, other action, shortcut, drag) is left alone.
    static func isUneditedFactorySeed(_ mappings: [ButtonMapping], action: MappableAction) -> Bool {
        guard mappings.count == 1, let mapping = mappings.first else { return false }
        return mapping.trigger == .click
            && mapping.dragDirection == nil
            && mapping.customShortcut == nil
            && mapping.action == action
    }

    private func saveMappings(_ mappings: [ButtonMapping], key: String) {
        if let data = try? JSONEncoder().encode(mappings) {
            defaults.set(data, forKey: key)
        }
    }

    private static func loadMappings(key: String, defaults: UserDefaults) -> [ButtonMapping] {
        guard let data = defaults.data(forKey: key),
              let decoded = try? JSONDecoder().decode([ButtonMapping].self, from: data) else {
            return []
        }
        return decoded
    }
}

// MARK: - Enums

enum ScrollSmoothness: String, CaseIterable, Identifiable {
    case off = "Off"
    case regular = "Regular"
    case high = "High"

    var id: String { rawValue }

    var interpolationHz: Double? {
        switch self {
        case .off: return nil
        case .regular: return 60
        case .high: return 120
        }
    }
}

enum CursorLockMode: String, CaseIterable, Identifiable {
    case manual = "Menu Bar / Hotkey"
    case autoApps = "Auto-Lock on Selected Apps"
    case both = "Both"

    var id: String { rawValue }
}

enum TempUnlockModifier: String, CaseIterable, Identifiable {
    case none = "None"
    case option = "Option (⌥)"
    case command = "Command (⌘)"
    case control = "Control (⌃)"
    case shift = "Shift (⇧)"

    var id: String { rawValue }

    var cgFlag: CGEventFlags? {
        switch self {
        case .none: return nil
        case .option: return .maskAlternate
        case .command: return .maskCommand
        case .control: return .maskControl
        case .shift: return .maskShift
        }
    }
}
