import SwiftUI

struct GameDayView: View {
    let pushService: PushNotificationService
    @State private var viewModel = GameDayViewModel()
    @State private var alertService = GameAlertService()
    @State private var showNotificationTip: Bool = false

    init(pushService: PushNotificationService) {
        self.pushService = pushService
    }

    private var shouldShowDailyTip: Bool {
        let key = "gameDayNotificationTipLastShown"
        guard let lastShown = UserDefaults.standard.object(forKey: key) as? Date else { return true }
        return !Calendar.current.isDateInToday(lastShown)
    }

    private func markTipShownToday() {
        UserDefaults.standard.set(Date(), forKey: "gameDayNotificationTipLastShown")
    }

    var body: some View {
        NavigationStack {
            ZStack {
                FOATheme.background.ignoresSafeArea()

                if viewModel.isLoading && viewModel.matchups.isEmpty {
                    loadingState
                } else if let error = viewModel.errorMessage, viewModel.matchups.isEmpty {
                    errorState(error)
                } else {
                    mainContent
                }
            }
            .preferredColorScheme(.dark)
            .navigationTitle("Game Day")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        ForEach(NCAADivision.allCases, id: \.self) { division in
                            Button {
                                viewModel.switchDivision(to: division)
                            } label: {
                                if division == viewModel.selectedDivision {
                                    Label(division.displayName, systemImage: "checkmark")
                                } else {
                                    Text(division.displayName)
                                }
                            }
                        }
                    } label: {
                        Text(viewModel.selectedDivision.displayName)
                            .font(.caption)
                            .fontWeight(.heavy)
                            .foregroundStyle(.black)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(FOATheme.gold)
                            .clipShape(.capsule)
                    }
                }
            }
            .task {
                viewModel.alertService = alertService
                if shouldShowDailyTip {
                    showNotificationTip = true
                    markTipShownToday()
                }
                await viewModel.runAutoRefresh()
            }
            .sheet(isPresented: $showNotificationTip) {
                NotificationTipSheet()
                    .presentationDetents([.height(340)])
                    .presentationDragIndicator(.visible)
                    .presentationBackground(FOATheme.cardBackground)
            }
            .alert("Notifications Disabled", isPresented: $alertService.showPermissionPrompt) {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Enable notifications in Settings to receive score updates for games you follow.")
            }
        }
    }

    private var mainContent: some View {
        ScrollView {
            LazyVStack(spacing: 16) {
                if let selected = viewModel.selectedGame {
                    selectedGameSection(selected)
                } else {
                    dateNavigator
                    if viewModel.matchups.isEmpty && !viewModel.isLoading {
                        noGamesState
                    } else {
                        matchupsList
                    }

                    if viewModel.isToday && !viewModel.hasLiveOrFinalGames && !viewModel.recentResults.isEmpty {
                        recentResultsSection
                    }
                }
            }
            .padding(.horizontal)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .refreshable {
            await viewModel.loadMatchups()
        }
    }

    private var dateNavigator: some View {
        VStack(spacing: 10) {
            HStack {
                Text(viewModel.selectedDivision.fullName)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(FOATheme.gold)
                Spacer()
                if viewModel.isToday {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(.green)
                            .frame(width: 6, height: 6)
                        Text("LIVE")
                            .font(.caption2)
                            .fontWeight(.bold)
                            .foregroundStyle(.green)
                    }
                    .opacity(viewModel.matchups.contains(where: \.isLive) ? 1 : 0)
                }
            }

            HStack(spacing: 0) {
                Button {
                    viewModel.goToPreviousDay()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(viewModel.canGoBack ? FOATheme.gold : .white.opacity(0.15))
                        .frame(width: 36, height: 36)
                        .background(FOATheme.surfaceBackground)
                        .clipShape(.circle)
                }
                .disabled(!viewModel.canGoBack)

                Spacer()

                VStack(spacing: 2) {
                    Text(viewModel.selectedDate, format: .dateTime.weekday(.wide))
                        .font(.caption2)
                        .fontWeight(.medium)
                        .foregroundStyle(.white.opacity(0.4))
                    Text(viewModel.selectedDate, format: .dateTime.month(.wide).day().year())
                        .font(.subheadline)
                        .fontWeight(.bold)
                        .foregroundStyle(.white)
                }

                Spacer()

                Button {
                    viewModel.goToNextDay()
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(viewModel.canGoForward ? FOATheme.gold : .white.opacity(0.15))
                        .frame(width: 36, height: 36)
                        .background(FOATheme.surfaceBackground)
                        .clipShape(.circle)
                }
                .disabled(!viewModel.canGoForward)
            }

            if !viewModel.isToday {
                Button {
                    viewModel.goToDate(Date())
                } label: {
                    Text("Jump to Today")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundStyle(.black)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(FOATheme.gold)
                        .clipShape(.capsule)
                }
            }
        }
        .padding(.bottom, 4)
    }

    private var matchupsList: some View {
        ForEach(viewModel.matchups) { game in
            Button {
                if !game.isUpcoming {
                    withAnimation(.spring(duration: 0.3)) {
                        viewModel.selectGame(game)
                    }
                }
            } label: {
                MatchupCard(game: game, isFollowing: alertService.isFollowing(game.id))
            }
            .buttonStyle(.plain)
            .overlay(alignment: .topTrailing) {
                GameAlertButton(isFollowing: alertService.isFollowing(game.id)) {
                    alertService.toggleFollow(for: game, pushService: pushService)
                }
                .padding(8)
            }
        }
    }

    private func selectedGameSection(_ game: GameMatchup) -> some View {
        VStack(spacing: 16) {
            Button {
                withAnimation(.spring(duration: 0.3)) {
                    viewModel.clearSelection()
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.left")
                        .font(.caption)
                    Text("All Games")
                        .font(.subheadline)
                        .fontWeight(.medium)
                }
                .foregroundStyle(FOATheme.gold)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            MatchupCard(game: game, expanded: true, isFollowing: alertService.isFollowing(game.id))
                .overlay(alignment: .topTrailing) {
                    GameAlertButton(isFollowing: alertService.isFollowing(game.id)) {
                        alertService.toggleFollow(for: game, pushService: pushService)
                    }
                    .padding(8)
                }

            if alertService.isFollowing(game.id) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Image(systemName: "bell.fill")
                            .font(.caption2)
                            .foregroundStyle(FOATheme.gold)
                        Text("Game Alerts Active")
                            .font(.caption2)
                            .fontWeight(.bold)
                            .foregroundStyle(FOATheme.gold)
                    }
                    HStack(spacing: 12) {
                        Label("All goals", systemImage: "target")
                        Label("Quarter scores", systemImage: "clock.fill")
                    }
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.5))
                    Label("Final score", systemImage: "flag.checkered")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.5))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(FOATheme.gold.opacity(0.08))
                .clipShape(.rect(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(FOATheme.gold.opacity(0.2), lineWidth: 0.5)
                )
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            linescoreSection(game)
                .transition(.opacity.combined(with: .offset(y: 8)))
                .animation(.spring(duration: 0.35, bounce: 0.15), value: game.homeLinescores)

            teamStatsSection
                .transition(.opacity.combined(with: .offset(y: 8)))
                .animation(.spring(duration: 0.35, bounce: 0.15), value: viewModel.teamBoxscores.count)

            goalieStatsSection
                .transition(.opacity.combined(with: .offset(y: 8)))

            faceoffSection
                .transition(.opacity.combined(with: .offset(y: 8)))
                .animation(.spring(duration: 0.35, bounce: 0.15), value: viewModel.faceoffPlayers.count)

            playerBoxscoreSection
                .transition(.opacity.combined(with: .offset(y: 8)))
                .animation(.spring(duration: 0.35, bounce: 0.15), value: viewModel.teamBoxscores.count)
        }
    }

    private var faceoffSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "figure.lacrosse")
                    .foregroundStyle(FOATheme.gold)
                Text("Face-Off Stats")
                    .font(.headline)
                    .fontWeight(.bold)
                    .foregroundStyle(.white)
                Spacer()
                if viewModel.isLoadingFaceoff {
                    ProgressView()
                        .tint(FOATheme.gold)
                        .scaleEffect(0.7)
                } else if let refreshed = viewModel.statsLastRefreshed, viewModel.selectedGame?.isLive == true {
                    Text(refreshed, format: .dateTime.hour().minute().second())
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.3))
                }
            }

            if viewModel.faceoffPlayers.isEmpty && !viewModel.isLoadingFaceoff {
                VStack(spacing: 8) {
                    if let reason = viewModel.faceoffUnavailableReason {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.title2)
                            .foregroundStyle(FOATheme.gold.opacity(0.6))
                        Text(reason)
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.5))
                            .multilineTextAlignment(.center)
                        Button {
                            if let game = viewModel.selectedGame {
                                Task { await viewModel.loadFaceoffPlayers(for: game) }
                            }
                        } label: {
                            Text("Retry")
                                .font(.caption.bold())
                                .foregroundStyle(.black)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 6)
                                .background(FOATheme.gold)
                                .clipShape(.capsule)
                        }
                        .padding(.top, 4)
                    } else {
                        Image(systemName: "sportscourt")
                            .font(.title2)
                            .foregroundStyle(.white.opacity(0.3))
                        Text("Face-off stats not yet available")
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.4))
                        Text("Stats appear once the game begins")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.25))
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
                .background(FOATheme.cardBackground)
                .clipShape(.rect(cornerRadius: 12))
            } else {
                VStack(spacing: 0) {
                    HStack {
                        Text("PLAYER")
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text("FOT")
                            .frame(width: 36)
                        Text("FOW")
                            .frame(width: 38)
                        Text("FO%")
                            .frame(width: 46)
                    }
                    .font(.caption2)
                    .fontWeight(.bold)
                    .foregroundStyle(.white.opacity(0.4))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(FOATheme.surfaceBackground)

                    ForEach(viewModel.faceoffPlayers) { player in
                        FaceoffPlayerRow(player: player)
                    }
                }
                .clipShape(.rect(cornerRadius: 12))
            }
        }
    }

    private func linescoreSection(_ game: GameMatchup) -> some View {
        Group {
            if let homeLS = game.homeLinescores, let awayLS = game.awayLinescores,
               !homeLS.isEmpty, !awayLS.isEmpty,
               homeLS.contains(where: { $0 != "0" && !$0.isEmpty }) || awayLS.contains(where: { $0 != "0" && !$0.isEmpty }) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Image(systemName: "tablecells")
                            .foregroundStyle(FOATheme.gold)
                        Text("Scoring")
                            .font(.headline)
                            .fontWeight(.bold)
                            .foregroundStyle(.white)
                    }

                    VStack(spacing: 0) {
                        let periods = max(homeLS.count, awayLS.count)
                        HStack(spacing: 0) {
                            Text("")
                                .frame(maxWidth: .infinity, alignment: .leading)
                            ForEach(0..<periods, id: \.self) { i in
                                Text(periodLabel(index: i, totalPeriods: periods))
                                    .frame(width: 32)
                            }
                            Text("T")
                                .fontWeight(.bold)
                                .frame(width: 36)
                        }
                        .font(.caption2)
                        .fontWeight(.semibold)
                        .foregroundStyle(.white.opacity(0.4))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(FOATheme.surfaceBackground)

                        linescoreRow(team: game.awayTeam, color: game.awayColor, scores: awayLS, total: game.awayScore)
                        linescoreRow(team: game.homeTeam, color: game.homeColor, scores: homeLS, total: game.homeScore)
                    }
                    .clipShape(.rect(cornerRadius: 12))
                }
            }
        }
    }

    private func periodLabel(index: Int, totalPeriods: Int) -> String {
        if totalPeriods <= 4 {
            return "Q\(index + 1)"
        }
        if index < 4 {
            return "Q\(index + 1)"
        }
        let otNum = index - 3
        return otNum > 1 ? "OT\(otNum)" : "OT"
    }

    private func linescoreRow(team: String, color: Color, scores: [String], total: String) -> some View {
        HStack(spacing: 0) {
            HStack(spacing: 6) {
                Circle()
                    .fill(color)
                    .frame(width: 8, height: 8)
                Text(team)
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(.white.opacity(0.8))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            ForEach(Array(scores.enumerated()), id: \.offset) { _, score in
                Text(score)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.white.opacity(0.6))
                    .frame(width: 32)
            }

            Text(total)
                .font(.caption.monospacedDigit().bold())
                .foregroundStyle(.white)
                .frame(width: 36)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(FOATheme.cardBackground)
    }

    private var teamStatsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "chart.bar.xaxis")
                    .foregroundStyle(FOATheme.gold)
                Text("Team Stats")
                    .font(.headline)
                    .fontWeight(.bold)
                    .foregroundStyle(.white)
                Spacer()
                if viewModel.isLoadingBoxscore {
                    ProgressView()
                        .tint(FOATheme.gold)
                        .scaleEffect(0.7)
                }
            }

            if viewModel.isLoadingBoxscore && viewModel.teamBoxscores.isEmpty {
                statsLoadingPlaceholder
            } else if viewModel.teamBoxscores.count >= 2 {
                let away = viewModel.teamBoxscores[0]
                let home = viewModel.teamBoxscores[1]

                VStack(spacing: 0) {
                    HStack {
                        Text(away.teamName)
                            .font(.caption)
                            .fontWeight(.bold)
                            .foregroundStyle(legibleColor(away.teamColor))
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text("STAT")
                            .font(.caption2)
                            .fontWeight(.heavy)
                            .foregroundStyle(.white.opacity(0.4))
                            .frame(width: 50)
                        Text(home.teamName)
                            .font(.caption)
                            .fontWeight(.bold)
                            .foregroundStyle(legibleColor(home.teamColor))
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(FOATheme.surfaceBackground)

                    teamStatRow(awayValue: "\(away.totalGoals)", label: "Goals", homeValue: "\(home.totalGoals)", awayColor: away.teamColor, homeColor: home.teamColor, awayWins: away.totalGoals > home.totalGoals, homeWins: home.totalGoals > away.totalGoals)
                    teamStatRow(awayValue: "\(away.totalAssists)", label: "Assists", homeValue: "\(home.totalAssists)", awayColor: away.teamColor, homeColor: home.teamColor, awayWins: away.totalAssists > home.totalAssists, homeWins: home.totalAssists > away.totalAssists)
                    if away.totalShots > 0 || home.totalShots > 0 {
                        teamStatRow(awayValue: "\(away.totalShots)", label: "Shots", homeValue: "\(home.totalShots)", awayColor: away.teamColor, homeColor: home.teamColor, awayWins: away.totalShots > home.totalShots, homeWins: home.totalShots > away.totalShots)
                    }
                    if away.totalSOG > 0 || home.totalSOG > 0 {
                        teamStatRow(awayValue: "\(away.totalSOG)", label: "SOG", homeValue: "\(home.totalSOG)", awayColor: away.teamColor, homeColor: home.teamColor, awayWins: away.totalSOG > home.totalSOG, homeWins: home.totalSOG > away.totalSOG)
                    }
                    if away.totalSaves > 0 || home.totalSaves > 0 {
                        teamStatRow(awayValue: "\(away.totalSaves)", label: "Saves", homeValue: "\(home.totalSaves)", awayColor: away.teamColor, homeColor: home.teamColor, awayWins: away.totalSaves > home.totalSaves, homeWins: home.totalSaves > away.totalSaves)
                    }
                    teamStatRow(awayValue: "\(away.totalGroundBalls)", label: "GB", homeValue: "\(home.totalGroundBalls)", awayColor: away.teamColor, homeColor: home.teamColor, awayWins: away.totalGroundBalls > home.totalGroundBalls, homeWins: home.totalGroundBalls > away.totalGroundBalls)
                    teamStatRow(awayValue: "\(away.totalTurnovers)", label: "TO", homeValue: "\(home.totalTurnovers)", awayColor: away.teamColor, homeColor: home.teamColor, awayWins: away.totalTurnovers < home.totalTurnovers, homeWins: home.totalTurnovers < away.totalTurnovers)
                    teamStatRow(awayValue: "\(away.totalCausedTurnovers)", label: "CT", homeValue: "\(home.totalCausedTurnovers)", awayColor: away.teamColor, homeColor: home.teamColor, awayWins: away.totalCausedTurnovers > home.totalCausedTurnovers, homeWins: home.totalCausedTurnovers > away.totalCausedTurnovers)

                    let awayFOW = away.totalFaceoffsWon
                    let homeFOW = home.totalFaceoffsWon
                    if awayFOW + homeFOW > 0 {
                        let awayFOTotal = awayFOW + away.totalFaceoffsLost
                        let homeFOTotal = homeFOW + home.totalFaceoffsLost
                        let awayPct = awayFOTotal > 0 ? String(format: "%.0f%%", Double(awayFOW) / Double(awayFOTotal) * 100) : "-"
                        let homePct = homeFOTotal > 0 ? String(format: "%.0f%%", Double(homeFOW) / Double(homeFOTotal) * 100) : "-"
                        teamStatRow(awayValue: "\(awayFOW)/\(awayFOTotal)", label: "FO", homeValue: "\(homeFOW)/\(homeFOTotal)", awayColor: away.teamColor, homeColor: home.teamColor, awayWins: awayFOW > homeFOW, homeWins: homeFOW > awayFOW)
                        teamStatRow(awayValue: awayPct, label: "FO%", homeValue: homePct, awayColor: away.teamColor, homeColor: home.teamColor, awayWins: awayFOW > homeFOW, homeWins: homeFOW > awayFOW)
                    }
                }
                .clipShape(.rect(cornerRadius: 12))
            } else if !viewModel.isLoadingBoxscore {
                VStack(spacing: 8) {
                    Image(systemName: "chart.bar.xaxis")
                        .font(.title2)
                        .foregroundStyle(.white.opacity(0.3))
                    Text("Team stats not yet available")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.4))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
                .background(FOATheme.cardBackground)
                .clipShape(.rect(cornerRadius: 12))
            }
        }
    }

    private var goalieStatsSection: some View {
        Group {
            if viewModel.teamBoxscores.contains(where: { !$0.goalies.isEmpty }) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Image(systemName: "shield.lefthalf.filled")
                            .foregroundStyle(FOATheme.gold)
                        Text("Goalies")
                            .font(.headline)
                            .fontWeight(.bold)
                            .foregroundStyle(.white)
                    }

                    VStack(spacing: 0) {
                        HStack {
                            Text("GOALIE")
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text("SV")
                                .frame(width: 36)
                            Text("GA")
                                .frame(width: 36)
                            Text("SV%")
                                .frame(width: 50)
                        }
                        .font(.caption2)
                        .fontWeight(.bold)
                        .foregroundStyle(.white.opacity(0.4))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(FOATheme.surfaceBackground)

                        ForEach(viewModel.teamBoxscores) { team in
                            ForEach(team.goalies) { goalie in
                                HStack {
                                    HStack(spacing: 8) {
                                        RoundedRectangle(cornerRadius: 3)
                                            .fill(legibleColor(team.teamColor))
                                            .frame(width: 4, height: 28)
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(goalie.displayName)
                                                .font(.caption)
                                                .fontWeight(.medium)
                                                .foregroundStyle(.white)
                                                .lineLimit(1)
                                            Text("#\(goalie.number) · \(team.teamName)")
                                                .font(.system(size: 9))
                                                .foregroundStyle(.white.opacity(0.35))
                                        }
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)

                                    Text("\(goalie.saves)")
                                        .font(.subheadline.monospacedDigit().bold())
                                        .foregroundStyle(.green.opacity(0.9))
                                        .frame(width: 36)
                                    Text("\(goalie.goalsAllowed)")
                                        .font(.subheadline.monospacedDigit())
                                        .foregroundStyle(.orange.opacity(0.8))
                                        .frame(width: 36)
                                    Text(goalie.savePercentage)
                                        .font(.subheadline.monospacedDigit().bold())
                                        .foregroundStyle(FOATheme.gold)
                                        .frame(width: 50)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(legibleColor(team.teamColor).opacity(0.06))
                                .background(FOATheme.cardBackground)
                            }
                        }
                    }
                    .clipShape(.rect(cornerRadius: 12))
                }
            }
        }
    }

    private func teamStatRow(awayValue: String, label: String, homeValue: String, awayColor: Color, homeColor: Color, awayWins: Bool, homeWins: Bool) -> some View {
        HStack {
            Text(awayValue)
                .font(.subheadline.monospacedDigit())
                .fontWeight(awayWins ? .bold : .medium)
                .foregroundStyle(awayWins ? legibleColor(awayColor) : .white.opacity(0.6))
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(label)
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundStyle(.white.opacity(0.4))
                .frame(width: 50)
            Text(homeValue)
                .font(.subheadline.monospacedDigit())
                .fontWeight(homeWins ? .bold : .medium)
                .foregroundStyle(homeWins ? legibleColor(homeColor) : .white.opacity(0.6))
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(FOATheme.cardBackground)
    }

    @State private var collapsedTeamBoxscores: Set<String> = []

    private var playerBoxscoreSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "person.3.fill")
                    .foregroundStyle(FOATheme.gold)
                Text("Live Box Score")
                    .font(.headline)
                    .fontWeight(.bold)
                    .foregroundStyle(.white)
                Spacer()
                if viewModel.isLoadingBoxscore {
                    ProgressView()
                        .tint(FOATheme.gold)
                        .scaleEffect(0.7)
                }
            }

            if viewModel.isLoadingBoxscore && viewModel.teamBoxscores.isEmpty {
                statsLoadingPlaceholder
            } else if viewModel.teamBoxscores.isEmpty && !viewModel.isLoadingBoxscore {
                VStack(spacing: 8) {
                    Image(systemName: "person.3")
                        .font(.title2)
                        .foregroundStyle(.white.opacity(0.3))
                    Text("Player stats not yet available")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.4))
                    Text("Stats appear once the game begins")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.25))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
                .background(FOATheme.cardBackground)
                .clipShape(.rect(cornerRadius: 12))
            } else {
                ForEach(viewModel.teamBoxscores) { team in
                    teamPlayerSection(team)
                }
            }
        }
    }

    private func teamPlayerSection(_ team: TeamBoxscoreDisplay) -> some View {
        let expanded = !collapsedTeamBoxscores.contains(team.id)
        return VStack(spacing: 0) {
            Button {
                withAnimation(.spring(duration: 0.3)) {
                    if collapsedTeamBoxscores.contains(team.id) {
                        collapsedTeamBoxscores.remove(team.id)
                    } else {
                        collapsedTeamBoxscores.insert(team.id)
                    }
                }
            } label: {
                HStack {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(legibleColor(team.teamColor))
                        .frame(width: 4, height: 20)
                    Text(team.teamName)
                        .font(.subheadline)
                        .fontWeight(.bold)
                        .foregroundStyle(legibleColor(team.teamColor))
                    Spacer()
                    Text("\(team.totalGoals)G  \(team.totalAssists)A  \(team.totalPoints)P")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.white.opacity(0.5))
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .rotationEffect(.degrees(expanded ? 0 : -90))
                }
                .padding(12)
                .background(FOATheme.surfaceBackground)
            }

            if expanded {
                VStack(spacing: 0) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        VStack(spacing: 0) {
                            HStack(spacing: 0) {
                                Text("PLAYER")
                                    .frame(width: 110, alignment: .leading)
                                Text("G")
                                    .frame(width: 26)
                                Text("A")
                                    .frame(width: 26)
                                Text("Pts")
                                    .frame(width: 28)
                                Text("Sh")
                                    .frame(width: 28)
                                Text("SOG")
                                    .frame(width: 32)
                                Text("GB")
                                    .frame(width: 28)
                                Text("TO")
                                    .frame(width: 28)
                                Text("CT")
                                    .frame(width: 28)
                            }
                            .font(.caption2)
                            .fontWeight(.bold)
                            .foregroundStyle(.white.opacity(0.4))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(FOATheme.cardBackground.opacity(0.8))

                            ForEach(team.players) { player in
                                HStack(spacing: 0) {
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(player.displayName)
                                            .font(.caption)
                                            .fontWeight(.medium)
                                            .foregroundStyle(.white)
                                            .lineLimit(1)
                                        HStack(spacing: 3) {
                                            Text("#\(player.number)")
                                            if !player.position.isEmpty {
                                                Text("·")
                                                Text(player.position)
                                            }
                                        }
                                        .font(.system(size: 9))
                                        .foregroundStyle(.white.opacity(0.35))
                                    }
                                    .frame(width: 110, alignment: .leading)

                                    Text("\(player.goals)")
                                        .frame(width: 26)
                                        .foregroundStyle(player.goals > 0 ? .green : .white.opacity(0.4))
                                    Text("\(player.assists)")
                                        .frame(width: 26)
                                        .foregroundStyle(player.assists > 0 ? FOATheme.gold : .white.opacity(0.4))
                                    Text("\(player.points)")
                                        .frame(width: 28)
                                        .fontWeight(player.points > 0 ? .bold : .regular)
                                        .foregroundStyle(player.points > 0 ? .white : .white.opacity(0.4))
                                    Text("\(player.shots)")
                                        .frame(width: 28)
                                        .foregroundStyle(player.shots > 0 ? .cyan.opacity(0.8) : .white.opacity(0.4))
                                    Text("\(player.shotsOnGoal)")
                                        .frame(width: 32)
                                        .foregroundStyle(player.shotsOnGoal > 0 ? .cyan.opacity(0.6) : .white.opacity(0.4))
                                    Text("\(player.groundBalls)")
                                        .frame(width: 28)
                                        .foregroundStyle(player.groundBalls > 0 ? .white.opacity(0.7) : .white.opacity(0.4))
                                    Text("\(player.turnovers)")
                                        .frame(width: 28)
                                        .foregroundStyle(player.turnovers > 0 ? .orange.opacity(0.7) : .white.opacity(0.4))
                                    Text("\(player.causedTurnovers)")
                                        .frame(width: 28)
                                        .foregroundStyle(player.causedTurnovers > 0 ? .white.opacity(0.7) : .white.opacity(0.4))
                                }
                                .font(.caption.monospacedDigit())
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(FOATheme.cardBackground)
                            }
                        }
                    }
                    .contentMargins(.horizontal, 0)
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .clipShape(.rect(cornerRadius: 12))
    }

    private var statsLoadingPlaceholder: some View {
        VStack(spacing: 8) {
            ForEach(0..<4, id: \.self) { _ in
                HStack {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(.white.opacity(0.06))
                        .frame(height: 14)
                        .frame(maxWidth: .infinity)
                    RoundedRectangle(cornerRadius: 4)
                        .fill(.white.opacity(0.04))
                        .frame(width: 40, height: 14)
                    RoundedRectangle(cornerRadius: 4)
                        .fill(.white.opacity(0.04))
                        .frame(width: 40, height: 14)
                }
            }
        }
        .padding(16)
        .background(FOATheme.cardBackground)
        .clipShape(.rect(cornerRadius: 12))
        .shimmering()
    }

    private func legibleColor(_ color: Color) -> Color {
        let uiColor = UIColor(color)
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        uiColor.getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        if b < 0.45 {
            let newBrightness = max(b + 0.55, 0.7)
            let newSaturation = min(s * 1.3, 1.0)
            return Color(UIColor(hue: h, saturation: newSaturation, brightness: newBrightness, alpha: a))
        }
        return color
    }

    private var loadingState: some View {
        VStack(spacing: 16) {
            ProgressView()
                .tint(FOATheme.gold)
                .scaleEffect(1.2)
            Text("Loading scores...")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.5))
        }
    }

    private var recentResultsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "clock.arrow.circlepath")
                    .foregroundStyle(FOATheme.gold)
                Text("Recent Results")
                    .font(.headline)
                    .fontWeight(.bold)
                    .foregroundStyle(.white)
                Spacer()
                if viewModel.isLoadingRecent {
                    ProgressView()
                        .tint(FOATheme.gold)
                        .scaleEffect(0.7)
                }
            }
            .padding(.top, 8)

            ForEach(viewModel.recentResults) { game in
                Button {
                    withAnimation(.spring(duration: 0.3)) {
                        viewModel.selectGame(game)
                    }
                } label: {
                    MatchupCard(game: game)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var noGamesState: some View {
        VStack(spacing: 12) {
            Image(systemName: "sportscourt")
                .font(.title)
                .foregroundStyle(FOATheme.gold.opacity(0.4))
            Text("No games today")
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundStyle(.white.opacity(0.6))
            Text("Great opportunity to prepare")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.35))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 48)
    }

    private func errorState(_ message: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "wifi.exclamationmark")
                .font(.largeTitle)
                .foregroundStyle(.white.opacity(0.3))
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.5))
                .multilineTextAlignment(.center)
            Button("Try Again") {
                Task { await viewModel.loadMatchups() }
            }
            .font(.subheadline.bold())
            .foregroundStyle(.black)
            .padding(.horizontal, 24)
            .padding(.vertical, 10)
            .background(FOATheme.gold)
            .clipShape(.capsule)
        }
        .padding()
    }
}

