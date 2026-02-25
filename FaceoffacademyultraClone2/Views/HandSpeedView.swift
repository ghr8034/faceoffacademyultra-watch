import SwiftUI
import ARKit
import RealityKit

struct HandSpeedView: View {
    @State private var trackingService = HandSpeedTrackingService()
    @State private var showResults: Bool = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                FOATheme.background.ignoresSafeArea()

                #if targetEnvironment(simulator)
                arUnavailablePlaceholder
                #else
                if ARWorldTrackingConfiguration.isSupported {
                    arTrackingView
                } else {
                    arUnavailablePlaceholder
                }
                #endif
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        trackingService.stopTracking()
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title2)
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(.white)
                    }
                }
                ToolbarItem(placement: .principal) {
                    HStack(spacing: 6) {
                        Image(systemName: "hand.raised.fingers.spread.fill")
                            .foregroundStyle(FOATheme.gold)
                        Text("Hand Speed")
                            .fontWeight(.bold)
                            .foregroundStyle(.white)
                    }
                }
            }
            .sheet(isPresented: $showResults) {
                HandSpeedResultsSheet(
                    peakSpeed: trackingService.peakSpeed,
                    readings: trackingService.readings,
                    hasLiDAR: trackingService.hasLiDAR
                )
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
        }
        .preferredColorScheme(.dark)
    }

    @State private var showGuide: Bool = true

    private var arTrackingView: some View {
        ZStack {
            ARViewContainer(trackingService: trackingService)
                .ignoresSafeArea()

            if showGuide && !trackingService.isTracking {
                stickBallGuide
                    .allowsHitTesting(false)
            }

            VStack {
                HStack {
                    if !trackingService.hasLiDAR {
                        estimatedBadge
                    }
                    Spacer()
                    Button {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            showGuide.toggle()
                        }
                    } label: {
                        Image(systemName: showGuide ? "eye.slash.fill" : "eye.fill")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.8))
                            .frame(width: 40, height: 40)
                            .background(.ultraThinMaterial)
                            .clipShape(Circle())
                    }
                }

                Spacer()

                speedGauge

                Spacer()

                controlBar
            }
            .padding()
        }
    }

    private var stickBallGuide: some View {
        VStack(spacing: 0) {
            Spacer()
                .frame(height: 120)

            ZStack {
                VStack(spacing: 0) {
                    Circle()
                        .stroke(FOATheme.gold.opacity(0.4), style: StrokeStyle(lineWidth: 2, dash: [8, 6]))
                        .frame(width: 90, height: 90)
                        .overlay {
                            Image(systemName: "circle.fill")
                                .font(.system(size: 16))
                                .foregroundStyle(FOATheme.gold.opacity(0.2))
                        }

                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [FOATheme.gold.opacity(0.35), FOATheme.gold.opacity(0.15)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 4, height: 180)

                    RoundedRectangle(cornerRadius: 6)
                        .stroke(FOATheme.gold.opacity(0.3), style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                        .frame(width: 28, height: 50)
                }

                VStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(FOATheme.gold.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [10, 6]))
                        .frame(width: 120, height: 140)
                        .overlay(alignment: .top) {
                            Text("STICK HEAD")
                                .font(.system(size: 9, weight: .bold, design: .rounded))
                                .foregroundStyle(FOATheme.gold.opacity(0.5))
                                .tracking(1.5)
                                .padding(.top, 8)
                        }
                }
                .offset(y: -90)
            }

            Text("Position stick & ball here")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.5))
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(Color.black.opacity(0.4))
                .clipShape(.capsule)
                .padding(.top, 16)

            Spacer()
        }
        .transition(.opacity)
    }

    private var estimatedBadge: some View {
        HStack(spacing: 6) {
            Image(systemName: "info.circle.fill")
                .font(.caption)
            Text("No LiDAR — speed is estimated")
                .font(.caption)
                .fontWeight(.medium)
        }
        .foregroundStyle(.white.opacity(0.8))
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(.ultraThinMaterial)
        .clipShape(.capsule)
    }

    private var speedGauge: some View {
        VStack(spacing: 8) {
            Text(String(format: "%.1f", trackingService.currentSpeed))
                .font(.system(size: 96, weight: .bold, design: .rounded))
                .foregroundStyle(speedColor(for: trackingService.currentSpeed))
                .contentTransition(.numericText(value: trackingService.currentSpeed))
                .animation(.snappy(duration: 0.15), value: trackingService.currentSpeed)

            Text("MPH")
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white.opacity(0.6))
                .tracking(4)

            HStack(spacing: 24) {
                VStack(spacing: 2) {
                    Text("PEAK")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white.opacity(0.4))
                    Text(String(format: "%.1f", trackingService.peakSpeed))
                        .font(.title2.weight(.bold).monospacedDigit())
                        .foregroundStyle(FOATheme.gold)
                }

                Rectangle()
                    .fill(.white.opacity(0.15))
                    .frame(width: 1, height: 30)

                VStack(spacing: 2) {
                    Text("REPS")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white.opacity(0.4))
                    Text("\(trackingService.readings.count)")
                        .font(.title2.weight(.bold).monospacedDigit())
                        .foregroundStyle(.white)
                }
            }
            .padding(.top, 8)
        }
        .padding(.vertical, 32)
        .padding(.horizontal, 40)
        .background {
            RoundedRectangle(cornerRadius: 24)
                .fill(.black.opacity(0.5))
                .background(.ultraThinMaterial.opacity(0.3))
                .clipShape(.rect(cornerRadius: 24))
        }
    }

    private var controlBar: some View {
        VStack(spacing: 12) {
            if trackingService.isTracking {
                HStack(spacing: 16) {
                    Button {
                        trackingService.stopTracking()
                        if !trackingService.readings.isEmpty {
                            showResults = true
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "stop.fill")
                                .font(.body)
                            Text("Stop")
                                .font(.headline)
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(.red.opacity(0.8))
                        .clipShape(.capsule)
                    }
                    .sensoryFeedback(.impact(weight: .heavy), trigger: trackingService.isTracking)

                    Button {
                        trackingService.resetSession()
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(.white)
                            .frame(width: 52, height: 52)
                            .background(FOATheme.cardBackground)
                            .clipShape(Circle())
                    }
                }
            } else {
                Button {
                    trackingService.startTracking()
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "play.fill")
                            .font(.title3)
                        Text("Start Tracking")
                            .font(.headline)
                    }
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(FOATheme.gold)
                    .clipShape(.capsule)
                }
                .sensoryFeedback(.impact(weight: .medium), trigger: trackingService.isTracking)
            }

            if !trackingService.isTracking && !trackingService.readings.isEmpty {
                Button {
                    showResults = true
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "chart.bar.fill")
                        Text("View Results")
                            .font(.subheadline.weight(.semibold))
                    }
                    .foregroundStyle(FOATheme.gold)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(FOATheme.cardBackground)
                    .clipShape(.capsule)
                }
            }
        }
    }

    private var arUnavailablePlaceholder: some View {
        VStack(spacing: 24) {
            Image(systemName: "hand.raised.fingers.spread.fill")
                .font(.system(size: 56))
                .foregroundStyle(FOATheme.gold.opacity(0.6))

            VStack(spacing: 8) {
                Text("Hand Speed Tracker")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.white)

                Text("Uses AR + LiDAR to measure your\nclamp speed over the ball in MPH.")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.6))
                    .multilineTextAlignment(.center)
            }

            VStack(spacing: 4) {
                Image(systemName: "iphone.gen3")
                    .font(.title3)
                    .foregroundStyle(.white.opacity(0.4))
                Text("Install this app on your device\nvia the Rork App for hand speed tracking.")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.4))
                    .multilineTextAlignment(.center)
            }
            .padding(.top, 12)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func speedColor(for speed: Double) -> Color {
        if speed < 5 { return .white }
        if speed < 15 { return .green }
        if speed < 25 { return FOATheme.gold }
        return .red
    }
}

