import SwiftUI

struct ScheduleView: View {
    let scheduleViewModel: ScheduleViewModel
    let playerStatsViewModel: PlayerStatsViewModel
    let supabaseService: SupabaseService
    let authService: AuthService
    let storageService: StorageService
    @State private var showAddGame: Bool = false
    @State private var editingGame: ScheduleGame? = nil
    @State private var showSyncConfirmation: Bool = false
    @State private var loggingStatsGame: ScheduleGame? = nil
    @State private var editingLinkedGame: ScheduleGame? = nil
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                FOATheme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 20) {
                        if let next = scheduleViewModel.nextGame {
                            nextGameCard(next)
                        }

                        calendarSyncBanner

                        if !scheduleViewModel.upcomingGames.isEmpty {
                            gameSection(title: "Upcoming", games: scheduleViewModel.upcomingGames, isUpcoming: true)
                        }

                        if !scheduleViewModel.pastGames.isEmpty {
                            gameSection(title: "Completed", games: scheduleViewModel.pastGames, isUpcoming: false)
                        }

                        if scheduleViewModel.games.isEmpty {
                            emptyState
                        }
                    }
                    .padding()
                }
            }
            .preferredColorScheme(.dark)
            .navigationTitle("Schedule")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(FOATheme.gold)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showAddGame = true
                    } label: {
                        Image(systemName: "plus")
                            .fontWeight(.semibold)
                            .foregroundStyle(FOATheme.gold)
                    }
                }
            }
            .sheet(isPresented: $showAddGame) {
                AddScheduleGameView(viewModel: scheduleViewModel)
            }
            .sheet(item: $editingGame) { game in
                AddScheduleGameView(viewModel: scheduleViewModel, existingGame: game)
            }
            .alert("Sync All to Calendar", isPresented: $showSyncConfirmation) {
                Button("Sync") {
                    Task { await scheduleViewModel.syncAllToCalendar() }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Add all scheduled games to your device calendar with 1-hour reminders.")
            }
            .sheet(item: $loggingStatsGame) { game in
                if !playerStatsViewModel.seasons.isEmpty {
                    GameLogEntryView(
                        viewModel: playerStatsViewModel,
                        seasonIndex: playerStatsViewModel.selectedSeasonIndex,
                        supabaseService: supabaseService,
                        authService: authService,
                        storageService: storageService,
                        scheduleGame: game,
                        scheduleViewModel: scheduleViewModel
                    )
                }
            }
            .sheet(item: $editingLinkedGame) { game in
                if let logId = game.linkedGameLogId,
                   let seasonIdx = playerStatsViewModel.seasons.firstIndex(where: { $0.games.contains(where: { $0.id == logId }) }),
                   let existingLog = playerStatsViewModel.seasons[seasonIdx].games.first(where: { $0.id == logId }) {
                    GameLogEntryView(
                        viewModel: playerStatsViewModel,
                        seasonIndex: seasonIdx,
                        existingGame: existingLog,
                        supabaseService: supabaseService,
                        authService: authService,
                        storageService: storageService
                    )
                }
            }
        }
    }

    private func nextGameCard(_ game: ScheduleGame) -> some View {
        VStack(spacing: 12) {
            HStack {
                Text("NEXT GAME")
                    .font(.caption.bold())
                    .foregroundStyle(FOATheme.gold)
                    .tracking(1.2)
                Spacer()
                Text(daysUntil(game.date))
                    .font(.caption.bold())
                    .foregroundStyle(.white.opacity(0.6))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(.white.opacity(0.1))
                    .clipShape(.capsule)
            }

            HStack(spacing: 16) {
                VStack(spacing: 4) {
                    Image(systemName: game.isHome ? "house.fill" : "airplane")
                        .font(.title2)
                        .foregroundStyle(game.isHome ? .green : .orange)
                    Text(game.isHome ? "HOME" : "AWAY")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.secondary)
                }
                .frame(width: 50)

                VStack(alignment: .leading, spacing: 4) {
                    Text("vs \(game.opponent)")
                        .font(.title3.bold())
                        .foregroundStyle(.white)
                    Text(game.formattedDate)
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.7))
                    HStack(spacing: 4) {
                        Image(systemName: "clock.fill")
                            .font(.caption2)
                        Text(game.formattedTime)
                            .font(.subheadline.bold())
                    }
                    .foregroundStyle(FOATheme.gold)
                }

                Spacer()
            }

            if !game.location.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "mappin.circle.fill")
                        .font(.caption)
                        .foregroundStyle(FOATheme.gold)
                    Text(game.location)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.6))
                    Spacer()
                }
            }
        }
        .padding(16)
        .background(
            LinearGradient(
                colors: [FOATheme.gold.opacity(0.15), FOATheme.cardBackground],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(.rect(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(FOATheme.gold.opacity(0.3), lineWidth: 1)
        )
    }

    private var calendarSyncBanner: some View {
        Button {
            if scheduleViewModel.calendarAccessGranted {
                showSyncConfirmation = true
            } else {
                Task { await scheduleViewModel.requestCalendarAccess() }
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: scheduleViewModel.calendarAccessGranted ? "calendar.badge.checkmark" : "calendar.badge.plus")
                    .font(.title3)
                    .foregroundStyle(FOATheme.gold)
                    .frame(width: 36)

                VStack(alignment: .leading, spacing: 2) {
                    Text(scheduleViewModel.calendarAccessGranted ? "Sync to Calendar" : "Connect Calendar")
                        .font(.subheadline.bold())
                        .foregroundStyle(.white)
                    Text(scheduleViewModel.calendarAccessGranted ? "Add all games to your iCal" : "Tap to enable calendar sync")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(14)
            .background(FOATheme.cardBackground)
            .clipShape(.rect(cornerRadius: 12))
        }
    }

    private func gameSection(title: String, games: [ScheduleGame], isUpcoming: Bool) -> some View {
        VStack(spacing: 12) {
            HStack {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.white)
                Spacer()
                Text("\(games.count) games")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            ForEach(games) { game in
                if !isUpcoming {
                    Button {
                        if game.linkedGameLogId != nil {
                            editingLinkedGame = game
                        } else {
                            loggingStatsGame = game
                        }
                    } label: {
                        scheduleRow(game, isUpcoming: isUpcoming)
                    }
                    .contextMenu {
                        if game.linkedGameLogId != nil {
                            Button {
                                editingLinkedGame = game
                            } label: {
                                Label("Edit Stats", systemImage: "chart.bar.fill")
                            }
                        } else {
                            Button {
                                loggingStatsGame = game
                            } label: {
                                Label("Log Stats", systemImage: "chart.bar.fill")
                            }
                        }
                        Button { editingGame = game } label: {
                            Label("Edit Game", systemImage: "pencil")
                        }
                        Button(role: .destructive) {
                            scheduleViewModel.deleteGame(game)
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                } else {
                    scheduleRow(game, isUpcoming: isUpcoming)
                        .contextMenu {
                            Button { editingGame = game } label: {
                                Label("Edit", systemImage: "pencil")
                            }
                            Button(role: .destructive) {
                                scheduleViewModel.deleteGame(game)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                }
            }
        }
    }

    private func scheduleRow(_ game: ScheduleGame, isUpcoming: Bool) -> some View {
        HStack(spacing: 14) {
            VStack(spacing: 2) {
                Text(game.date.formatted(.dateTime.month(.abbreviated)))
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(FOATheme.gold)
                    .textCase(.uppercase)
                Text(game.date.formatted(.dateTime.day()))
                    .font(.system(.title2, design: .rounded).bold())
                    .foregroundStyle(.white)
            }
            .frame(width: 44)

            Rectangle()
                .fill(isUpcoming ? FOATheme.gold : .white.opacity(0.15))
                .frame(width: 3, height: 40)
                .clipShape(.rect(cornerRadius: 2))

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Image(systemName: game.isHome ? "house.fill" : "airplane")
                        .font(.caption2)
                        .foregroundStyle(game.isHome ? .green : .orange)
                    Text("vs \(game.opponent)")
                        .font(.subheadline.bold())
                        .foregroundStyle(.white)
                }
                HStack(spacing: 12) {
                    Text(game.formattedTime)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.6))
                    if !game.location.isEmpty {
                        Text(game.location)
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.4))
                            .lineLimit(1)
                    }
                }
            }

            Spacer()

            if game.calendarEventId != nil {
                Image(systemName: "calendar.badge.checkmark")
                    .font(.caption)
                    .foregroundStyle(.green.opacity(0.7))
            }

            if !isUpcoming {
                if game.linkedGameLogId != nil {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption2)
                            .foregroundStyle(.green)
                        Text("Logged")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.green.opacity(0.8))
                    }
                } else {
                    HStack(spacing: 4) {
                        Image(systemName: "chart.bar.fill")
                            .font(.caption2)
                        Text("Log")
                            .font(.system(size: 10, weight: .semibold))
                    }
                    .foregroundStyle(FOATheme.gold)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(FOATheme.gold.opacity(0.15))
                    .clipShape(.capsule)
                }
            } else if game.linkedGameLogId != nil {
                Image(systemName: "chart.bar.fill")
                    .font(.caption)
                    .foregroundStyle(FOATheme.gold.opacity(0.7))
            }
        }
        .padding(14)
        .background(FOATheme.cardBackground)
        .clipShape(.rect(cornerRadius: 14))
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "calendar")
                .font(.system(size: 40))
                .foregroundStyle(FOATheme.gold.opacity(0.4))
            Text("No Games Scheduled")
                .font(.headline)
                .foregroundStyle(.white.opacity(0.6))
            Text("Add your full season schedule and sync it to your calendar")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button {
                showAddGame = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "plus.circle.fill")
                    Text("Add Game")
                }
                .font(.subheadline.bold())
                .foregroundStyle(.black)
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
                .background(FOATheme.gold)
                .clipShape(.capsule)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
        .background(FOATheme.cardBackground)
        .clipShape(.rect(cornerRadius: 16))
    }

    private func daysUntil(_ date: Date) -> String {
        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: Date()), to: Calendar.current.startOfDay(for: date)).day ?? 0
        if days == 0 { return "TODAY" }
        if days == 1 { return "TOMORROW" }
        return "IN \(days) DAYS"
    }

}