struct GameAlertButton: View {
    let isFollowing: Bool
    let action: () -> Void

    var body: some View {
        Button {
            action()
        } label: {
            Image(systemName: isFollowing ? "bell.fill" : "bell")
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundStyle(isFollowing ? .black : .white.opacity(0.5))
                .frame(width: 28, height: 28)
                .background(isFollowing ? FOATheme.gold : .white.opacity(0.1))
                .clipShape(.circle)
        }
        .sensoryFeedback(.impact(flexibility: .soft), trigger: isFollowing)
    }
}

struct MatchupCard: View {
    let game: GameMatchup
    var expanded: Bool = false
    var isFollowing: Bool = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                teamSide(
                    name: game.awayTeam,
                    score: game.awayScore,
                    color: game.awayColor,
                    record: game.awayRecord,
                    rank: game.awayRank,
                    conference: game.awayConference,
                    isWinner: game.isFinal && !game.awayScore.isEmpty && !game.homeScore.isEmpty &&
                        (Int(game.awayScore) ?? 0) > (Int(game.homeScore) ?? 0),
                    alignment: .leading
                )

                VStack(spacing: 4) {
                    if game.isLive {
                        liveBadge
                    }

                    if !game.awayScore.isEmpty && !game.homeScore.isEmpty {
                        HStack(spacing: 8) {
                            Text(game.awayScore)
                                .font(.title.bold())
                                .foregroundStyle(.white)
                            Text("-")
                                .font(.title2)
                                .foregroundStyle(.white.opacity(0.3))
                            Text(game.homeScore)
                                .font(.title.bold())
                                .foregroundStyle(.white)
                        }
                    } else {
                        Text("VS")
                            .font(.caption)
                            .fontWeight(.heavy)
                            .foregroundStyle(.white.opacity(0.3))
                    }

                    Text(game.statusText)
                        .font(.caption2)
                        .fontWeight(.semibold)
                        .foregroundStyle(game.isLive ? .green : .white.opacity(0.4))

                    if game.totalFaceoffs > 0 {
                        foBar
                    } else if game.isLive {
                        foPendingBar(text: "FO data updating...")
                    } else if game.isFinal {
                        foPendingBar(text: "Stats pending...")
                    }
                }
                .frame(width: 100)

