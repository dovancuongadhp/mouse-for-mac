import AppKit
import SwiftUI

@MainActor
final class MenuBarController: NSObject {
    static let shared = MenuBarController()

    private var statusItem: NSStatusItem?
    private var visibilityObserver: NSObjectProtocol?
    private var lockObserver: NSObjectProtocol?

    private override init() {
        super.init()
    }

    func setup() {
        visibilityObserver = NotificationCenter.default.addObserver(
            forName: .menuBarVisibilityDidChange,
            object: nil,
            queue: .main
        ) { [weak self] note in
            let visible = (note.userInfo?["visible"] as? Bool) ?? true
            Task { @MainActor in
                if visible { self?.show() } else { self?.hide() }
            }
        }

        lockObserver = NotificationCenter.default.addObserver(
            forName: .cursorLockDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.refreshIcon()
                self?.rebuildMenu()
            }
        }

        // Always show by default; preference can hide later.
        if AppConfig.shared.showInMenuBar {
            show()
        } else {
            // Prefer visible menubar so the app isn't "lost" after ⌘Q.
            AppConfig.shared.showInMenuBar = true
            show()
        }
    }

    func show() {
        if statusItem == nil {
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            item.isVisible = true
            statusItem = item
        }
        refreshIcon()
        rebuildMenu()
    }

    func hide() {
        if let item = statusItem {
            NSStatusBar.system.removeStatusItem(item)
            statusItem = nil
        }
    }

    private func refreshIcon() {
        guard let button = statusItem?.button else { return }
        let locked = AppConfig.shared.isCursorCurrentlyLocked
        let image = MenuBarIcon.make(locked: locked)
        button.image = image
        button.imagePosition = .imageOnly
        button.toolTip = locked ? "Mouse for Mac — Cursor Locked" : "Mouse for Mac"
    }

    func rebuildMenu() {
        guard let statusItem else { return }
        let config = AppConfig.shared
        let menu = NSMenu()

        let enableItem = NSMenuItem(
            title: "Enable Mouse for Mac",
            action: #selector(toggleEnabled),
            keyEquivalent: ""
        )
        enableItem.target = self
        enableItem.state = config.isEnabled ? .on : .off
        menu.addItem(enableItem)

        let reverseItem = NSMenuItem(
            title: "Reverse Mouse Scroll",
            action: #selector(toggleReverseScroll),
            keyEquivalent: ""
        )
        reverseItem.target = self
        reverseItem.state = config.reverseScrollVertical ? .on : .off
        menu.addItem(reverseItem)

        let lockItem = NSMenuItem(
            title: "Cursor Lock",
            action: #selector(toggleCursorLock),
            keyEquivalent: "l"
        )
        lockItem.keyEquivalentModifierMask = [.option, .command]
        lockItem.target = self
        lockItem.state = config.isCursorCurrentlyLocked ? .on : .off
        menu.addItem(lockItem)

        menu.addItem(.separator())

        let settingsItem = NSMenuItem(
            title: "Open Settings…",
            action: #selector(openSettings),
            keyEquivalent: ","
        )
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: config.isEnabled ? "Quit (turn off Enable first)" : "Quit Mouse for Mac",
            action: #selector(quit),
            keyEquivalent: "q"
        )
        quitItem.target = self
        quitItem.isEnabled = !config.isEnabled
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    @objc private func toggleEnabled() {
        AppConfig.shared.isEnabled.toggle()
        if AppConfig.shared.isEnabled {
            EventTapManager.shared.start()
        } else {
            EventTapManager.shared.refreshSmoothScroll()
        }
        rebuildMenu()
    }

    @objc private func toggleReverseScroll() {
        let next = !AppConfig.shared.reverseScrollVertical
        AppConfig.shared.reverseScrollVertical = next
        AppConfig.shared.reverseScrollHorizontal = next
        rebuildMenu()
    }

    @objc private func toggleCursorLock() {
        CursorLocker.shared.toggle()
        refreshIcon()
        rebuildMenu()
    }

    @objc private func openSettings() {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        var found = false
        for window in NSApp.windows where window.canBecomeKey {
            window.makeKeyAndOrderFront(nil)
            found = true
        }
        if !found {
            NotificationCenter.default.post(name: .openSettingsWindow, object: nil)
        }
    }

    @objc private func quit() {
        guard !AppConfig.shared.isEnabled else {
            let alert = NSAlert()
            alert.messageText = "Turn off Enable first"
            alert.informativeText = "Uncheck “Enable Mouse for Mac” in Settings (or the menu), then Quit to fully exit. ⌘Q only hides the window."
            alert.alertStyle = .informational
            alert.addButton(withTitle: "OK")
            alert.runModal()
            return
        }
        NSApp.terminate(nil)
    }
}
