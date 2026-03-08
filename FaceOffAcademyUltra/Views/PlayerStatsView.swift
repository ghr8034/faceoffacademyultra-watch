import SwiftUI

struct PlayerStatsView: View {
    let supabaseService: SupabaseService
    let authService: AuthService
    let storageService: StorageService
    @State private var viewModel = PlayerStatsViewModel()
    @State private var scheduleViewModel = ScheduleViewModel()
    @State private var showAddGame: Bool = false
    @State private var showAddSeason: Bool = false
    @State private var showSchedule: Bool = false
    @State private var editingGame: GameLog? = nil
    @State private var newSeasonYear: Int = Calendar.current.component(.year, from: Date())
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                FOATheme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 20) {
                        schedulePreviewCard
                        seasonPicker
                        if let season = viewModel.currentSeason {
                            seasonSummaryCard(season)
                            gameLogSection(season)
                        }
                    }
                    .padding()
                }
            }
            .preferredColorScheme(.dark)
            .navigationTitle("Player Stats & Schedule")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(FOATheme.gold)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button { showAddGame = true } label: {
                            Label("Log Game", systemImage: "plus.circle")
                        }
                        Button { showSchedule = true } label: {
                            Label("Schedule", systemImage: "calendar")
                        }
                        Button { showAddSeason = true } label: {
                            Label("Add Season", systemImage: "calendar.badge.plus")
                        }
                    } label: {
                        Image(systemName: "plus")
                            .fontWeight(.semibold)
                            .foregroundStyle(FOATheme.gold)
                    }
                }
            }
            .sheet(isPresented: $showAddGame) {
                if !viewModel.seasons.isEmpty {
                    GameLogEntryView(viewModel: viewModel, seasonIndex: viewModel.selectedSeasonIndex, supabaseService: supabaseService, authService: authService, storageService: storageService)
                }
            }
            .sheet(item: $editingGame) { game in
                GameLogEntryView(viewModel: viewModel, seasonIndex: viewModel.selectedSeasonIndex, existingGame: game, supabaseService: supabaseService, authService: authService, storageService: storageService)
            }
            .sheet(isPresented: $showSchedule) {
                ScheduleView(scheduleViewModel: scheduleViewModel, playerStatsViewModel: viewModel, supabaseService: supabaseService, authService: authService, storageService: storageService)
            }
            .alert("Add Season", isPresented: $showAddSeason) {
                TextField("Year", value: $newSeasonYear, format: .number)
                    .keyboardType(.numberPad)
                Button("Add") {
                    viewModel.addSeason(year: newSeasonYear)
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Enter the season year")
            }
        }
    }

    private var seasonPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(Array(viewModel.seasons.enumerated()), id: \.element.id) { index, season in
                    Button {
                        withAnimation(.spring(duration: 0.3)) {
                            viewModel.selectedSeasonIndex = index
                        }
                    } label: {
                        VStack(spacing: 4) {
                            Text(verbatim: "\(season.year)")
                                .font(.system(.headline, design: .rounded))
                                .monospacedDigit()
                            Text("\(season.games.count) games")
                                .font(.caption2)
                        }
                        .foregroundStyle(viewModel.selectedSeasonIndex == index ? .black : .white)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 12)
                        .background(viewModel.selectedSeasonIndex == index ? FOATheme.gold : FOATheme.cardBackground)
                        .clipShape(.rect(cornerRadius: 12))
                    }
                }
            }
        }
        .contentMargins(.horizontal, 0)
    }

    private func seasonSummaryCard(_ season: Season) -> some View {
        VStack(spacing: 16) {
            HStack {
                Text(verbatim: "\(season.year) Season")
                    .font(.title3.bold())
                    .foregroundStyle(.white)
                Spacer()
                if season.totalFaceoffAttempts > 0 {
                    Text(String(format: "%.1f%% FO", season.faceoffPercentage))
                        .font(.system(.title3, design: .rounded).bold())
                        .foregroundStyle(foPercentageColor(season.faceoffPercentage))
                }
            }

            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible()),
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: 12) {
                summaryStatCell(value: "\(season.totalFaceoffsWon)", label: "FO Won", color: .green)
                summaryStatCell(value: "\(season.totalFaceoffsLost)", label: "FO Lost", color: .red)
                summaryStatCell(value: "\(season.totalGoals)", label: "Goals", color: FOATheme.gold)
                summaryStatCell(value: "\(season.totalAssists)", label: "Assists", color: .cyan)
            }

            HStack(spacing: 0) {
                miniStat(value: "\(season.totalFaceoffAttempts)", label: "FO ATT")
                Divider().frame(height: 28).background(.white.opacity(0.1))
                miniStat(value: "\(season.totalGroundBalls)", label: "GB")
                Divider().frame(height: 28).background(.white.opacity(0.1))
                miniStat(value: "\(season.totalPoints)", label: "PTS")
                Divider().frame(height: 28).background(.white.opacity(0.1))
                miniStat(value: "\(season.games.count)", label: "GP")
            }
            .padding(.vertical, 8)
            .background(FOATheme.background.opacity(0.5))
            .clipShape(.rect(cornerRadius: 8))
        }
        .padding(16)
        .background(FOATheme.cardBackground)
        .clipShape(.rect(cornerRadius: 16))
    }

    private func summaryStatCell(value: String, label: String, color: Color) -> some View {
        VStack(spacing: 6) {
            Text(value)
                .font(.system(.title2, design: .rounded).bold())
                .foregroundStyle(color)
            Text(label)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(color.opacity(0.1))
        .clipShape(.rect(cornerRadius: 10))
    }

    private func miniStat(value: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.subheadline.bold().monospacedDigit())
                .foregroundStyle(.white)
            Text(label)
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(.white.opacity(0.4))
        }
        .frame(maxWidth: .infinity)
    }

    private func gameLogSection(_ season: Season) -> some View {
        VStack(spacing: 12) {
            HStack {
                Text("Game Log")
                    .font(.headline)
                    .foregroundStyle(.white)
                Spacer()
                if !season.games.isEmpty {
                    Text("\(season.games.count) games")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if season.games.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "sportscourt")
                        .font(.system(size: 40))
                        .foregroundStyle(FOATheme.gold.opacity(0.4))
                    Text("No Games Logged")
                        .font(.headline)
                        .foregroundStyle(.white.opacity(0.6))
                    Text("Tap + to log your first game")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Button {
                        showAddGame = true
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "plus.circle.fill")
                            Text("Log Game")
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
            } else {
                ForEach(Array(season.games.enumerated()), id: \.element.id) { gameIndex, game in
                    gameRow(game, gameNumber: season.games.count - gameIndex)
                        .contextMenu {
                            Button { editingGame = game } label: {
                                Label("Edit", systemImage: "pencil")
                            }
                            Button(role: .destructive) {
                                if let idx = season.games.firstIndex(where: { $0.id == game.id }) {
                                    viewModel.deleteGame(at: IndexSet(integer: idx), inSeasonAt: viewModel.selectedSeasonIndex)
                                }
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                }
            }
        }
    }

    private func gameRow(_ game: GameLog, gameNumber: Int) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text("Game \(gameNumber)")
                            .font(.subheadline.bold())
                            .foregroundStyle(.white)
                        if !game.opponent.isEmpty {
                            Text("vs \(game.opponent)")
                                .font(.subheadline)
                                .foregroundStyle(.white.opacity(0.7))
                        }
                    }
                    Text(game.date.formatted(.dateTime.month(.abbreviated).day().year()))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if game.faceoffAttempts > 0 {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(String(format: "%.0f%%", game.faceoffPercentage))
                            .font(.system(.title3, design: .rounded).bold())
                            .foregroundStyle(foPercentageColor(game.faceoffPercentage))
                        Text("FO%")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Divider()
                .background(.white.opacity(0.08))
                .padding(.vertical, 10)

            HStack(spacing: 0) {
                gameStatPill(value: "\(game.faceoffsWon)/\(game.faceoffAttempts)", label: "FO")
                gameStatPill(value: "\(game.goals)", label: "G")
                gameStatPill(value: "\(game.assists)", label: "A")
                gameStatPill(value: "\(game.groundBalls)", label: "GB")
                gameStatPill(value: "\(game.points)", label: "PTS")
            }

            if !game.notes.isEmpty {
                HStack {
                    Text(game.notes)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.5))
                        .lineLimit(2)
                    Spacer()
                }
                .padding(.top, 8)
            }
        }
        .padding(14)
        .background(FOATheme.cardBackground)
        .clipShape(.rect(cornerRadius: 14))
    }

    private func gameStatPill(value: String, label: String) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.system(.subheadline, design: .rounded).bold())
                .foregroundStyle(.white)
                .monospacedDigit()
            Text(label)
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(.white.opacity(0.35))
        }
        .frame(maxWidth: .infinity)
    }

    private var schedulePreviewCard: some View {
        Group {
            if let next = scheduleViewModel.nextGame {
                Button { showSchedule = true } label: {
                    HStack(spacing: 14) {
                        VStack(spacing: 4) {
                            Image(systemName: next.isHome ? "house.fill" : "airplane")
                                .font(.title3)
                                .foregroundStyle(next.isHome ? .green : .orange)
                            Text(next.isHome ? "HOME" : "AWAY")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundStyle(.secondary)
                        }
                        .frame(width: 40)

                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text("NEXT GAME")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(FOATheme.gold)
                                    .tracking(1)
                                Spacer()
                                Text(nextGameCountdown(next.date))
                                    .font(.caption2.bold())
                                    .foregroundStyle(.white.opacity(0.5))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(.white.opacity(0.08))
                                    .clipShape(.capsule)
                            }
                            Text("vs \(next.opponent)")
                                .font(.subheadline.bold())
                                .foregroundStyle(.white)
                            HStack(spacing: 8) {
                                Text(next.formattedDate)
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.6))
                                Text("\u{2022}")
                                    .foregroundStyle(.white.opacity(0.3))
                                Text(next.formattedTime)
                                    .font(.caption.bold())
                                    .foregroundStyle(FOATheme.gold)
                            }
                        }

                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(14)
                    .background(
                        LinearGradient(
                            colors: [FOATheme.gold.opacity(0.1), FOATheme.cardBackground],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .clipShape(.rect(cornerRadius: 14))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(FOATheme.gold.opacity(0.2), lineWidth: 1)
                    )
                }
            } else {
                Button { showSchedule = true } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "calendar.badge.plus")
                            .font(.title3)
                            .foregroundStyle(FOATheme.gold)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Add Your Schedule")
                                .font(.subheadline.bold())
                                .foregroundStyle(.white)
                            Text("Upload games & sync to iCal")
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
                    .clipShape(.rect(cornerRadius: 14))
                }
            }
        }
    }

    private func nextGameCountdown(_ date: Date) -> String {
        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: Date()), to: Calendar.current.startOfDay(for: date)).day ?? 0
        if days == 0 { return "TODAY" }
        if days == 1 { return "TOMORROW" }
        return "IN \(days) DAYS"
    }

    private func foPercentageColor(_ pct: Double) -> Color {
        if pct >= 60 { return .green }
        if pct >= 50 { return FOATheme.gold }
        if pct >= 40 { return .orange }
        return .red
    }
}
