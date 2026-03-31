import SwiftUI

struct HandSpeedResultsView: View {
    let session: HandSpeedSession
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                FOATheme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 20) {
                        summaryCard
                        resultsListSection
                    }
                    .padding()
                }
            }
            .preferredColorScheme(.dark)
            .navigationTitle("Hand Speed")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(FOATheme.gold)
                }
            }
        }
    }

    private var summaryCard: some View {
        VStack(spacing: 16) {
            // Average reaction time (big number)
            if let avg = session.averageMs {
                VStack(spacing: 4) {
                    Text(String(format: "%.0f", avg))
                        .font(.system(size: 56, weight: .black, design: .monospaced))
                        .foregroundStyle(FOATheme.gold)
                    Text("AVG REACTION TIME (MS)")
                        .font(.caption2.bold())
                        .foregroundStyle(.white.opacity(0.5))
                        .tracking(1)
                }
            }

            HStack(spacing: 0) {
                if let best = session.bestMs {
                    statBox(value: String(format: "%.0f", best), label: "BEST", color: .green)
                }

                Divider()
                    .frame(height: 30)
                    .background(.white.opacity(0.1))

                if let worst = session.worstMs {
                    statBox(value: String(format: "%.0f", worst), label: "WORST", color: .red)
                }

                Divider()
                    .frame(height: 30)
                    .background(.white.opacity(0.1))

                statBox(
                    value: "\(session.validResults.count)/\(session.results.count)",
                    label: "VALID REPS",
                    color: .white
                )
            }
        }
        .padding(20)
        .background(FOATheme.cardBackground)
        .clipShape(.rect(cornerRadius: 16))
    }

    private var resultsListSection: some View {
        VStack(spacing: 4) {
            HStack {
                Text("Per-Rep Breakdown")
                    .font(.headline)
                    .foregroundStyle(.white)
                Spacer()
            }
            .padding(.bottom, 8)

            ForEach(session.results) { result in
                resultRow(result)
            }
        }
    }

    private func resultRow(_ result: ReactionTimeResult) -> some View {
        HStack(spacing: 12) {
            // Rep number
            Text("#\(result.repNumber)")
                .font(.subheadline.bold())
                .foregroundStyle(.white.opacity(0.6))
                .frame(width: 32, alignment: .leading)

            // Stance indicator
            Circle()
                .fill(result.wasInStance ? .green : .gray.opacity(0.4))
                .frame(width: 8, height: 8)

            if result.wasInStance {
                // Reaction time bar
                GeometryReader { geo in
                    let maxBarWidth = geo.size.width * 0.7
                    let normalized = min(result.reactionTimeMs / 500.0, 1.0)
                    let barWidth = max(normalized * maxBarWidth, 4)

                    HStack(spacing: 8) {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(reactionColor(ms: result.reactionTimeMs))
                            .frame(width: barWidth, height: 20)

                        Text(String(format: "%.0fms", result.reactionTimeMs))
                            .font(.system(.subheadline, design: .monospaced).bold())
                            .foregroundStyle(reactionColor(ms: result.reactionTimeMs))
                    }
                }
                .frame(height: 20)
            } else {
                Text("Not in stance")
                    .font(.subheadline)
                    .foregroundStyle(.gray)
                Spacer()
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(FOATheme.cardBackground)
        .clipShape(.rect(cornerRadius: 10))
    }

    private func statBox(value: String, label: String, color: Color) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.title3.bold())
                .foregroundStyle(color)
            Text(label)
                .font(.caption2)
                .fontWeight(.medium)
                .foregroundStyle(.white.opacity(0.5))
        }
        .frame(maxWidth: .infinity)
    }

    private func reactionColor(ms: Double) -> Color {
        if ms < 150 { return .green }
        if ms < 250 { return FOATheme.gold }
        return .red
    }
}
