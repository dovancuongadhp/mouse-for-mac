import SwiftUI

struct PermissionBanner: View {
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "hand.raised.fill")
                .font(.title2)
                .foregroundStyle(.orange)

            VStack(alignment: .leading, spacing: 2) {
                Text("Turn On Accessibility")
                    .font(.headline)
                Text("In System Settings, find “Mouse for Mac” and flip the switch ON. The app will detect it automatically — no need to reopen the permission dialog.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)

            Button("Open System Settings") {
                // Silent — never triggers AXIsProcessTrustedWithOptions prompt spam.
                AccessibilityHelper.openAccessibilitySettings()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.regular)
        }
        .padding(14)
        .background(.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(.orange.opacity(0.35), lineWidth: 1)
        )
        .padding(.horizontal)
        .padding(.top, 8)
    }
}
