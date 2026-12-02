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
    @State private var selectedTab: SettingsTab = .general
    @State private var isAccessibilityTrusted = AccessibilityHelper.isTrusted
    @Environment(\.openWindow) private var openWindow

    private let trustCheckTimer = Timer.publish(every: 2.0, on: .main, in: .common).autoconnect()

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider()
            detail
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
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
        VStack(alignment: .leading, spacing: 2) {
            Text("Mouse for Mac")
                .font(.headline)
                .padding(.horizontal, 12)
                .padding(.top, 14)
                .padding(.bottom, 8)

            ForEach(SettingsTab.allCases) { tab in
                sidebarButton(tab)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .frame(width: 220)
        .frame(maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private func sidebarButton(_ tab: SettingsTab) -> some View {
        let selected = selectedTab == tab
        return Button {
            selectedTab = tab
        } label: {
            HStack(spacing: 10) {
                Image(systemName: tab.icon)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(tab.tint)
                    .frame(width: 22)
                VStack(alignment: .leading, spacing: 1) {
                    Text(tab.title)
                        .foregroundStyle(.primary)
                    Text(tab.subtitle)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(selected ? Color.accentColor.opacity(0.18) : Color.clear)
            )
            .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Detail

    private var detail: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(selectedTab.title)
                .font(.title2.weight(.semibold))
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 4)

            if !isAccessibilityTrusted {
                PermissionBanner()
            }

            detailPage
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color(nsColor: .controlBackgroundColor))
    }

    @ViewBuilder
    private var detailPage: some View {
        switch selectedTab {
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
}
