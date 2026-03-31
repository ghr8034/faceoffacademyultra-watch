import SwiftUI

struct WatchDrillView: View {
    let viewModel: WatchDrillViewModel
    @State private var showResults: Bool = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if !viewModel.isDrillActive && viewModel.sessionResults.isEmpty {
                idleView
            } else if !viewModel.isDrillActive && !viewModel.sessionResults.isEmpty {
                WatchResultsView(viewModel: viewModel)
            } else {
                drillActiveView
            }
        }
    }

    private var idleView: some View {
        VStack(spacing: 12) {
            Image(systemName: "figure.lacrosse")
                .font(.system(size: 36))
                .foregroundStyle(Color(red: 0.96, green: 0.72, blue: 0.19))

            Text("FOA")
                .font(.title3.bold())
                .foregroundStyle(.white)

            Text("Waiting for drill...")
                .font(.caption)
                .foregroundStyle(.gray)
        }
    }

    private var drillActiveView: some View {
        VStack(spacing: 8) {
            // Stance indicator
            HStack(spacing: 4) {
                Circle()
                    .fill(viewModel.isInStance ? .green : .red.opacity(0.5))
                    .frame(width: 8, height: 8)
                Text(viewModel.isInStance ? "In Stance" : "Stand Up")
                    .font(.system(size: 10))
                    .foregroundStyle(viewModel.isInStance ? .green : .red.opacity(0.7))
            }

            Spacer()

            // Phase display
            Text(viewModel.phaseDisplayText)
                .font(.system(size: 40, weight: .black))
                .foregroundStyle(viewModel.phaseColor)
                .contentTransition(.numericText())
                .animation(.spring(duration: 0.3), value: viewModel.phaseDisplayText)

            // Reaction time (shown after movement detected)
            if let ms = viewModel.reactionTimeMs {
                Text(String(format: "%.0fms", ms))
                    .font(.system(size: 28, weight: .bold, design: .monospaced))
                    .foregroundStyle(reactionColor(ms: ms))
                    .transition(.scale.combined(with: .opacity))
            } else if viewModel.currentPhase == "set" {
                // Stillness indicator during Set
                HStack(spacing: 4) {
                    Circle()
                        .fill(viewModel.isStill ? .green : .orange)
                        .frame(width: 6, height: 6)
                    Text(viewModel.isStill ? "Steady" : "Hold still")
                        .font(.caption2)
                        .foregroundStyle(viewModel.isStill ? .green : .orange)
                }
            }

            Spacer()

            // Rep counter
            if viewModel.totalReps > 0 {
                Text("\(viewModel.repNumber) / \(viewModel.totalReps)")
                    .font(.caption.bold())
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
        .padding(.vertical, 8)
    }

    private func reactionColor(ms: Double) -> Color {
        if ms < 150 { return .green }
        if ms < 250 { return Color(red: 0.96, green: 0.72, blue: 0.19) }
        return .red
    }
}