                teamSide(
                    name: game.homeTeam,
                    score: game.homeScore,
                    color: game.homeColor,
                    record: game.homeRecord,
                    rank: game.homeRank,
                    conference: game.homeConference,
                    isWinner: game.isFinal && !game.awayScore.isEmpty && !game.homeScore.isEmpty &&
                        (Int(game.homeScore) ?? 0) > (Int(game.awayScore) ?? 0),
                    alignment: .trailing
                )
            }
            .padding(.vertical, 16)
            .padding(.horizontal, 12)
        }
        .background(
            HStack(spacing: 0) {
                game.awayColor.opacity(0.15)
                game.homeColor.opacity(0.15)
            }
        )
        .background(FOATheme.cardBackground)
        .clipShape(.rect(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(
                    isFollowing ? FOATheme.gold.opacity(0.4) : (game.isLive ? .green.opacity(0.4) : .white.opacity(0.06)),
                    lineWidth: (game.isLive || isFollowing) ? 1.5 : 0.5
                )
        )
    }

    private func teamSide(
        name: String,
        score: String,
        color: Color,
        record: String,
        rank: String,
        conference: String,
        isWinner: Bool,
        alignment: HorizontalAlignment
    ) -> some View {
        VStack(alignment: alignment, spacing: 4) {
            HStack(spacing: 4) {
                Circle()
                    .fill(color)
                    .frame(width: 10, height: 10)
                if !rank.isEmpty {
                    Text("#\(rank)")
                        .font(.caption2)
                        .fontWeight(.bold)
                        .foregroundStyle(FOATheme.gold)
                }
            }

            Text(name)
                .font(.subheadline)
                .fontWeight(isWinner ? .bold : .semibold)
                .foregroundStyle(isWinner ? .white : .white.opacity(0.8))
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            if !record.isEmpty {
                Text(record)
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.35))
            }

            if expanded, !conference.isEmpty {
                Text(conference)
                    .font(.system(size: 9))
                    .fontWeight(.medium)
                    .foregroundStyle(.white.opacity(0.25))
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var liveBadge: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(.green)
                .frame(width: 5, height: 5)
            Text("LIVE")
                .font(.system(size: 9, weight: .heavy))
                .foregroundStyle(.green)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(.green.opacity(0.15))
        .clipShape(.capsule)
    }

    private func foPendingBar(text: String) -> some View {
        VStack(spacing: 3) {
            Text("FO")
                .font(.system(size: 8, weight: .heavy))
                .foregroundStyle(.white.opacity(0.3))
            Text(text)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(.white.opacity(0.35))
        }
        .padding(.top, 2)
    }

    private var foBar: some View {
        VStack(spacing: 3) {
            Text("FO")
                .font(.system(size: 8, weight: .heavy))
                .foregroundStyle(.white.opacity(0.3))

            HStack(spacing: 4) {
                Text(game.awayFOPercent)
                    .font(.system(size: 10, weight: .bold).monospacedDigit())
                    .foregroundStyle(game.awayFaceoffsWon >= game.homeFaceoffsWon ? FOATheme.gold : .white.opacity(0.5))
                    .frame(width: 30)

                GeometryReader { geo in
                    let total = max(game.totalFaceoffs, 1)
                    let awayWidth = geo.size.width * CGFloat(game.awayFaceoffsWon) / CGFloat(total)
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(.white.opacity(0.1))
                        Capsule()
                            .fill(game.awayColor.opacity(0.7))
                            .frame(width: awayWidth)
                    }
                }
                .frame(height: 4)

                Text(game.homeFOPercent)
                    .font(.system(size: 10, weight: .bold).monospacedDigit())
                    .foregroundStyle(game.homeFaceoffsWon >= game.awayFaceoffsWon ? FOATheme.gold : .white.opacity(0.5))
                    .frame(width: 30)
            }
        }
        .padding(.top, 2)
    }
}

