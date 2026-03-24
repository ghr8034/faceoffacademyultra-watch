import SwiftUI

struct GameDayView: View {
    @State private var viewModel = GameDayViewModel()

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
            .onAppear { viewModel.startAutoRefresh() }
            .onDisappear { viewModel.stopAutoRefresh() }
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
            MatchupCard(game: game)
                .onTapGesture {
                    if !game.isUpcoming {
                        withAnimation(.spring(duration: 0.3)) {
                            viewModel.selectGame(game)
                        }
                    }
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

            MatchupCard(game: game, expanded: true)

            if game.homeTeamStats != nil || game.awayTeamStats != nil {
                teamStatsSection(game)
            }

            faceoffSection
        }
    }

    private func teamStatsSection(_ game: GameMatchup) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "chart.bar.fill")
                    .foregroundStyle(FOATheme.gold)
                Text("Team Stats")
                    .font(.headline)
                    .fontWeight(.bold)
                    .foregroundStyle(.white)
            }

            VStack(spacing: 0) {
                HStack {
                    Text(game.awayTeam)
                        .frame(width: 60)
                    Spacer()
                    Text("STAT")
                    Spacer()
                    Text(game.homeTeam)
                        .frame(width: 60)
                }
                .font(.caption2)
                .fontWeight(.bold)
                .foregroundStyle(.white.opacity(0.4))
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(FOATheme.surfaceBackground)

                teamStatRow(
                    label: "Goals",
                    awayValue: game.awayTeamStats?.goals ?? "-",
                    homeValue: game.homeTeamStats?.goals ?? "-",
                    awayColor: game.awayColor,
                    homeColor: game.homeColor
                )
                teamStatRow(
                    label: "Assists",
                    awayValue: game.awayTeamStats?.assists ?? "-",
                    homeValue: game.homeTeamStats?.assists ?? "-",
                    awayColor: game.awayColor,
                    homeColor: game.homeColor
                )
                teamStatRow(
                    label: "GB",
                    awayValue: game.awayTeamStats?.groundBalls ?? "-",
                    homeValue: game.homeTeamStats?.groundBalls ?? "-",
                    awayColor: game.awayColor,
                    homeColor: game.homeColor
                )
                teamStatRow(
                    label: "TO",
                    awayValue: game.awayTeamStats?.turnovers ?? "-",
                    homeValue: game.homeTeamStats?.turnovers ?? "-",
                    awayColor: game.awayColor,
                    homeColor: game.homeColor
                )
                teamStatRow(
                    label: "CT",
                    awayValue: game.awayTeamStats?.causedTurnovers ?? "-",
                    homeValue: game.homeTeamStats?.causedTurnovers ?? "-",
                    awayColor: game.awayColor,
                    homeColor: game.homeColor
                )
                teamStatRow(
                    label: "FO Won",
                    awayValue: game.awayTeamStats?.faceoffsWon ?? "-",
                    homeValue: game.homeTeamStats?.faceoffsWon ?? "-",
                    awayColor: game.awayColor,
                    homeColor: game.homeColor
                )
            }
            .clipShape(.rect(cornerRadius: 12))
        }
    }

    private func teamStatRow(label: String, awayValue: String, homeValue: String, awayColor: Color, homeColor: Color) -> some View {
        let awayNum = Int(awayValue) ?? 0
        let homeNum = Int(homeValue) ?? 0
        let awayLeads = awayNum > homeNum
        let homeLeads = homeNum > awayNum

        return HStack {
            Text(awayValue)
                .font(.subheadline.monospacedDigit().bold())
                .foregroundStyle(awayLeads ? FOATheme.gold : .white.opacity(0.7))
                .frame(width: 60)

            Spacer()

            Text(label)
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundStyle(.white.opacity(0.5))

            Spacer()

            Text(homeValue)
                .font(.subheadline.monospacedDigit().bold())
                .foregroundStyle(homeLeads ? FOATheme.gold : .white.opacity(0.7))
                .frame(width: 60)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(FOATheme.cardBackground)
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
                }
            }

            if viewModel.faceoffPlayers.isEmpty && !viewModel.isLoadingFaceoff {
                VStack(spacing: 8) {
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

    private var noGamesState: some View {
        VStack(spacing: 12) {
            Image(systemName: "calendar.badge.exclamationmark")
                .font(.title)
                .foregroundStyle(.white.opacity(0.25))
            Text("No games scheduled")
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundStyle(.white.opacity(0.5))
            Text("Try a different date")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.3))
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

struct MatchupCard: View {
    let game: GameMatchup
    var expanded: Bool = false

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
                    game.isLive ? .green.opacity(0.4) : .white.opacity(0.06),
                    lineWidth: game.isLive ? 1.5 : 0.5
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
                        if let num = player.number {
                            Text("#\(num)")
                                .font(.caption2)
                                .fontWeight(.semibold)
                                .foregroundStyle(legibleColor.opacity(0.8))
                            Text("·")
                                .foregroundStyle(.white.opacity(0.2))
                        }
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
