import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        if !AccessibilityHelper.isTrusted {
            AccessibilityHelper.requestTrustIfNeeded()
        }

        MenuBarController.shared.setup()

        if AccessibilityHelper.isTrusted {
            EventTapManager.shared.start()
        }

        AutoLockMonitor.shared.start()
        _ = LaunchAtLoginManager.sync(with: AppConfig.shared.launchAtLogin)

        NSApp.setActivationPolicy(.regular)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    /// ⌘Q / Quit: nếu app vẫn Enable → chỉ đóng cửa sổ, giữ menu bar.
    /// Chỉ thoát hẳn khi đã Turn Off (Enable = false).
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if AppConfig.shared.isEnabled {
            for window in NSApp.windows {
                window.close()
            }
            // Ensure menubar stays visible
            if AppConfig.shared.showInMenuBar {
                MenuBarController.shared.show()
            }
            return .terminateCancel
        }

        EventTapManager.shared.stop()
        AutoLockMonitor.shared.stop()
        return .terminateNow
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            NSApp.activate(ignoringOtherApps: true)
            for window in NSApp.windows {
                window.makeKeyAndOrderFront(nil)
            }
            // If no windows left, reopen via notification for SwiftUI WindowGroup
            if NSApp.windows.isEmpty {
                NotificationCenter.default.post(name: .openSettingsWindow, object: nil)
            }
        }
        return true
    }
}

extension Notification.Name {
    static let openSettingsWindow = Notification.Name("OpenSettingsWindow")
}
