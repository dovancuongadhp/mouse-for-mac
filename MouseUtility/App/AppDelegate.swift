import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var accessibilityPollTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        MenuBarController.shared.setup()

        if AccessibilityHelper.isTrusted {
            EventTapManager.shared.start()
        }

        startAccessibilityPolling()
        AutoLockMonitor.shared.start()
        _ = LaunchAtLoginManager.sync(with: AppConfig.shared.launchAtLogin)

        DispatchQueue.main.async { [weak self] in
            self?.showSettings()
        }
    }

    private func startAccessibilityPolling() {
        accessibilityPollTimer?.invalidate()
        accessibilityPollTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] timer in
            guard AccessibilityHelper.isTrusted else { return }
            if !EventTapManager.shared.isRunning {
                EventTapManager.shared.start()
            }
            timer.invalidate()
            self?.accessibilityPollTimer = nil
            NotificationCenter.default.post(name: .accessibilityTrustDidChange, object: nil, userInfo: ["trusted": true])
        }
        if let timer = accessibilityPollTimer {
            RunLoop.main.add(timer, forMode: .common)
        }
    }

    /// Red traffic-light / last window closed → menu bar only (no Dock).
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        becomeMenuBarOnly()
        return false
    }

    /// ⌘Q / Quit:
    /// - Enable ON  → hide Dock, keep menu bar
    /// - Enable OFF → fully exit
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if AppConfig.shared.isEnabled {
            for window in NSApp.windows {
                window.close()
            }
            becomeMenuBarOnly()
            Task { @MainActor in
                MenuBarController.shared.rebuildMenu()
                MenuBarController.shared.refreshIcon()
            }
            return .terminateCancel
        }

        accessibilityPollTimer?.invalidate()
        EventTapManager.shared.stop()
        AutoLockMonitor.shared.stop()
        return .terminateNow
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showSettings()
        return true
    }

    func becomeMenuBarOnly() {
        NSApp.hide(nil)
        DispatchQueue.main.async {
            let ok = NSApp.setActivationPolicy(.accessory)
            if !ok {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                    _ = NSApp.setActivationPolicy(.accessory)
                }
            }
            Task { @MainActor in
                if AppConfig.shared.showInMenuBar {
                    MenuBarController.shared.show()
                }
            }
        }
    }

    func becomeRegularApp() {
        _ = NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func showSettings() {
        becomeRegularApp()
        var found = false
        for window in NSApp.windows where window.canBecomeKey {
            window.makeKeyAndOrderFront(nil)
            found = true
        }
        if !found {
            NotificationCenter.default.post(name: .openSettingsWindow, object: nil)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                _ = NSApp.setActivationPolicy(.regular)
                NSApp.activate(ignoringOtherApps: true)
                for window in NSApp.windows {
                    window.makeKeyAndOrderFront(nil)
                }
            }
        }
    }
}

extension Notification.Name {
    static let openSettingsWindow = Notification.Name("OpenSettingsWindow")
    static let accessibilityTrustDidChange = Notification.Name("AccessibilityTrustDidChange")
}
