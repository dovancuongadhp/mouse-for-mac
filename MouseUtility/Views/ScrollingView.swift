import SwiftUI

struct ScrollingView: View {
    @ObservedObject var config: AppConfig

    var body: some View {
        Form {
            Section {
                Toggle(isOn: Binding(
                    get: { config.reverseScrollVertical },
                    set: { value in
                        config.reverseScrollVertical = value
                        config.reverseScrollHorizontal = value
                    }
                )) {
                    Text("Reverse Mouse Scroll")
                }
                .toggleStyle(.checkbox)
            } footer: {
                Text("Independent of Smoothness. Only the external mouse wheel — not pointer speed, not Trackpad.")
            }

            Section {
                Picker("Scroll Smoothness", selection: $config.scrollSmoothness) {
                    ForEach(ScrollSmoothness.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: config.scrollSmoothness) { _ in
                    EventTapManager.shared.refreshSmoothScroll()
                }

                Text(smoothnessHelp)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } header: {
                Text("Smoothness")
            } footer: {
                Text("Optional only. A notched mouse wheel cannot feel like a Trackpad — leave Off unless you want softer steps.")
            }

            Section {
                HStack {
                    Text("0.5×")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Slider(value: $config.scrollSpeedMultiplier, in: 0.5...3.0, step: 0.1)
                    Text("3.0×")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                LabeledContent("Scroll wheel multiplier") {
                    Text(String(format: "%.1f×", config.scrollSpeedMultiplier))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            } header: {
                Text("Scroll Wheel Speed")
            } footer: {
                Text("How far each wheel notch scrolls. Never changes system mouse pointer speed.")
            }
        }
        .formStyle(.grouped)
        .padding(.top, 4)
    }

    private var smoothnessHelp: String {
        switch config.scrollSmoothness {
        case .off:
            return "Recommended. Raw wheel steps; Reverse still works when checked."
        case .regular:
            return "60 Hz interpolation for discrete scroll wheels."
        case .high:
            return "120 Hz interpolation for ProMotion displays."
        }
    }
}
