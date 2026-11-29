import SwiftUI

struct CaptureZone: View {
    let detectedButton: String?
    let isArmed: Bool

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "plus.circle")
                .font(.system(size: 36, weight: .light))
                .foregroundStyle(isArmed ? Color.accentColor : .secondary)

            Text("Move pointer inside and click Button 4 or Button 5 to detect")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 320)

            if let detectedButton {
                Text("Detected: \(detectedButton)")
                    .font(.headline)
                    .foregroundStyle(Color.accentColor)
                    .transition(.opacity.combined(with: .scale))
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 140)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(
                    style: StrokeStyle(lineWidth: 1.5, dash: [7, 5])
                )
                .foregroundStyle(isArmed ? Color.accentColor : Color.secondary.opacity(0.45))
        )
        .animation(.easeInOut(duration: 0.2), value: detectedButton)
        .animation(.easeInOut(duration: 0.2), value: isArmed)
    }
}
