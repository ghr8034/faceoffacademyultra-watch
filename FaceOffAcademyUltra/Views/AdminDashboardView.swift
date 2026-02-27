import SwiftUI

struct AdminDashboardView: View {
    let supabaseService: SupabaseService
    let pushService: PushNotificationService
    let inAppMessageService: InAppMessageService
    @State private var selectedTab: AdminTab = .leaderboard
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                FOATheme.background.ignoresSafeArea()

                VStack(spacing: 0) {
                    tabBar

                    switch selectedTab {
                    case .leaderboard:
                        adminLeaderboardSection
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
                statsOverview

                if supabaseService.isLoading {
                    ProgressView().tint(FOATheme.gold).padding(.top, 40)
                } else {
                    VStack(spacing: 4) {
                        HStack {
                            Text("Top Players")
                                .font(.headline)
                                .foregroundStyle(.white)
                            Spacer()
                            Text("\(supabaseService.leaderboard.count) players")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        ForEach(Array(supabaseService.leaderboard.prefix(20).enumerated()), id: \.element.id) { index, entry in
                            adminPlayerRow(entry: entry, rank: index + 1)
                        }
                    }
                }
            }
            .padding()
        }
    }

    private var statsOverview: some View {
        let totalPlayers = supabaseService.leaderboard.count
        let totalReps = supabaseService.leaderboard.reduce(0) { $0 + $1.totalReps }
        let totalSessions = supabaseService.leaderboard.reduce(0) { $0 + $1.totalSessions }
        let uniqueStates = Set(supabaseService.leaderboard.map(\.state)).count

        return LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
            adminStatCard(value: "\(totalPlayers)", label: "Players", icon: "person.2.fill", color: .blue)
            adminStatCard(value: "\(totalReps)", label: "Total Reps", icon: "repeat", color: FOATheme.gold)
            adminStatCard(value: "\(totalSessions)", label: "Sessions", icon: "calendar", color: .green)
            adminStatCard(value: "\(uniqueStates)", label: "States", icon: "map.fill", color: .purple)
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

                HStack(spacing: 8) {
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

    private var bonusCodesSection: some View {
        BonusCodesAdminView(supabaseService: supabaseService)
    }
}

nonisolated enum AdminTab: CaseIterable, Sendable {
    case leaderboard, bonusCodes, notifications, inAppMessages, recruiting, webPortal

    var title: String {
        switch self {
        case .leaderboard: return "Players"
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
        case .bonusCodes: return "gift.fill"
        case .notifications: return "megaphone.fill"
        case .inAppMessages: return "bubble.left.and.text.bubble.right.fill"
        case .recruiting: return "graduationcap.fill"
        case .webPortal: return "globe"
        }
    }
}
