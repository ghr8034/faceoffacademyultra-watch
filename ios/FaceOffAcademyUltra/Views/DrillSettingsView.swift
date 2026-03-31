import SwiftUI

struct DrillSettingsView: View {
    let storageService: StorageService
    var watchService: WatchConnectivityService? = nil
    @State private var settings: DrillSettings = DrillSettings()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                FOATheme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 24) {
                        repsSection
                        timingSection
                        whistleSection
                        playTimeSection
                        watchSection
                    }
                    .padding()
                }
            }
            .preferredColorScheme(.dark)
            .navigationTitle("Drill Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(FOATheme.gold)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        storageService.saveSettings(settings)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(FOATheme.gold)
                }
            }
            .onAppear {
                settings = storageService.savedSettings
            }
        }
    }

    @State private var repsText: String = ""
    @FocusState private var repsFieldFocused: Bool

    private var repsSection: some View {
        settingsCard {
            VStack(spacing: 12) {
                HStack {
                    Label("Repetitions", systemImage: "repeat")
                        .foregroundStyle(.white)
                    Spacer()
                    HStack(spacing: 8) {
                        Button {
                            if settings.numberOfReps > 1 {
                                settings.numberOfReps -= 1
                                repsText = "\(settings.numberOfReps)"
                            }
                        } label: {
                            Image(systemName: "minus.circle.fill")
                                .font(.title2)
                                .foregroundStyle(settings.numberOfReps > 1 ? FOATheme.gold : .gray)
                        }
                        .disabled(settings.numberOfReps <= 1)

                        TextField("", text: $repsText)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.center)
                            .font(.title2.bold())
                            .foregroundStyle(FOATheme.gold)
                            .monospacedDigit()
                            .frame(width: 60)
                            .padding(.vertical, 6)
                            .background(Color.white.opacity(0.08))
                            .clipShape(.rect(cornerRadius: 8))
                            .focused($repsFieldFocused)
                            .onChange(of: repsText) { _, newValue in
                                let filtered = newValue.filter { $0.isNumber }
                                if filtered != newValue {
                                    repsText = filtered
                                }
                                if let val = Int(filtered) {
                                    settings.numberOfReps = min(max(val, 1), 1000)
                                }
                            }
                            .onChange(of: repsFieldFocused) { _, focused in
                                if !focused {
                                    if let val = Int(repsText), val >= 1 {
                                        settings.numberOfReps = min(val, 1000)
                                    } else {
                                        settings.numberOfReps = 1
                                    }
                                    repsText = "\(settings.numberOfReps)"
                                }
                            }

                        Button {
                            if settings.numberOfReps < 1000 {
                                settings.numberOfReps += 1
                                repsText = "\(settings.numberOfReps)"
                            }
                        } label: {
                            Image(systemName: "plus.circle.fill")
                                .font(.title2)
                                .foregroundStyle(settings.numberOfReps < 1000 ? FOATheme.gold : .gray)
                        }
                        .disabled(settings.numberOfReps >= 1000)
                    }
                }

                HStack {
                    Text("1 – 1,000")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                }
            }
        }
        .onAppear {
            repsText = "\(settings.numberOfReps)"
        }
    }

    private var timingSection: some View {
        settingsCard {
            VStack(spacing: 16) {
                HStack {
                    Label("Down to Set", systemImage: "timer")
                        .foregroundStyle(.white)
                    Spacer()
                }

                VStack(spacing: 8) {
                    HStack {
                        Text("Min")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(String(format: "%.1fs", settings.minDownToSetTime))
                            .font(.subheadline.bold())
                            .foregroundStyle(FOATheme.gold)
                            .monospacedDigit()
                    }
                    Slider(value: $settings.minDownToSetTime, in: 0.5...10, step: 0.5)
                        .tint(FOATheme.gold)
                        .onChange(of: settings.minDownToSetTime) { _, newVal in
                            if newVal > settings.maxDownToSetTime {
                                settings.maxDownToSetTime = newVal
                            }
                        }
                }

                VStack(spacing: 8) {
                    HStack {
                        Text("Max")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(String(format: "%.1fs", settings.maxDownToSetTime))
                            .font(.subheadline.bold())
                            .foregroundStyle(FOATheme.gold)
                            .monospacedDigit()
                    }
                    Slider(value: $settings.maxDownToSetTime, in: 0.5...10, step: 0.5)
                        .tint(FOATheme.gold)
                        .onChange(of: settings.maxDownToSetTime) { _, newVal in
                            if newVal < settings.minDownToSetTime {
                                settings.minDownToSetTime = newVal
                            }
                        }
                }
            }
        }
    }

    private var whistleSection: some View {
        settingsCard {
            VStack(spacing: 16) {
                HStack {
                    Label("Set to Whistle", systemImage: "speaker.wave.3.fill")
                        .foregroundStyle(.white)
                    Spacer()
                }

                Toggle(isOn: $settings.swizzleMode) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Swizzle Mode")
                            .foregroundStyle(.white)
                        Text("Whistle immediately after Set")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .tint(FOATheme.gold)

                if !settings.swizzleMode {
                    VStack(spacing: 8) {
                        HStack {
                            Text("Min")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(String(format: "%.1fs", settings.minSetToWhistleTime))
                                .font(.subheadline.bold())
                                .foregroundStyle(FOATheme.gold)
                                .monospacedDigit()
                        }
                        Slider(value: $settings.minSetToWhistleTime, in: 0.5...7, step: 0.5)
                            .tint(FOATheme.gold)
                            .onChange(of: settings.minSetToWhistleTime) { _, newVal in
                                if newVal > settings.maxSetToWhistleTime {
                                    settings.maxSetToWhistleTime = newVal
                                }
                            }
                    }

                    VStack(spacing: 8) {
                        HStack {
                            Text("Max")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(String(format: "%.1fs", settings.maxSetToWhistleTime))
                                .font(.subheadline.bold())
                                .foregroundStyle(FOATheme.gold)
                                .monospacedDigit()
                        }
                        Slider(value: $settings.maxSetToWhistleTime, in: 0.5...7, step: 0.5)
                            .tint(FOATheme.gold)
                            .onChange(of: settings.maxSetToWhistleTime) { _, newVal in
                                if newVal < settings.minSetToWhistleTime {
                                    settings.minSetToWhistleTime = newVal
                                }
                            }
                    }
                }
            }
        }
    }

    private var playTimeSection: some View {
        settingsCard {
            VStack(spacing: 12) {
                HStack {
                    Label("Wait Time Between Reps", systemImage: "clock.arrow.circlepath")
                        .foregroundStyle(.white)
                    Spacer()
                    Text(String(format: "%.1fs", settings.playTimeAfterWhistle))
                        .font(.subheadline.bold())
                        .foregroundStyle(FOATheme.gold)
                        .monospacedDigit()
                }

                Slider(value: $settings.playTimeAfterWhistle, in: 0.5...5, step: 0.5)
                    .tint(FOATheme.gold)
            }
        }
    }

    private var watchSection: some View {
        settingsCard {
            VStack(spacing: 12) {
                HStack {
                    Label("Apple Watch", systemImage: "applewatch")
                        .foregroundStyle(.white)
                    Spacer()
                }

                if let watchService {
                    WatchConnectionStatusView(watchService: watchService)
                }

                Toggle(isOn: $settings.handSpeedTrackingEnabled) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Hand Speed Tracking")
                            .foregroundStyle(.white)
                        Text("Measure reaction time with Watch accelerometer")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .tint(FOATheme.gold)
            }
        }
    }

    private func settingsCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(16)
            .background(FOATheme.cardBackground)
            .clipShape(.rect(cornerRadius: 12))
    }
}
