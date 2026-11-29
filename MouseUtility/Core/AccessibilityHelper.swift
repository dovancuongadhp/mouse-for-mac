import ApplicationServices
import AppKit

enum AccessibilityHelper {
    /// Returns whether this process is trusted for Accessibility APIs.
    static var isTrusted: Bool {
        AXIsProcessTrusted()
    }

    /// Prompts the user (once) for Accessibility access if not already trusted.
    @discardableResult
    static func requestTrustIfNeeded() -> Bool {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    /// Opens System Settings → Privacy & Security → Accessibility.
    static func openAccessibilitySettings() {
        let urls = [
            "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility",
            "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Accessibility"
        ]
        for urlString in urls {
            if let url = URL(string: urlString) {
                NSWorkspace.shared.open(url)
                return
            }
        }
    }
}
