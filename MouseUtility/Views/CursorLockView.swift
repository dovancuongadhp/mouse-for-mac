import SwiftUI
import AppKit

struct CursorLockView: View {
    @ObservedObject var config: AppConfig
    @State private var installedApps: [AppEntry] = []
    @State private var runningApps: [AppEntry] = []

    var body: some View {
        Form {
            Section {
                Toggle("Cursor Currently Locked", isOn: Binding(
                    get: { config.isCursorCurrentlyLocked },
                    set: { locked in
                        if locked {
                            CursorLocker.shared.lock()
                        } else {
                            CursorLocker.shared.unlock()
                        }
                    }
                ))

                Picker("Lock Mode", selection: $config.cursorLockMode) {
                    ForEach(CursorLockMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
            } header: {
                Text("Status")
            } footer: {
                Text("Keeps the cursor on this display. If it still slips onto another monitor, clicks / scrolls there are blocked.")
            }

            Section {
                LabeledContent("Hotkey") {
                    Text("⌥⌘L  or  F9")
                        .font(.system(.body, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                Toggle("Show HUD Notification", isOn: $config.showLockHUD)

                Picker("Temporary Unlock Modifier", selection: $config.tempUnlockModifier) {
                    ForEach(TempUnlockModifier.allCases) { mod in
                        Text(mod.rawValue).tag(mod)
                    }
                }
            } header: {
                Text("Hotkey & Options")
            } footer: {
                Text("Menu bar Cursor Lock is enough for most people. Hotkey is optional. Temporary Unlock lets you click the other monitor while holding a modifier.")
            }

            if config.cursorLockMode == .autoApps || config.cursorLockMode == .both {
                Section("Auto-Lock Apps") {
                    if runningApps.isEmpty && installedApps.isEmpty {
                        Text("No apps found.")
                            .foregroundStyle(.secondary)
                    }

                    if !runningApps.isEmpty {
                        Text("Running")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        ForEach(runningApps) { app in
                            AppToggleRow(app: app, isOn: bindingFor(app.bundleID))
                        }
                    }

                    if !installedApps.isEmpty {
                        Text("Applications")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .padding(.top, 4)
                        ForEach(installedApps.prefix(40)) { app in
                            AppToggleRow(app: app, isOn: bindingFor(app.bundleID))
                        }
                    }

                    Button("Refresh List") {
                        refreshApps()
                    }
                }
            }
        }
        .formStyle(.grouped)
        .padding(.top, 4)
        .onAppear { refreshApps() }
    }

    private func bindingFor(_ bundleID: String) -> Binding<Bool> {
        Binding(
            get: { config.autoLockBundleIDs.contains(bundleID) },
            set: { enabled in
                var set = config.autoLockBundleIDs
                if enabled {
                    set.insert(bundleID)
                } else {
                    set.remove(bundleID)
                }
                config.autoLockBundleIDs = set
            }
        )
    }

    private func refreshApps() {
        // Running apps
        runningApps = NSWorkspace.shared.runningApplications
            .compactMap { app -> AppEntry? in
                guard let id = app.bundleIdentifier,
                      let name = app.localizedName,
                      app.activationPolicy == .regular else { return nil }
                return AppEntry(bundleID: id, name: name, icon: app.icon)
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }

        // /Applications scan
        let fm = FileManager.default
        let urls = (try? fm.contentsOfDirectory(
            at: URL(fileURLWithPath: "/Applications"),
            includingPropertiesForKeys: nil
        )) ?? []

        installedApps = urls
            .filter { $0.pathExtension == "app" }
            .compactMap { url -> AppEntry? in
                guard let bundle = Bundle(url: url),
                      let id = bundle.bundleIdentifier else { return nil }
                let name = bundle.object(forInfoDictionaryKey: "CFBundleName") as? String
                    ?? url.deletingPathExtension().lastPathComponent
                let icon = NSWorkspace.shared.icon(forFile: url.path)
                return AppEntry(bundleID: id, name: name, icon: icon)
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
}

// MARK: - Helpers

struct AppEntry: Identifiable {
    var id: String { bundleID }
    let bundleID: String
    let name: String
    let icon: NSImage?
}

private struct AppToggleRow: View {
    let app: AppEntry
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            HStack(spacing: 8) {
                if let icon = app.icon {
                    Image(nsImage: icon)
                        .resizable()
                        .frame(width: 20, height: 20)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(app.name)
                    Text(app.bundleID)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
        }
    }
}
