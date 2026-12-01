import AppKit
import SwiftUI

/// Single settings window — retained across Dock-hide so Open Settings / Spotlight
/// reopen the same window instead of spawning another tab.
@MainActor
final class SettingsWindowRegistry: NSObject {
    static let shared = SettingsWindowRegistry()

    /// Strong retain so an ordered-out window is not deallocated.
    private var retainedWindow: NSWindow?
    private var closeInterceptor: CloseInterceptor?

    private override init() {
        super.init()
    }

    func attach(_ window: NSWindow) {
        window.isReleasedWhenClosed = false
        if retainedWindow !== window {
            retainedWindow = window
            let interceptor = CloseInterceptor()
            window.delegate = interceptor
            closeInterceptor = interceptor
        }
        collapseDuplicates(keeping: window)
    }

    func show() {
        _ = NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)

        if let window = retainedWindow ?? existingTitledWindows().first {
            attach(window)
            if window.isMiniaturized { window.deminiaturize(nil) }
            window.makeKeyAndOrderFront(nil)
            return
        }

        // First launch only: ask SwiftUI `Window` scene to materialize once.
        NotificationCenter.default.post(name: .openSettingsWindow, object: nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            guard let self else { return }
            _ = NSApp.setActivationPolicy(.regular)
            NSApp.activate(ignoringOtherApps: true)
            if let window = self.retainedWindow ?? self.existingTitledWindows().first {
                self.attach(window)
                window.makeKeyAndOrderFront(nil)
            }
        }
    }

    func hideAll() {
        for window in existingTitledWindows() {
            window.orderOut(nil)
        }
        if let retainedWindow {
            retainedWindow.orderOut(nil)
        }
    }

    /// Called on activate — if Spotlight somehow spawned extras, keep one.
    func collapseVisibleDuplicatesIfNeeded() {
        let titled = existingTitledWindows()
        guard titled.count > 1 else { return }
        let keeper = retainedWindow ?? titled.first!
        attach(keeper)
        keeper.makeKeyAndOrderFront(nil)
    }

    private func existingTitledWindows() -> [NSWindow] {
        NSApp.windows.filter { $0.styleMask.contains(.titled) && $0.canBecomeKey }
    }

    private func collapseDuplicates(keeping keeper: NSWindow) {
        for window in existingTitledWindows() where window !== keeper {
            window.orderOut(nil)
            window.close()
        }
    }
}

/// Red traffic-light: hide to menu bar instead of destroying the window.
private final class CloseInterceptor: NSObject, NSWindowDelegate {
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        sender.orderOut(nil)
        (NSApp.delegate as? AppDelegate)?.becomeMenuBarOnly()
        return false
    }
}

/// Installs the registry on the SwiftUI hosting window.
struct SettingsWindowAccessor: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView(frame: .zero)
        DispatchQueue.main.async {
            if let window = view.window {
                SettingsWindowRegistry.shared.attach(window)
            }
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            if let window = nsView.window {
                SettingsWindowRegistry.shared.attach(window)
            }
        }
    }
}
