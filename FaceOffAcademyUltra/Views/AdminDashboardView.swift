import SwiftUI

struct AdminDashboardView: View {
    let supabaseService: SupabaseService
    let pushService: PushNotificationService
    let inAppMessageService: InAppMessageService
    @State private var selectedTab: AdminTab = .leaderboard
    @State private var filterLevel: String = "All"
    @Environment(\.dismiss) private var dismiss

    private let levelFilters = ["All", "Youth", "High School", "College"]

    private var filteredLeaderboard: [LeaderboardEntry] {
        if filterLevel == "All" {
            return supabaseService.leaderboard
        }
        return supabaseService.leaderboard.filter { $0.playerLevel == filterLevel }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                FOATheme.background.ignoresSafeArea()

                VStack(spacing: 0) {
                    tabBar

                    switch selectedTab {
                    case .leaderboard:
                        adminLeaderboardSection
                    case .gameStats:
                        gameStatsSection
                    case .bonusCodes:
                        bonusCodesSection
                    case .notifications:
                        NotificationAdminView(pushService: pushService)
                    case .inAppMessages:
                        InAppMessageAdminView(messageService: inAppMessageService)
                    case .recruiting:
                        RecruitingAdminView(supabaseService: supabaseService)
                    case .webPortal:
                        AdminWebPortalView()
                    }
                }
            }
            .preferredColorScheme(.dark)
            .navigationTitle("Admin Dashboard")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(FOATheme.gold)
                }
            }
            .task {
                await supabaseService.fetchLeaderboard()
                await supabaseService.fetchBonusCodes()
            }
        }
    }

    private var tabBar: some View {
        HStack(spacing: 4) {
            ForEach(AdminTab.allCases, id: \.self) { tab in
                Button {
                    withAnimation(.spring(duration: 0.3)) { selectedTab = tab }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: tab.icon)
                            .font(.subheadline)
                        Text(tab.title)
                            .font(.caption2.bold())
                    }
                    .foregroundStyle(selectedTab == tab ? FOATheme.gold : .secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(selectedTab == tab ? FOATheme.gold.opacity(0.12) : .clear)
                    .clipShape(.rect(cornerRadius: 10))
                }
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
    }

    private var adminLeaderboardSection: some View {
        ScrollView {
            VStack(spacing: 16) {
                levelFilterBar
                statsOverview

                if supabaseService.isLoading {
                    ProgressView().tint(FOATheme.gold).padding(.top, 40)
                } else {
                    let entries = filteredLeaderboard
                    VStack(spacing: 4) {
                        HStack {
                            Text("Top Players")
                                .font(.headline)
                                .foregroundStyle(.white)
                            Spacer()
                            Text("\(entries.count) players")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        ForEach(Array(entries.prefix(20).enumerated()), id: \.element.id) { index, entry in
                            adminPlayerRow(entry: entry, rank: index + 1)
                        }
                    }
                }
            }
            .padding()
        }
    }

    private var levelFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(levelFilters, id: \.self) { level in
                    Button {
                        withAnimation(.spring(duration: 0.3)) { filterLevel = level }
                    } label: {
                        Text(level)
                            .font(.caption.bold())
                            .foregroundStyle(filterLevel == level ? .black : .white.opacity(0.7))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(filterLevel == level ? FOATheme.gold : FOATheme.cardBackground)
                            .clipShape(.capsule)
                    }
                }
            }
        }
        .contentMargins(.horizontal, 0)
    }

    private var statsOverview: some View {
        let entries = filteredLeaderboard
        let totalPlayers = entries.count
        let totalReps = entries.reduce(0) { $0 + $1.totalReps }
        let totalSessions = entries.reduce(0) { $0 + $1.totalSessions }
        let youthCount = supabaseService.leaderboard.filter { $0.playerLevel == "Youth" }.count
        let hsCount = supabaseService.leaderboard.filter { $0.playerLevel == "High School" }.count
        let collegeCount = supabaseService.leaderboard.filter { $0.playerLevel == "College" }.count

        return VStack(spacing: 10) {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                adminStatCard(value: "\(totalPlayers)", label: "Players", icon: "person.2.fill", color: .blue)
                adminStatCard(value: "\(totalReps)", label: "Total Reps", icon: "repeat", color: FOATheme.gold)
                adminStatCard(value: "\(totalSessions)", label: "Sessions", icon: "calendar", color: .green)
                adminStatCard(value: "\(youthCount)/\(hsCount)/\(collegeCount)", label: "Youth/HS/College", icon: "person.3.fill", color: .purple)
            }
        }
    }

    private func adminStatCard(value: String, label: String, icon: String, color: Color) -> some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(color)
            Text(value)
                .font(.title2.bold())
                .foregroundStyle(.white)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(FOATheme.cardBackground)
        .clipShape(.rect(cornerRadius: 12))
    }

    private func adminPlayerRow(entry: LeaderboardEntry, rank: Int) -> some View {
        HStack(spacing: 12) {
            Text("\(rank)")
                .font(.caption.bold())
                .foregroundStyle(rank <= 3 ? FOATheme.gold : .secondary)
                .frame(width: 24)

            VStack(alignment: .leading, spacing: 2) {
                Text(entry.userName.isEmpty ? entry.userEmail : entry.userName)
                    .font(.subheadline.bold())
                    .foregroundStyle(.white)
                    .lineLimit(1)

                HStack(spacing: 6) {
                    if !entry.playerLevel.isEmpty {
                        Text(entry.playerLevel)
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(adminLevelColor(entry.playerLevel))
                            .clipShape(.rect(cornerRadius: 4))
                    }
                    if !entry.state.isEmpty {
                        Label(entry.state, systemImage: "mappin")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Label(entry.userEmail, systemImage: "envelope")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text("\(entry.totalReps)")
                    .font(.subheadline.bold())
                    .foregroundStyle(FOATheme.gold)
                Text("reps")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .background(FOATheme.cardBackground)
        .clipShape(.rect(cornerRadius: 10))
    }

    @State private var selectedStatCategory: StatCategory = .foWins

    private var gameStatsSection: some View {
        ScrollView {
            VStack(spacing: 16) {
                gameStatsOverview

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(StatCategory.allCases, id: \.self) { cat in
                            Button {
                                withAnimation(.spring(duration: 0.3)) { selectedStatCategory = cat }
                            } label: {
                                Text(cat.title)
                                    .font(.caption.bold())
                                    .foregroundStyle(selectedStatCategory == cat ? .black : .white.opacity(0.7))
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .background(selectedStatCategory == cat ? FOATheme.gold : FOATheme.cardBackground)
                                    .clipShape(.capsule)
                            }
                        }
                    }
                }
                .contentMargins(.horizontal, 0)

                let sorted = sortedByCategory(selectedStatCategory)
                if sorted.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "chart.bar.xaxis")
                            .font(.system(size: 40))
                            .foregroundStyle(FOATheme.gold.opacity(0.4))
                        Text("No game stats yet")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 40)
                } else {
                    VStack(spacing: 4) {
                        HStack {
                            Text("\(selectedStatCategory.title) Leaders")
                                .font(.headline)
                                .foregroundStyle(.white)
                            Spacer()
                            Text("\(sorted.count) players")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        ForEach(Array(sorted.prefix(30).enumerated()), id: \.element.id) { index, entry in
                            gameStatPlayerRow(entry: entry, rank: index + 1, category: selectedStatCategory)
                        }
                    }
                }
            }
            .padding()
        }
    }

    private var gameStatsOverview: some View {
        let entries = supabaseService.leaderboard
        let totalFOWins = entries.reduce(0) { $0 + $1.foWins }
        let totalFOAttempts = entries.reduce(0) { $0 + $1.foAttempts }
        let totalGoals = entries.reduce(0) { $0 + $1.goals }
        let totalAssists = entries.reduce(0) { $0 + $1.assists }
        let totalGB = entries.reduce(0) { $0 + $1.groundBalls }
        let avgFO = totalFOAttempts > 0 ? (Double(totalFOWins) / Double(totalFOAttempts)) * 100 : 0

        return VStack(spacing: 10) {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                adminStatCard(value: "\(totalFOWins)", label: "FO Wins", icon: "checkmark.circle.fill", color: .green)
                adminStatCard(value: String(format: "%.1f%%", avgFO), label: "Avg FO%", icon: "percent", color: FOATheme.gold)
                adminStatCard(value: "\(totalGB)", label: "Ground Balls", icon: "hand.point.down.fill", color: .orange)
            }
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                adminStatCard(value: "\(totalGoals)", label: "Goals", icon: "scope", color: .red)
                adminStatCard(value: "\(totalAssists)", label: "Assists", icon: "arrow.turn.up.right", color: .cyan)
                adminStatCard(value: "\(totalGoals + totalAssists)", label: "Points", icon: "star.fill", color: .purple)
            }
        }
    }

    private func sortedByCategory(_ category: StatCategory) -> [LeaderboardEntry] {
        var entries = supabaseService.leaderboard
        switch category {
        case .foWins:
            entries = entries.filter { $0.foWins > 0 }
            entries.sort { $0.foWins > $1.foWins }
        case .foPercent:
            entries = entries.filter { $0.foAttempts >= 5 }
            entries.sort { $0.foPercentage > $1.foPercentage }
        case .groundBalls:
            entries = entries.filter { $0.groundBalls > 0 }
            entries.sort { $0.groundBalls > $1.groundBalls }
        case .goals:
            entries = entries.filter { $0.goals > 0 }
            entries.sort { $0.goals > $1.goals }
        case .assists:
            entries = entries.filter { $0.assists > 0 }
            entries.sort { $0.assists > $1.assists }
        case .points:
            entries = entries.filter { ($0.goals + $0.assists) > 0 }
            entries.sort { ($0.goals + $0.assists) > ($1.goals + $1.assists) }
        }
        return entries
    }

    private func gameStatPlayerRow(entry: LeaderboardEntry, rank: Int, category: StatCategory) -> some View {
        HStack(spacing: 12) {
            Text("\(rank)")
                .font(.caption.bold())
                .foregroundStyle(rank <= 3 ? FOATheme.gold : .secondary)
                .frame(width: 24)

            VStack(alignment: .leading, spacing: 2) {
                Text(entry.userName.isEmpty ? entry.userEmail : entry.userName)
                    .font(.subheadline.bold())
                    .foregroundStyle(.white)
                    .lineLimit(1)

                HStack(spacing: 8) {
                    if !entry.state.isEmpty {
                        Label(entry.state, systemImage: "mappin")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    if entry.foAttempts > 0 {
                        Text(String(format: "%.0f%% FO", entry.foPercentage))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text(statValue(for: entry, category: category))
                    .font(.subheadline.bold())
                    .foregroundStyle(FOATheme.gold)
                Text(category.shortLabel)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .background(FOATheme.cardBackground)
        .clipShape(.rect(cornerRadius: 10))
    }

    private func statValue(for entry: LeaderboardEntry, category: StatCategory) -> String {
        switch category {
        case .foWins: return "\(entry.foWins)"
        case .foPercent: return String(format: "%.1f%%", entry.foPercentage)
        case .groundBalls: return "\(entry.groundBalls)"
        case .goals: return "\(entry.goals)"
        case .assists: return "\(entry.assists)"
        case .points: return "\(entry.goals + entry.assists)"
        }
    }

    private func adminLevelColor(_ level: String) -> Color {
        switch level {
        case "Youth": return .green
        case "High School": return .orange
        case "College": return .blue
        default: return .secondary
        }
    }

    private var bonusCodesSection: some View {
        BonusCodesAdminView(supabaseService: supabaseService)
    }
}

nonisolated enum AdminTab: CaseIterable, Sendable {
    case leaderboard, gameStats, bonusCodes, notifications, inAppMessages, recruiting, webPortal

    var title: String {
        switch self {
        case .leaderboard: return "Players"
        case .gameStats: return "Stats"
        case .bonusCodes: return "Codes"
        case .notifications: return "Push"
        case .inAppMessages: return "In-App"
        case .recruiting: return "Recruit"
        case .webPortal: return "Portal"
        }
    }

    var icon: String {
        switch self {
        case .leaderboard: return "trophy.fill"
        case .gameStats: return "chart.bar.fill"
        case .bonusCodes: return "gift.fill"
        case .notifications: return "megaphone.fill"
        case .inAppMessages: return "bubble.left.and.text.bubble.right.fill"
        case .recruiting: return "graduationcap.fill"
        case .webPortal: return "globe"
        }
    }
}

nonisolated enum StatCategory: CaseIterable, Sendable {
    case foWins, foPercent, groundBalls, goals, assists, points

    var title: String {
        switch self {
        case .foWins: return "FO Wins"
        case .foPercent: return "FO%"
        case .groundBalls: return "Ground Balls"
        case .goals: return "Goals"
        case .assists: return "Assists"
        case .points: return "Points"
        }
    }

    var shortLabel: String {
        switch self {
        case .foWins: return "wins"
        case .foPercent: return "FO%"
        case .groundBalls: return "GB"
        case .goals: return "G"
        case .assists: return "A"
        case .points: return "pts"
        }
    }
}
