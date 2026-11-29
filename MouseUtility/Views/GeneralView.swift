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
                        MenuBarController.shared.refreshIcon()
                        MenuBarController.shared.rebuildMenu()
                    }
            } footer: {
                Text("X or ⌘Q → hide Dock, stay in menu bar. Turn off Enable, then Quit → exit completely. Icon: filled=On, outline=Off.")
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

                LabeledContent("Mouse Capture") {
                    Text(EventTapManager.shared.isRunning ? "Active" : "Off")
                        .foregroundStyle(.secondary)
                }

                if !isAccessibilityTrusted {
                    Text("Grant once for this signed build — it will stick across relaunches.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Button("Open Accessibility Settings") {
                        AccessibilityHelper.openAccessibilitySettings()
                    }
                } else if !EventTapManager.shared.isRunning {
                    Button("Start Mouse Capture") {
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
