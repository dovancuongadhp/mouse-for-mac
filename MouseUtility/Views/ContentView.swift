import SwiftUI
import Combine

enum SettingsTab: String, CaseIterable, Identifiable {
    case general
    case buttons
    case scrolling
    case cursorLock

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: return "General"
        case .buttons: return "Buttons"
        case .scrolling: return "Scrolling"
        case .cursorLock: return "Gaming"
        }
    }

    var subtitle: String {
        switch self {
        case .general: return "Enable & launch"
        case .buttons: return "Side buttons"
        case .scrolling: return "Speed & reverse"
        case .cursorLock: return "Cursor lock"
        }
    }

    var icon: String {
        switch self {
        case .general: return "gearshape.fill"
        case .buttons: return "computermouse.fill"
        case .scrolling: return "arrow.up.arrow.down.circle.fill"
        case .cursorLock: return "lock.rectangle.on.rectangle.fill"
        }
    }

    var tint: Color {
        switch self {
        case .general: return .gray
        case .buttons: return .blue
        case .scrolling: return .indigo
        case .cursorLock: return .orange
        }
    }
}

struct ContentView: View {
    @StateObject private var config = AppConfig.shared
    @State private var selectedTab: SettingsTab? = .general
    @State private var isAccessibilityTrusted = AccessibilityHelper.isTrusted
    @State private var columnVisibility: NavigationSplitViewVisibility = .all
    @Environment(\.openWindow) private var openWindow

    private let trustCheckTimer = Timer.publish(every: 2.0, on: .main, in: .common).autoconnect()

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            sidebar
                .navigationSplitViewColumnWidth(min: 180, ideal: 200, max: 240)
        } detail: {
            detail
        }
        .navigationTitle("Mouse for Mac")
        .onReceive(trustCheckTimer) { _ in
            // Silent poll only — never prompts.
            let trusted = AccessibilityHelper.isTrusted
            if trusted != isAccessibilityTrusted {
                isAccessibilityTrusted = trusted
                if trusted {
                    EventTapManager.shared.start()
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .accessibilityTrustDidChange)) { _ in
            isAccessibilityTrusted = AccessibilityHelper.isTrusted
            if isAccessibilityTrusted {
                EventTapManager.shared.start()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .openSettingsWindow)) { _ in
            openWindow(id: "settings")
        }
        .background(SettingsWindowAccessor())
        .onAppear {
            isAccessibilityTrusted = AccessibilityHelper.isTrusted
            if isAccessibilityTrusted && !EventTapManager.shared.isRunning {
                EventTapManager.shared.start()
            }
        }
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        List(selection: $selectedTab) {
            Section {
                ForEach(SettingsTab.allCases) { tab in
                    Label {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(tab.title)
                            Text(tab.subtitle)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: tab.icon)
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(tab.tint)
                    }
                    .tag(tab)
                }
            } header: {
                Text("Mouse for Mac")
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .textCase(nil)
                    .padding(.bottom, 4)
            }
        }
        .listStyle(.sidebar)
    }

    // MARK: - Detail

    @ViewBuilder
    private var detail: some View {
        VStack(spacing: 0) {
            if !isAccessibilityTrusted {
                PermissionBanner()
            }

            Group {
                switch selectedTab ?? .general {
                case .general:
                    GeneralView(config: config, isAccessibilityTrusted: $isAccessibilityTrusted)
                case .buttons:
                    ButtonsView(config: config)
                case .scrolling:
                    ScrollingView(config: config)
                case .cursorLock:
                    CursorLockView(config: config)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .navigationTitle((selectedTab ?? .general).title)
    }
}
