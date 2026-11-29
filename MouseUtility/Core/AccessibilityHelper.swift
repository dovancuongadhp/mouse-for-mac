import ApplicationServices
import AppKit

enum AccessibilityHelper {
    private static let didPromptKey = "didPromptAccessibilityOnce"

    /// Silent check — never shows a system dialog.
    static var isTrusted: Bool {
        AXIsProcessTrusted()
    }

    /// Opens Privacy & Security → Accessibility without showing the spammy AX prompt.
    static func openAccessibilitySettings() {
        let urls = [
            "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility",
            "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Accessibility"
        ]
        for urlString in urls {
            if let url = URL(string: urlString), NSWorkspace.shared.open(url) {
                return
            }
        }
    }

    /// At most ONE system prompt for the lifetime of this install.
    /// Prefer the in-app banner + Open System Settings instead of calling this repeatedly.
    @discardableResult
    static func promptSystemDialogOnceIfNeeded() -> Bool {
        if isTrusted { return true }
        if UserDefaults.standard.bool(forKey: didPromptKey) {
            // Already prompted before — just open Settings, no dialog spam.
            openAccessibilitySettings()
            return false
        }
        UserDefaults.standard.set(true, forKey: didPromptKey)
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }
}