struct ARViewContainer: UIViewRepresentable {
    let trackingService: HandSpeedTrackingService

    func makeUIView(context: Context) -> ARView {
        let arView = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)
        return arView
    }

    func updateUIView(_ uiView: ARView, context: Context) {
        if let session = trackingService.activeSession, uiView.session !== session {
            uiView.session = session
        }
    }
}

struct HandSpeedResultsSheet: View {
    let peakSpeed: Double
    let readings: [HandSpeedReading]
    let hasLiDAR: Bool

    private var averageSpeed: Double {
        guard !readings.isEmpty else { return 0 }
        return readings.map(\.speed).reduce(0, +) / Double(readings.count)
    }

    private var topSpeeds: [HandSpeedReading] {
        Array(readings.sorted { $0.speed > $1.speed }.prefix(10))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    peakCard

                    statsGrid

                    if !topSpeeds.isEmpty {
                        topSpeedsSection
                    }

                    if !hasLiDAR {
                        HStack(spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                            Text("Speeds are estimated without LiDAR. For accurate readings, use iPhone 12 Pro or newer.")
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.5))
                        }
                        .padding()
                        .background(FOATheme.cardBackground)
                        .clipShape(.rect(cornerRadius: 12))
                    }
                }
                .padding()
            }
            .background(FOATheme.background)
            .navigationTitle("Results")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var peakCard: some View {
        VStack(spacing: 8) {
            Text("PEAK SPEED")
                .font(.caption.weight(.bold))
                .foregroundStyle(FOATheme.gold.opacity(0.8))
                .tracking(2)

            Text(String(format: "%.1f", peakSpeed))
                .font(.system(size: 72, weight: .bold, design: .rounded))
                .foregroundStyle(FOATheme.gold)

            Text("MPH")
                .font(.headline)
                .foregroundStyle(.white.opacity(0.5))
                .tracking(3)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .background {
            RoundedRectangle(cornerRadius: 20)
                .fill(
                    LinearGradient(
                        colors: [FOATheme.gold.opacity(0.15), FOATheme.cardBackground],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 20)
                        .strokeBorder(FOATheme.gold.opacity(0.3), lineWidth: 1)
                }
        }
    }

    private var statsGrid: some View {
        HStack(spacing: 12) {
            statCard(title: "AVG SPEED", value: String(format: "%.1f", averageSpeed), unit: "MPH", icon: "gauge.with.needle.fill")
            statCard(title: "TOTAL REPS", value: "\(readings.count)", unit: "clamps", icon: "hand.raised.fill")
        }
    }

    private func statCard(title: String, value: String, unit: String, icon: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(FOATheme.gold)

            Text(value)
                .font(.title.weight(.bold).monospacedDigit())
                .foregroundStyle(.white)

            VStack(spacing: 2) {
                Text(title)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.white.opacity(0.4))
                Text(unit)
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.3))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(FOATheme.cardBackground)
        .clipShape(.rect(cornerRadius: 16))
    }

    private var topSpeedsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("TOP CLAMPS")
                .font(.caption.weight(.bold))
                .foregroundStyle(.white.opacity(0.5))
                .tracking(1.5)

            ForEach(Array(topSpeeds.enumerated()), id: \.element.id) { index, reading in
                HStack {
                    Text("#\(index + 1)")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(index < 3 ? FOATheme.gold : .white.opacity(0.4))
                        .frame(width: 30)

                    RoundedRectangle(cornerRadius: 4)
                        .fill(barColor(for: index))
                        .frame(width: barWidth(for: reading.speed), height: 24)

                    Spacer()

                    Text(String(format: "%.1f mph", reading.speed))
                        .font(.subheadline.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.white)
                }
            }
        }
        .padding()
        .background(FOATheme.cardBackground)
        .clipShape(.rect(cornerRadius: 16))
    }

    private func barWidth(for speed: Double) -> CGFloat {
        guard peakSpeed > 0 else { return 20 }
        return max(20, CGFloat(speed / peakSpeed) * 160)
    }

    private func barColor(for index: Int) -> Color {
        switch index {
        case 0: return FOATheme.gold
        case 1: return FOATheme.gold.opacity(0.7)
        case 2: return FOATheme.gold.opacity(0.5)
        default: return FOATheme.gold.opacity(0.25)
        }
    }
}