struct FaceoffPlayerRow: View {
    let player: FaceoffPlayer

    private var totalFaceoffs: Int {
        player.faceoffsWon + player.faceoffsLost
    }

    private var legibleColor: Color {
        let uiColor = UIColor(player.teamColor)
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        uiColor.getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        if b < 0.45 {
            let newBrightness = max(b + 0.55, 0.7)
            let newSaturation = min(s * 1.3, 1.0)
            return Color(UIColor(hue: h, saturation: newSaturation, brightness: newBrightness, alpha: a))
        }
        return player.teamColor
    }

    private var foPercentText: String {
        guard totalFaceoffs > 0 else { return "-" }
        return String(format: "%.0f%%", player.faceoffPercentage)
    }

    private var foPercentColor: Color {
        let pct = player.faceoffPercentage
        if pct >= 60 { return .green }
        if pct >= 50 { return FOATheme.gold }
        if pct > 0 { return .orange }
        return .white.opacity(0.5)
    }

    var body: some View {
        HStack {
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 3)
                    .fill(legibleColor)
                    .frame(width: 4, height: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(player.name)
                        .font(.subheadline)
                        .fontWeight(.bold)
                        .foregroundStyle(legibleColor)
                        .lineLimit(1)
                    HStack(spacing: 4) {
                        Text("#\(player.number)")
                            .font(.caption2)
                            .fontWeight(.semibold)
                            .foregroundStyle(legibleColor.opacity(0.8))
                        Text("·")
                            .foregroundStyle(.white.opacity(0.2))
                        Text(player.teamName)
                            .font(.caption2)
                            .foregroundStyle(legibleColor.opacity(0.7))
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text("\(totalFaceoffs)")
                .font(.subheadline.monospacedDigit())
                .fontWeight(.medium)
                .foregroundStyle(legibleColor.opacity(0.8))
                .frame(width: 36)

            Text("\(player.faceoffsWon)")
                .font(.subheadline.monospacedDigit().bold())
                .foregroundStyle(.green.opacity(0.9))
                .frame(width: 38)

            Text(foPercentText)
                .font(.subheadline.monospacedDigit().bold())
                .foregroundStyle(foPercentColor)
                .frame(width: 46)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(legibleColor.opacity(0.08))
        .background(FOATheme.cardBackground)
    }
}

struct NotificationTipSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 20) {
            ZStack {
                Circle()
                    .fill(FOATheme.gold.opacity(0.15))
                    .frame(width: 72, height: 72)
                Image(systemName: "bell.badge.fill")
                    .font(.system(size: 32))
                    .foregroundStyle(FOATheme.gold)
                    .symbolEffect(.bounce, options: .repeating.speed(0.5))
            }
            .padding(.top, 8)

            Text("Stay in the Game")
                .font(.title3)
                .fontWeight(.bold)
                .foregroundStyle(.white)

            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    Image(systemName: "clock.fill")
                        .font(.body)
                        .foregroundStyle(FOATheme.gold)
                        .frame(width: 24)
                    Text("Score updates every quarter")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.85))
                }
                HStack(spacing: 10) {
                    Image(systemName: "target")
                        .font(.body)
                        .foregroundStyle(FOATheme.gold)
                        .frame(width: 24)
                    Text("Goal-by-goal alerts in the last 5 min")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.85))
                }
                HStack(spacing: 10) {
                    Image(systemName: "flag.checkered")
                        .font(.body)
                        .foregroundStyle(FOATheme.gold)
                        .frame(width: 24)
                    Text("Final score notifications")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.85))
                }
            }
            .padding(.horizontal, 4)

            Text("Tap the bell icon on any game to turn on alerts.")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.45))
                .multilineTextAlignment(.center)

            Button {
                dismiss()
            } label: {
                Text("Got It")
                    .font(.subheadline)
                    .fontWeight(.bold)
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(FOATheme.gold)
                    .clipShape(.capsule)
            }
            .padding(.horizontal, 20)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 16)
    }
}
