import SwiftUI

struct GeneralView: View {
    @ObservedObject var config: AppConfig
    @State private var launchError: String?
    @Binding var isAccessibilityTrusted: Bool

    var body: some View {
        Form {
            Section {
                Toggle("Enable Mouse for Mac", isOn: $config.isEnabled)
                    .onChange(of: config.isEnabled) { enabled in
                        if enabled {
                            EventTapManager.shared.start()
                        } else {
                            EventTapManager.shared.refreshSmoothScroll()
                        }
                        MenuBarController.shared.rebuildMenu()
                    }
            } footer: {
                Text("When off, remapping and scroll changes pause. ⌘Q hides the window; Quit fully only works after Enable is off.")
            }

            Section("Launch & Background") {
                Toggle("Launch at Login", isOn: $config.launchAtLogin)
                    .onChange(of: config.launchAtLogin) { value in
                        launchError = LaunchAtLoginManager.sync(with: value)
                    }

                Toggle("Show in Menu Bar", isOn: $config.showInMenuBar)
                    .onChange(of: config.showInMenuBar) { value in
                        NotificationCenter.default.post(
                            name: .menuBarVisibilityDidChange,
                            object: nil,
                            userInfo: ["visible": value]
                        )
                    }

                if let launchError {
                    Text(launchError)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }

            Section("Status") {
                LabeledContent("Accessibility") {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(isAccessibilityTrusted ? Color.green : Color.orange)
                            .frame(width: 8, height: 8)
                        Text(isAccessibilityTrusted ? "Granted" : "Not Granted")
                            .foregroundStyle(.secondary)
                    }
                }

                LabeledContent("Event Tap") {
                    Text(EventTapManager.shared.isRunning ? "Running" : "Idle")
                        .foregroundStyle(.secondary)
                }

                if !isAccessibilityTrusted {
                    Button("Open Accessibility Settings") {
                        AccessibilityHelper.openAccessibilitySettings()
                    }
                } else if !EventTapManager.shared.isRunning {
                    Button("Start Event Tap") {
                        EventTapManager.shared.restart()
                    }
                }
            }
        }
        .formStyle(.grouped)
        .padding(.top, 4)
    }
}

extension Notification.Name {
    static let menuBarVisibilityDidChange = Notification.Name("MenuBarVisibilityDidChange")
}
