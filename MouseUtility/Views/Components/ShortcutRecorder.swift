import SwiftUI
import AppKit
import Carbon.HIToolbox

/// Records a keyboard combination by listening for the next key-down event.
struct ShortcutRecorder: View {
    @Binding var shortcut: KeyboardShortcut?
    @State private var isRecording = false
    @State private var monitor: Any?

    var body: some View {
        HStack {
            Text(shortcut?.displayString ?? "Click to record…")
                .font(.system(.body, design: .monospaced))
                .foregroundStyle(shortcut == nil ? .secondary : .primary)
                .frame(minWidth: 100, alignment: .leading)

            Button(isRecording ? "Listening…" : "Record") {
                if isRecording {
                    stopRecording()
                } else {
                    startRecording()
                }
            }
            .buttonStyle(.bordered)
            .tint(isRecording ? .red : .accentColor)

            if shortcut != nil {
                Button(role: .destructive) {
                    shortcut = nil
                } label: {
                    Image(systemName: "xmark.circle.fill")
                }
                .buttonStyle(.borderless)
                .help("Clear shortcut")
            }
        }
        .onDisappear { stopRecording() }
    }

    private func startRecording() {
        isRecording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            // Escape cancels
            if event.keyCode == UInt16(kVK_Escape) {
                stopRecording()
                return nil
            }

            var flags: CGEventFlags = []
            if event.modifierFlags.contains(.command) { flags.insert(.maskCommand) }
            if event.modifierFlags.contains(.option) { flags.insert(.maskAlternate) }
            if event.modifierFlags.contains(.control) { flags.insert(.maskControl) }
            if event.modifierFlags.contains(.shift) { flags.insert(.maskShift) }

            let chars = event.charactersIgnoringModifiers?.uppercased() ?? "?"
            shortcut = KeyboardShortcut(
                keyCode: event.keyCode,
                modifiers: flags.rawValue,
                characters: chars
            )
            stopRecording()
            return nil // swallow
        }
    }

    private func stopRecording() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
        isRecording = false
    }
}
