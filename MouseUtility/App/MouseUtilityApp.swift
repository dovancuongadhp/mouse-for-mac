import SwiftUI

@main
struct MouseUtilityApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        WindowGroup("Mouse for Mac", id: "settings") {
            ContentView()
                .frame(minWidth: 700, minHeight: 480)
        }
        .windowStyle(.automatic)
        .windowToolbarStyle(.unified)
        .defaultSize(width: 760, height: 520)
        .commands {
            CommandGroup(replacing: .newItem) {}
            // ⌘Q → terminate request → AppDelegate cancels if still Enable
            CommandGroup(replacing: .appTermination) {
                Button("Quit Mouse for Mac") {
                    NSApp.terminate(nil)
                }
                .keyboardShortcut("q", modifiers: .command)
            }
        }
    }
}
