import SwiftUI

struct WatchResultsView: View {
    let viewModel: WatchDrillViewModel

    private let gold = Color(red: 0.96, green: 0.72, blue: 0.19)

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                Text("SESSION COMPLETE")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(gold)
                    .tracking(1)

                if let avg = viewModel.averageMs {
                    VStack(spacing: 2) {
                        Text(String(format: "%.0f", avg))
                            .font(.system(size: 36, weight: .black, design: .monospaced))
                            .foregroundStyle(gold)
                        Text("AVG MS")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.gray)
                    }
                }

                if let best = viewModel.bestMs {
                    HStack(spacing: 16) {
                        VStack(spacing: 2) {
                            Text(String(format: "%.0f", best))
                                .font(.system(size: 18, weight: .bold, design: .monospaced))
                                .foregroundStyle(.green)
                            Text("BEST")
                                .font(.system(size: 9))
                                .foregroundStyle(.gray)
                        }

                        let validCount = viewModel.sessionResults.filter(\.wasInStance).count
                        VStack(spacing: 2) {
                            Text("\(validCount)")
                                .font(.system(size: 18, weight: .bold, design: .monospaced))
                                .foregroundStyle(.white)
                            Text("REPS")
                                .font(.system(size: 9))
                                .foregroundStyle(.gray)
                        }
                    }
                }

                Divider().background(.gray.opacity(0.3))

                Text("Open iPhone for details")
                    .font(.system(size: 10))
                    .foregroundStyle(.gray)
            }
            .padding(.horizontal, 8)
        }
    }
}
