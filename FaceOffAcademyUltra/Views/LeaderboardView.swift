import SwiftUI

struct LeaderboardView: View {
    let supabaseService: SupabaseService
    @State private var selectedFilter: LeaderboardFilter = .reps
    @State private var stateFilter: String = ""

    var body: some View {
        NavigationStack {
            ZStack {
                FOATheme.background.ignoresSafeArea()

                if supabaseService.isLoading && supabaseService.leaderboard.isEmpty {
                    ProgressView()
                        .tint(FOATheme.gold)
                        .scaleEffect(1.2)
                } else if filteredEntries.isEmpty && !supabaseService.isLoading {
                    emptyState
                } else {
                    ScrollView {
                        VStack(spacing: 16) {
                            filterBar
                            podiumSection
                            rankingList
                        }
                        .padding()
                    }
                    .refreshable {
                        await supabaseService.fetchLeaderboard()
                    }
                }
            }
            .preferredColorScheme(.dark)
            .navigationTitle("Leaderboard")
            .navigationBarTitleDisplayMode(.inline)
            .task {
                await supabaseService.fetchLeaderboard()
            }
        }
    }

    private var filterBar: some View {
        VStack(spacing: 12) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(LeaderboardFilter.allCases, id: \.self) { filter in
                        Button {
                            withAnimation(.spring(duration: 0.3)) { selectedFilter = filter }
                        } label: {
                            Text(filter.title)
                                .font(.caption.bold())
                                .foregroundStyle(selectedFilter == filter ? .black : .white.opacity(0.7))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(selectedFilter == filter ? FOATheme.gold : FOATheme.cardBackground)
                                .clipShape(.capsule)
                        }
                        .sensoryFeedback(.selection, trigger: selectedFilter)
                    }
                }
            }
            .contentMargins(.horizontal, 0)

            if !availableStates.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        stateChip(label: "All", value: "")
                        ForEach(availableStates, id: \.self) { state in
                            stateChip(label: state, value: state)
                        }
                    }
                }
                .contentMargins(.horizontal, 0)
            }
        }
    }

    private func stateChip(label: String, value: String) -> some View {
        Button {
            withAnimation(.spring(duration: 0.3)) { stateFilter = value }
        } label: {
            Text(label)
                .font(.caption2.bold())
                .foregroundStyle(stateFilter == value ? .black : .secondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(stateFilter == value ? FOATheme.gold.opacity(0.8) : FOATheme.surfaceBackground)
                .clipShape(.capsule)
        }
    }

    private var podiumSection: some View {
        Group {
            if filteredEntries.count >= 3 {
                HStack(alignment: .bottom, spacing: 8) {
                    podiumCard(entry: filteredEntries[1], rank: 2, height: 100)
                    podiumCard(entry: filteredEntries[0], rank: 1, height: 130)
                    podiumCard(entry: filteredEntries[2], rank: 3, height: 80)
                }
                .padding(.top, 8)
            }
        }
    }

    private func podiumCard(entry: LeaderboardEntry, rank: Int, height: CGFloat) -> some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .fill(rank == 1 ? FOATheme.gold.opacity(0.25) : FOATheme.cardBackground)
                    .frame(width: 48, height: 48)

                Text(initials(for: entry.userName))
                    .font(.subheadline.bold())
                    .foregroundStyle(rank == 1 ? FOATheme.gold : .white)
            }

            Text(entry.userName.isEmpty ? "Player" : entry.userName)
                .font(.caption.bold())
                .foregroundStyle(.white)
                .lineLimit(1)

            Text(valueString(for: entry))
                .font(.caption2)
                .foregroundStyle(FOATheme.gold)

            RoundedRectangle(cornerRadius: 8)
                .fill(rank == 1 ? FOATheme.gold.opacity(0.3) : FOATheme.cardBackground)
                .frame(height: height)
                .overlay(alignment: .top) {
                    Text("#\(rank)")
                        .font(.title3.bold())
                        .foregroundStyle(rank == 1 ? FOATheme.gold : .white.opacity(0.5))
                        .padding(.top, 12)
                }
        }
        .frame(maxWidth: .infinity)
    }

    private var rankingList: some View {
        VStack(spacing: 6) {
            let startIndex = min(3, filteredEntries.count)
            ForEach(Array(filteredEntries.dropFirst(startIndex).enumerated()), id: \.element.id) { index, entry in
                rankRow(entry: entry, rank: startIndex + index + 1)
            }
        }
    }

    private func rankRow(entry: LeaderboardEntry, rank: Int) -> some View {
        HStack(spacing: 12) {
            Text("\(rank)")
                .font(.caption.bold())
                .foregroundStyle(.secondary)
                .frame(width: 28)

            Circle()
                .fill(FOATheme.gold.opacity(0.15))
                .frame(width: 40, height: 40)
                .overlay {
                    Text(initials(for: entry.userName))
                        .font(.caption.bold())
                        .foregroundStyle(FOATheme.gold)
                }

            VStack(alignment: .leading, spacing: 2) {
                Text(entry.userName.isEmpty ? "Player" : entry.userName)
                    .font(.subheadline.bold())
                    .foregroundStyle(.white)

                HStack(spacing: 8) {
                    if !entry.state.isEmpty {
                        Text(entry.state)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Text("\(entry.totalSessions) sessions")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            Text(valueString(for: entry))
                .font(.subheadline.bold())
                .foregroundStyle(FOATheme.gold)
        }
        .padding(12)
        .background(FOATheme.cardBackground)
        .clipShape(.rect(cornerRadius: 12))
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "trophy.fill")
                .font(.system(size: 56))
                .foregroundStyle(FOATheme.gold.opacity(0.5))
            Text("No Rankings Yet")
                .font(.title3.bold())
                .foregroundStyle(.white)
            Text("Complete drills to appear on the leaderboard")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button {
                Task { await supabaseService.fetchLeaderboard() }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.clockwise")
                    Text("Refresh")
                }
                .font(.subheadline.bold())
                .foregroundStyle(.black)
                .padding(.horizontal, 24)
                .padding(.vertical, 10)
                .background(FOATheme.gold)
                .clipShape(.capsule)
            }
        }
    }

    private var filteredEntries: [LeaderboardEntry] {
        var entries = supabaseService.leaderboard
        if !stateFilter.isEmpty {
            entries = entries.filter { $0.state == stateFilter }
        }
        switch selectedFilter {
        case .reps:
            entries.sort { $0.totalReps > $1.totalReps }
        case .minutes:
            entries.sort { $0.totalMinutes > $1.totalMinutes }
        case .sessions:
            entries.sort { $0.totalSessions > $1.totalSessions }
        case .foWins:
            entries.sort { $0.foWins > $1.foWins }
        case .foPercent:
            entries = entries.filter { $0.foAttempts > 0 }
            entries.sort { $0.foPercentage > $1.foPercentage }
        case .groundBalls:
            entries.sort { $0.groundBalls > $1.groundBalls }
        case .goals:
            entries.sort { $0.goals > $1.goals }
        case .assists:
            entries.sort { $0.assists > $1.assists }
        }
        return entries
    }

    private var availableStates: [String] {
        let states = Set(supabaseService.leaderboard.compactMap { $0.state.isEmpty ? nil : $0.state })
        return states.sorted()
    }

    private func valueString(for entry: LeaderboardEntry) -> String {
        switch selectedFilter {
        case .reps: return "\(entry.totalReps) reps"
        case .minutes: return String(format: "%.0fm", entry.totalMinutes)
        case .sessions: return "\(entry.totalSessions)"
        case .foWins: return "\(entry.foWins) W"
        case .foPercent: return String(format: "%.1f%%", entry.foPercentage)
        case .groundBalls: return "\(entry.groundBalls) GB"
        case .goals: return "\(entry.goals) G"
        case .assists: return "\(entry.assists) A"
        }
    }

    private func initials(for name: String) -> String {
        let parts = name.split(separator: " ")
        let first = parts.first?.prefix(1) ?? ""
        let last = parts.count > 1 ? parts.last?.prefix(1) ?? "" : ""
        let result = "\(first)\(last)".uppercased()
        return result.isEmpty ? "?" : result
    }
}

nonisolated enum LeaderboardFilter: CaseIterable, Sendable {
    case reps, minutes, sessions, foWins, foPercent, groundBalls, goals, assists

    var title: String {
        switch self {
        case .reps: return "Reps"
        case .minutes: return "Minutes"
        case .sessions: return "Sessions"
        case .foWins: return "FO Wins"
        case .foPercent: return "FO%"
        case .groundBalls: return "GB"
        case .goals: return "Goals"
        case .assists: return "Assists"
        }
    }
}
