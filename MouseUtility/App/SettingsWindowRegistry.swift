import AppKit
import SwiftUI

/// Keeps a strong reference to the settings window so Open Settings works
/// after the Dock icon is hidden (window is ordered out, not destroyed).
@MainActor
final class SettingsWindowRegistry: NSObject {
    static let shared = SettingsWindowRegistry()

    private(set) weak var window: NSWindow?
    private var closeInterceptor: CloseInterceptor?

    private override init() {
        super.init()
    }

    func attach(_ window: NSWindow) {
        self.window = window
        window.isReleasedWhenClosed = false
        let interceptor = CloseInterceptor()
        window.delegate = interceptor
        closeInterceptor = interceptor
    }

    func show() {
        _ = NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)

        if let window {
            if window.isMiniaturized { window.deminiaturize(nil) }
            window.makeKeyAndOrderFront(nil)
            return
        }

        // Fallback: ask SwiftUI WindowGroup to recreate, then retry.
        NotificationCenter.default.post(name: .openSettingsWindow, object: nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in
            _ = NSApp.setActivationPolicy(.regular)
            NSApp.activate(ignoringOtherApps: true)
            if let window = self?.window ?? NSApp.windows.first(where: { $0.canBecomeKey && $0.styleMask.contains(.titled) }) {
                self?.attach(window)
                window.makeKeyAndOrderFront(nil)
            }
        }
    }

    func hideAll() {
        for window in NSApp.windows where window.styleMask.contains(.titled) {
            window.orderOut(nil)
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
