import SwiftUI

struct ButtonsView: View {
    @ObservedObject var config: AppConfig
    @State private var isArmed = false
    @State private var detectedLabel: String?
    @State private var selectedButton: SideButton = .button4

    enum SideButton: String, CaseIterable, Identifiable {
        case button4 = "Button 4"
        case button5 = "Button 5"
        var id: String { rawValue }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                CaptureZone(detectedButton: detectedLabel, isArmed: isArmed)
                    .padding(.horizontal)

                HStack {
                    Button {
                        isArmed.toggle()
                        EventTapManager.shared.isCaptureModeActive = isArmed
                        if isArmed { detectedLabel = nil }
                    } label: {
                        Label(
                            isArmed ? "Listening… click Button 4/5" : "Detect Side Button",
                            systemImage: isArmed ? "ear.fill" : "plus.viewfinder"
                        )
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(isArmed ? .red : .accentColor)

                    if isArmed {
                        Button("Cancel") {
                            isArmed = false
                            EventTapManager.shared.isCaptureModeActive = false
                        }
                        .buttonStyle(.bordered)
                    }
                }
                .padding(.horizontal)

                Text("No mapping keeps the system side button. Add one only when you want to replace it. If Logi Options+ (or similar) remaps side buttons, set those buttons to Disabled/Generic there first — otherwise macOS never sees Button 4/5.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal)

                Picker("Configure", selection: $selectedButton) {
                    ForEach(SideButton.allCases) { btn in
                        Text(btn.rawValue).tag(btn)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .padding(.horizontal)

                mappingSection(for: selectedButton)

                Spacer(minLength: 20)
            }
            .padding(.top, 12)
            .padding(.bottom, 16)
        }
        .onAppear {
            EventTapManager.shared.onButtonCaptured = { buttonNumber in
                switch buttonNumber {
                case 3:
                    detectedLabel = "Button 4 (CG \(buttonNumber))"
                    selectedButton = .button4
                case 4, 5:
                    detectedLabel = "Button 5 (CG \(buttonNumber))"
                    selectedButton = .button5
                default:
                    detectedLabel = "CG button \(buttonNumber)"
                }
                isArmed = false
                EventTapManager.shared.isCaptureModeActive = false
            }
        }
        .onDisappear {
            isArmed = false
            EventTapManager.shared.isCaptureModeActive = false
            EventTapManager.shared.onButtonCaptured = nil
        }
    }

    @ViewBuilder
    private func mappingSection(for button: SideButton) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(button.rawValue)
                    .font(.headline)
                Spacer()
                Button {
                    appendMapping(for: button)
                } label: {
                    Label("Add Mapping", systemImage: "plus")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            .padding(.horizontal)

            let mappings = currentMappings(for: button)
            if mappings.isEmpty {
                Text("No mappings yet. Add one, then assign an action.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal)
            }

            ForEach(Array(mappings.indices), id: \.self) { index in
                MappingRow(
                    mapping: mappingBinding(for: button, index: index),
                    onDelete: { removeMapping(for: button, id: mappings[index].id) }
                )
                .padding(.horizontal)
            }
        }
    }

    private func currentMappings(for button: SideButton) -> [ButtonMapping] {
        switch button {
        case .button4: return config.button4Mappings
        case .button5: return config.button5Mappings
        }
    }

    private func mappingBinding(for button: SideButton, index: Int) -> Binding<ButtonMapping> {
        Binding(
            get: {
                let list = currentMappings(for: button)
                guard index < list.count else { return ButtonMapping() }
                return list[index]
            },
            set: { newValue in
                switch button {
                case .button4:
                    guard index < config.button4Mappings.count else { return }
                    config.button4Mappings[index] = newValue
                case .button5:
                    guard index < config.button5Mappings.count else { return }
                    config.button5Mappings[index] = newValue
                }
            }
        )
    }

    private func appendMapping(for button: SideButton) {
        switch button {
        case .button4: config.button4Mappings.append(ButtonMapping())
        case .button5: config.button5Mappings.append(ButtonMapping())
        }
    }

    private func removeMapping(for button: SideButton, id: UUID) {
        switch button {
        case .button4: config.button4Mappings.removeAll { $0.id == id }
        case .button5: config.button5Mappings.removeAll { $0.id == id }
        }
    }
}

// MARK: - Mapping Row (aligned form grid)

private struct MappingRow: View {
    @Binding var mapping: ButtonMapping
    var onDelete: () -> Void

    private let labelWidth: CGFloat = 72

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 12) {
                Text("Trigger")
                    .foregroundStyle(.secondary)
                    .frame(width: labelWidth, alignment: .leading)

                Picker("", selection: $mapping.trigger) {
                    ForEach(ButtonTrigger.allCases) { t in
                        Text(t.rawValue).tag(t)
                    }
                }
                .labelsHidden()
                .frame(maxWidth: .infinity, alignment: .leading)

                Button(role: .destructive, action: onDelete) {
                    Image(systemName: "trash")
                }
                .buttonStyle(.borderless)
                .help("Remove mapping")
            }

            if mapping.trigger == .clickAndDrag {
                HStack(alignment: .center, spacing: 12) {
                    Text("Direction")
                        .foregroundStyle(.secondary)
                        .frame(width: labelWidth, alignment: .leading)

                    Picker("", selection: Binding(
                        get: { mapping.dragDirection ?? .up },
                        set: { mapping.dragDirection = $0 }
                    )) {
                        ForEach(DragDirection.allCases) { d in
                            Text(d.rawValue).tag(d)
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }

            HStack(alignment: .center, spacing: 12) {
                Text("Action")
                    .foregroundStyle(.secondary)
                    .frame(width: labelWidth, alignment: .leading)

                Picker("", selection: $mapping.action) {
                    ForEach(MappableAction.allCases) { action in
                        Text(action.rawValue).tag(action)
                    }
                }
                .labelsHidden()
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            if mapping.action == .customShortcut {
                HStack(alignment: .center, spacing: 12) {
                    Text("Shortcut")
                        .foregroundStyle(.secondary)
                        .frame(width: labelWidth, alignment: .leading)
                    ShortcutRecorder(shortcut: $mapping.customShortcut)
                }
            }
        }
        .padding(12)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}
