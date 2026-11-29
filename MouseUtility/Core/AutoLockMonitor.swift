import AppKit

/// Watches frontmost-app changes and engages / disengages cursor lock
/// for apps listed in `AppConfig.autoLockBundleIDs`.
final class AutoLockMonitor {
    static let shared = AutoLockMonitor()

    private var observer: NSObjectProtocol?
    private var wasAutoLocked = false

    private init() {}

    func start() {
        guard observer == nil else { return }
        observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            self?.handleActivation(note)
        }
        // Evaluate current frontmost app immediately.
        if let app = NSWorkspace.shared.frontmostApplication {
            evaluate(bundleID: app.bundleIdentifier)
        }
    }

    func stop() {
        if let observer {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
            self.observer = nil
        }
    }

    private func handleActivation(_ note: Notification) {
        guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else {
            return
        }
        evaluate(bundleID: app.bundleIdentifier)
    }

    private func evaluate(bundleID: String?) {
        let config = AppConfig.shared
        let mode = config.cursorLockMode
        guard mode == .autoApps || mode == .both else { return }

        let shouldLock = bundleID.map { config.autoLockBundleIDs.contains($0) } ?? false

        if shouldLock && !CursorLocker.shared.isLocked {
            CursorLocker.shared.lock()
            wasAutoLocked = true
            if config.showLockHUD {
                // Re-use EventTapManager HUD via notification
                NotificationCenter.default.post(
                    name: .cursorLockDidChange,
                    object: nil,
                    userInfo: ["locked": true, "auto": true]
                )
            }
        } else if !shouldLock && wasAutoLocked {
            // Cmd+Tab / switch away → unlock
            CursorLocker.shared.unlock()
            wasAutoLocked = false
        }
    }
}
