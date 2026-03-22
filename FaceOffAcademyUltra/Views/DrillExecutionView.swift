import SwiftUI

struct DrillExecutionView: View {
    let viewModel: DrillViewModel
    let audioService: AudioService
    @Environment(\.dismiss) private var dismiss
    @State private var pulseAnimation = false

    var body: some View {
        ZStack {
            if viewModel.settings.swizzleMode {
                Color.black.ignoresSafeArea()
                Image("SwizzleBackground")
                    .resizable()
                    .scaledToFill()
                    .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
                    .clipped()
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                Color.black.opacity(0.25).ignoresSafeArea()
            } else {
                FOATheme.background.ignoresSafeArea()
            }

            VStack(spacing: 0) {
                topBar

                Spacer()

                phaseDisplay

                Spacer()

                repCounter

                progressBar

                controlBar
            }

            if audioService.audioPlaybackConfirmed {
                VStack {
                    HStack {
                        Spacer()
                        Text(audioService.lastPlayedSound)
                            .font(.caption.bold())
                            .foregroundStyle(.green)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(.green.opacity(0.15))
                            .clipShape(.capsule)
                            .padding(.trailing, 16)
                            .padding(.top, 60)
                    }
                    Spacer()
                }
                .allowsHitTesting(false)
                .transition(.opacity)
                .animation(.easeInOut(duration: 0.3), value: audioService.lastPlayedSound)
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            viewModel.startDrill()
        }
        .onChange(of: viewModel.phase) { _, newPhase in
            if case .sessionComplete = newPhase {
                Task {
                    try? await Task.sleep(for: .seconds(2))
                    dismiss()
                }
            }
        }
    }

    private var topBar: some View {
        HStack {
            Button {
                viewModel.stopDrill()
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.title3.bold())
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(.white.opacity(0.1))
                    .clipShape(Circle())
            }

            Spacer()

            Text(viewModel.formattedElapsedTime)
                .font(.system(.title3, design: .monospaced).bold())
                .foregroundStyle(FOATheme.gold)

            Spacer()

            Color.clear.frame(width: 44, height: 44)
        }
        .padding(.horizontal)
        .padding(.top, 8)
    }

    private var phaseDisplay: some View {
        VStack(spacing: 20) {
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [viewModel.phaseColor.opacity(0.4), viewModel.phaseColor.opacity(0.05), .clear],
                            center: .center,
                            startRadius: 20,
                            endRadius: pulseAnimation ? 160 : 120
                        )
                    )
                    .frame(width: 320, height: 320)
                    .animation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true), value: pulseAnimation)

                if viewModel.settings.swizzleMode {
                    Image("SwizzleBackground")
                        .resizable()
                        .scaledToFill()
                        .frame(width: 200, height: 200)
                        .clipShape(Circle())
                        .overlay(
                            Circle()
                                .stroke(viewModel.phaseColor.opacity(0.5), lineWidth: 3)
                        )
                        .allowsHitTesting(false)
                } else {
                    Circle()
                        .stroke(viewModel.phaseColor.opacity(0.3), lineWidth: 3)
                        .frame(width: 200, height: 200)

                    Circle()
                        .fill(viewModel.phaseColor.opacity(0.15))
                        .frame(width: 200, height: 200)
                }

                Text(viewModel.phaseDisplayText)
                    .font(.system(size: 56, weight: .black))
                    .foregroundStyle(viewModel.phaseColor)
                    .shadow(color: .black.opacity(viewModel.settings.swizzleMode ? 0.8 : 0), radius: 4, x: 0, y: 2)
                    .contentTransition(.numericText())
                    .animation(.spring(duration: 0.3), value: viewModel.phaseDisplayText)
            }
            .onAppear { pulseAnimation = true }

            phaseSubtitle
        }
    }

    private var phaseSubtitle: some View {
        Group {
            switch viewModel.phase {
            case .idle:
                Text("Get Ready")
            case .countdown:
                Text("Starting...")
            case .down:
                Text("Get into position")
            case .set:
                Text("Wait for the whistle...")
            case .whistle:
                Text("GO! GO! GO!")
            case .swizzle:
                Text("SWIZZLE!")
            case .playTime:
                Text("Play through")
            case .repComplete:
                Text("Rep complete")
            case .sessionComplete:
                Text("Great session!")
            }
        }
        .font(.title3)
        .foregroundStyle(.white.opacity(0.6))
    }

    private var repCounter: some View {
        HStack(spacing: 4) {
            Text("Rep")
                .foregroundStyle(.white.opacity(0.5))
            Text("\(viewModel.currentRep)")
                .foregroundStyle(FOATheme.gold)
                .fontWeight(.bold)
            Text("of")
                .foregroundStyle(.white.opacity(0.5))
            Text("\(viewModel.settings.numberOfReps)")
                .foregroundStyle(.white.opacity(0.7))
                .fontWeight(.semibold)
        }
        .font(.title3)
        .padding(.bottom, 16)
    }

    private var progressBar: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(.white.opacity(0.1))
                    .frame(height: 6)

                Capsule()
                    .fill(FOATheme.gold)
                    .frame(
                        width: viewModel.settings.numberOfReps > 0
                            ? geo.size.width * CGFloat(viewModel.currentRep) / CGFloat(viewModel.settings.numberOfReps)
                            : 0,
                        height: 6
                    )
                    .animation(.spring(duration: 0.4), value: viewModel.currentRep)
            }
        }
        .frame(height: 6)
        .padding(.horizontal, 32)
        .padding(.bottom, 24)
    }

    private var controlBar: some View {
        Button {
            viewModel.stopDrill()
            dismiss()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "stop.fill")
                Text("Stop Drill")
                    .fontWeight(.semibold)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(.red.opacity(0.8))
            .clipShape(.capsule)
        }
        .padding(.horizontal, 32)
        .padding(.bottom, 16)
    }
}
