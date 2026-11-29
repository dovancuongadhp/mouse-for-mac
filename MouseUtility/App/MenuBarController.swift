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

        if AppConfig.shared.showInMenuBar {
            show()
        } else {
            AppConfig.shared.showInMenuBar = true
            show()
        }
    }

    func show() {
        if statusItem == nil {
            let item = NSStatusBar.system.statusItem(withLength: 24)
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

    func refreshIcon() {
        guard let button = statusItem?.button else { return }
        let config = AppConfig.shared
        let enabled = config.isEnabled
        let locked = config.isCursorCurrentlyLocked

        button.image = MenuBarIcon.make(enabled: enabled, locked: locked)
        button.imagePosition = .imageOnly
        button.appearsDisabled = false
        // Never fade — Off is outline-only at full opacity.
        button.alphaValue = 1.0

        var tip = "Mouse for Mac"
        if !enabled {
            tip += " — Off"
        } else if locked {
            tip += " — On · Cursor Locked"
        } else {
            tip += " — On"
            if config.reverseScrollVertical {
                tip += " · Reverse Scroll"
            }
        }
        button.toolTip = tip
    }

    func rebuildMenu() {
        guard let statusItem else { return }
        let config = AppConfig.shared
        let menu = NSMenu()

        let statusTitle: String = {
            if !config.isEnabled { return "Status: Off" }
            if config.isCursorCurrentlyLocked { return "Status: On · Cursor Locked" }
            var parts = ["Status: On"]
            if config.reverseScrollVertical { parts.append("Reverse Scroll") }
            return parts.joined(separator: " · ")
        }()
        let statusRow = NSMenuItem(title: statusTitle, action: nil, keyEquivalent: "")
        statusRow.isEnabled = false
        menu.addItem(statusRow)
        menu.addItem(.separator())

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

        // ⌘Q: Enable ON → menu bar; Enable OFF → full quit
        let quitItem = NSMenuItem(
            title: config.isEnabled ? "Quit to Menu Bar" : "Quit Mouse for Mac",
            action: #selector(handleQuit),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)

        if config.isEnabled {
            let hint = NSMenuItem(
                title: "Turn off Enable first to quit completely",
                action: nil,
                keyEquivalent: ""
            )
            hint.isEnabled = false
            menu.addItem(hint)
        }

        statusItem.menu = menu
    }

    @objc private func toggleEnabled() {
        AppConfig.shared.isEnabled.toggle()
        if AppConfig.shared.isEnabled {
            EventTapManager.shared.start()
        } else {
            EventTapManager.shared.refreshSmoothScroll()
        }
        refreshIcon()
        rebuildMenu()
    }

    @objc private func toggleReverseScroll() {
        let next = !AppConfig.shared.reverseScrollVertical
        AppConfig.shared.reverseScrollVertical = next
        AppConfig.shared.reverseScrollHorizontal = next
        refreshIcon()
        rebuildMenu()
    }

    @objc private func toggleCursorLock() {
        CursorLocker.shared.toggle()
        refreshIcon()
        rebuildMenu()
    }

    @objc private func openSettings() {
        if let delegate = NSApp.delegate as? AppDelegate {
            delegate.showSettings()
        } else {
            NSApp.setActivationPolicy(.regular)
            NSApp.activate(ignoringOtherApps: true)
            NotificationCenter.default.post(name: .openSettingsWindow, object: nil)
        }
    }

    /// Hide settings → menu bar only (keep window alive for Open Settings).
    @objc func quitToMenuBar() {
        SettingsWindowRegistry.shared.hideAll()
        if let delegate = NSApp.delegate as? AppDelegate {
            delegate.becomeMenuBarOnly()
        } else {
            NSApp.setActivationPolicy(.accessory)
        }
        show()
        refreshIcon()
    }

    @objc private func handleQuit() {
        // Goes through applicationShouldTerminate — smart Enable check.
        NSApp.terminate(nil)
    }
}
