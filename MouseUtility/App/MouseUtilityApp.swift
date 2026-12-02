import SwiftUI

@main
struct MouseUtilityApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        // Single `Window` (not WindowGroup) — Spotlight / reopen must not spawn tabs.
        Window("Mouse for Mac", id: "settings") {
            ContentView()
                .frame(minWidth: 700, maxWidth: .infinity, minHeight: 480, maxHeight: .infinity)
        }
        .windowStyle(.automatic)
        .windowToolbarStyle(.unified)
        .defaultSize(width: 760, height: 520)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandGroup(after: .appInfo) {
                Button("Settings…") {
                    (NSApp.delegate as? AppDelegate)?.showSettings()
                }
                .keyboardShortcut(",", modifiers: .command)
            }
            // ⌘Q → AppDelegate: Enable ON = menu bar; Enable OFF = full quit
            CommandGroup(replacing: .appTermination) {
                Button("Quit") {
                    NSApp.terminate(nil)
                }
                .keyboardShortcut("q", modifiers: .command)
            }
        }
    }
}
