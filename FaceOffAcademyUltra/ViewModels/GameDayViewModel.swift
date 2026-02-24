import SwiftUI

@Observable
@MainActor
class GameDayViewModel {
    var matchups: [GameMatchup] = []
    var recentResults: [GameMatchup] = []
    var selectedGame: GameMatchup?
    var faceoffPlayers: [FaceoffPlayer] = []
    var isLoading: Bool = false
    var isLoadingFaceoff: Bool = false
    var isLoadingRecent: Bool = false
    var errorMessage: String?
    var lastUpdated: Date?
    var selectedDate: Date = Date()
    var selectedDivision: NCAADivision = .d1

    private let service = GameDayService()
    private let espnService = ESPNScoreService()
    private var refreshTask: Task<Void, Never>?
    private var matchupCache: [String: [GameMatchup]] = [:]

    private func cacheKey(for date: Date, division: NCAADivision) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return "\(formatter.string(from: date))-\(division.rawValue)"
    }

    var isToday: Bool {
        Calendar.current.isDateInToday(selectedDate)
    }

    var seasonStartDate: Date {
        let year = Calendar.current.component(.year, from: Date())
        var components = DateComponents()
        components.year = year
        components.month = 2
        components.day = 1
        return Calendar.current.date(from: components) ?? Date()
    }

    var hasLiveOrFinalGames: Bool {
        matchups.contains { $0.isLive || $0.isFinal }
    }

    var canGoForward: Bool {
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: selectedDate) ?? selectedDate
        return tomorrow <= Calendar.current.startOfDay(for: Date()).addingTimeInterval(86400)
    }

    var canGoBack: Bool {
        selectedDate > seasonStartDate
    }

    func goToPreviousDay() {
        guard canGoBack else { return }
        if let newDate = Calendar.current.date(byAdding: .day, value: -1, to: selectedDate) {
            selectedDate = newDate
            clearAndReload()
        }
    }

    func goToNextDay() {
        guard canGoForward else { return }
        if let newDate = Calendar.current.date(byAdding: .day, value: 1, to: selectedDate) {
            selectedDate = newDate
            clearAndReload()
        }
    }

    func goToDate(_ date: Date) {
        selectedDate = date
        clearAndReload()
    }

    private func clearAndReload() {
        selectedGame = nil
        faceoffPlayers = []
        matchups = []
        recentResults = []
        errorMessage = nil
        Task { await loadMatchups() }
    }

    func startAutoRefresh() {
        refreshTask?.cancel()
        refreshTask = Task {
            await loadMatchups()
            if isToday && !hasLiveOrFinalGames {
                await loadRecentResults()
            }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                if !Task.isCancelled && isToday {
                    await loadMatchups()
                    if let game = selectedGame {
                        await loadFaceoffPlayers(for: game)
                    }
                }
            }
        }
    }

    func stopAutoRefresh() {
        refreshTask?.cancel()
        refreshTask = nil
    }

    func loadMatchups() async {
        if matchups.isEmpty { isLoading = true }
        errorMessage = nil

        let key = cacheKey(for: selectedDate, division: selectedDivision)

        if !isToday, let cached = matchupCache[key] {
            matchups = cached
            lastUpdated = Date()
            isLoading = false
            return
        }

        do {
            let dateToFetch = isToday ? nil : selectedDate
            let results = try await fetchMergedMatchups(for: dateToFetch)
            matchups = results
            lastUpdated = Date()
            isLoading = false

            if !isToday {
                matchupCache[key] = matchups
            }
        } catch {
            if matchups.isEmpty {
                errorMessage = "Unable to load scores. Check your connection and try again."
            }
            isLoading = false
        }
    }

    func loadFaceoffPlayers(for game: GameMatchup) async {
        isLoadingFaceoff = true
        faceoffPlayers = await service.fetchFaceoffPlayers(gameID: game.id, teams: nil)
        isLoadingFaceoff = false
    }

    func selectGame(_ game: GameMatchup) {
        selectedGame = game
        Task {
            await loadFaceoffPlayers(for: game)
        }
    }

    func clearSelection() {
        selectedGame = nil
        faceoffPlayers = []
    }

    func loadRecentResults() async {
        isLoadingRecent = true
        var results: [GameMatchup] = []
        let calendar = Calendar.current

        for dayOffset in 1...3 {
            guard let pastDate = calendar.date(byAdding: .day, value: -dayOffset, to: Date()) else { continue }
            do {
                let games = try await service.fetchMatchups(for: pastDate, division: selectedDivision, includeFaceoffs: false)
                let finalGames = games.filter { $0.isFinal }
                results.append(contentsOf: finalGames)
            } catch {
                continue
            }
            if results.count >= 10 { break }
        }

        recentResults = Array(results.prefix(10))
        isLoadingRecent = false
    }

    func switchDivision(to division: NCAADivision) {
        guard division != selectedDivision else { return }
        selectedDivision = division
        clearSelection()
        matchups = []
        Task { await loadMatchups() }
    }

    private func fetchMergedMatchups(for date: Date?) async throws -> [GameMatchup] {
        if selectedDivision != .d1 {
            let results = try await service.fetchMatchups(for: date, division: selectedDivision, includeFaceoffs: false)
            return await fetchInlineFaceoffStats(for: results)
        }

        async let espnTask = espnService.fetchScoreboard(for: date)
        async let ncaaTask: [GameMatchup]? = try? await service.fetchMatchups(for: date, division: selectedDivision, includeFaceoffs: false)

        var espnGames: [GameMatchup]
        do {
            espnGames = try await espnTask
        } catch {
            let ncaaResult = await ncaaTask
            if let ncaaResult, !ncaaResult.isEmpty {
                return await fetchInlineFaceoffStats(for: ncaaResult)
            }
            throw error
        }

        let ncaaGames = await ncaaTask ?? []

        var ncaaIdByTeams: [String: String] = [:]
        for g in ncaaGames {
            let key = teamPairKey(g.homeTeam, g.awayTeam)
            ncaaIdByTeams[key] = g.id
        }

        var merged: [GameMatchup] = []
        var usedESPNIds: Set<String> = []

        for ncaaGame in ncaaGames {
            if let espnMatch = findESPNMatch(for: ncaaGame, in: espnGames) {
                usedESPNIds.insert(espnMatch.id)
                merged.append(GameMatchup(
                    id: ncaaGame.id,
                    homeTeam: ncaaGame.homeTeam,
                    awayTeam: ncaaGame.awayTeam,
                    homeScore: espnMatch.homeScore.isEmpty ? ncaaGame.homeScore : espnMatch.homeScore,
                    awayScore: espnMatch.awayScore.isEmpty ? ncaaGame.awayScore : espnMatch.awayScore,
                    homeColor: ncaaGame.homeColor,
                    awayColor: ncaaGame.awayColor,
                    homeRecord: ncaaGame.homeRecord.isEmpty ? espnMatch.homeRecord : ncaaGame.homeRecord,
                    awayRecord: ncaaGame.awayRecord.isEmpty ? espnMatch.awayRecord : ncaaGame.awayRecord,
                    homeRank: ncaaGame.homeRank.isEmpty ? espnMatch.homeRank : ncaaGame.homeRank,
                    awayRank: ncaaGame.awayRank.isEmpty ? espnMatch.awayRank : ncaaGame.awayRank,
                    gameState: bestGameState(ncaa: ncaaGame.gameState, espn: espnMatch.gameState),
                    startTime: ncaaGame.startTime,
                    currentPeriod: espnMatch.currentPeriod.isEmpty ? ncaaGame.currentPeriod : espnMatch.currentPeriod,
                    contestClock: espnMatch.contestClock.isEmpty ? ncaaGame.contestClock : espnMatch.contestClock,
                    finalMessage: espnMatch.finalMessage.isEmpty ? ncaaGame.finalMessage : espnMatch.finalMessage,
                    homeConference: ncaaGame.homeConference,
                    awayConference: ncaaGame.awayConference,
                    homeFaceoffsWon: ncaaGame.homeFaceoffsWon,
                    awayFaceoffsWon: ncaaGame.awayFaceoffsWon,
                    totalFaceoffs: ncaaGame.totalFaceoffs
                ))
            } else {
                merged.append(ncaaGame)
            }
        }

        for espnGame in espnGames where !usedESPNIds.contains(espnGame.id) {
            let alreadyInMerged = merged.contains { matchTeamNames($0, espnGame) }
            if !alreadyInMerged {
                let pairKey = teamPairKey(espnGame.homeTeam, espnGame.awayTeam)
                if let ncaaId = ncaaIdByTeams[pairKey] {
                    merged.append(GameMatchup(
                        id: ncaaId,
                        homeTeam: espnGame.homeTeam,
                        awayTeam: espnGame.awayTeam,
                        homeScore: espnGame.homeScore,
                        awayScore: espnGame.awayScore,
                        homeColor: espnGame.homeColor,
                        awayColor: espnGame.awayColor,
                        homeRecord: espnGame.homeRecord,
                        awayRecord: espnGame.awayRecord,
                        homeRank: espnGame.homeRank,
                        awayRank: espnGame.awayRank,
                        gameState: espnGame.gameState,
                        startTime: espnGame.startTime,
                        currentPeriod: espnGame.currentPeriod,
                        contestClock: espnGame.contestClock,
                        finalMessage: espnGame.finalMessage,
                        homeConference: espnGame.homeConference,
                        awayConference: espnGame.awayConference,
                        homeFaceoffsWon: 0,
                        awayFaceoffsWon: 0,
                        totalFaceoffs: 0
                    ))
                } else {
                    merged.append(espnGame)
                }
            }
        }

        var results: [GameMatchup]
        if merged.isEmpty && !espnGames.isEmpty {
            results = espnGames
        } else {
            results = merged
        }

        results = await fetchInlineFaceoffStats(for: results)

        return results.sorted { lhs, rhs in
            let order: [String: Int] = ["live": 0, "final": 1, "pre": 2]
            let lOrder = order[lhs.gameState] ?? 3
            let rOrder = order[rhs.gameState] ?? 3
            if lOrder != rOrder { return lOrder < rOrder }
            return lhs.startTime < rhs.startTime
        }
    }

    private func fetchInlineFaceoffStats(for games: [GameMatchup]) async -> [GameMatchup] {
        let activeGames = games.filter { $0.gameState == "live" || $0.gameState == "final" }
        guard !activeGames.isEmpty else { return games }

        let updated = await withTaskGroup(of: GameMatchup.self) { group in
            for game in activeGames {
                group.addTask {
                    await self.service.fetchFaceoffStatsForMatchup(game)
                }
            }
            var results: [GameMatchup] = []
            for await result in group {
                results.append(result)
            }
            return results
        }

        var mutable = games
        for updatedGame in updated {
            if let idx = mutable.firstIndex(where: { $0.id == updatedGame.id }) {
                mutable[idx] = updatedGame
            }
        }
        return mutable
    }

    private func teamPairKey(_ team1: String, _ team2: String) -> String {
        let a = normalizeTeam(team1)
        let b = normalizeTeam(team2)
        return [a, b].sorted().joined(separator: "-")
    }

    private func findESPNMatch(for ncaaGame: GameMatchup, in espnGames: [GameMatchup]) -> GameMatchup? {
        espnGames.first { matchTeamNames($0, ncaaGame) }
    }

    private func matchTeamNames(_ a: GameMatchup, _ b: GameMatchup) -> Bool {
        let aHome = normalizeTeam(a.homeTeam)
        let bHome = normalizeTeam(b.homeTeam)
        let aAway = normalizeTeam(a.awayTeam)
        let bAway = normalizeTeam(b.awayTeam)
        return (aHome == bHome && aAway == bAway) ||
               (aHome == bAway && aAway == bHome)
    }

    private func normalizeTeam(_ name: String) -> String {
        var result = name.lowercased()
            .replacingOccurrences(of: "st.", with: "saint")
            .replacingOccurrences(of: "st ", with: "saint ")
            .trimmingCharacters(in: .whitespaces)

        let aliases: [String: String] = [
            "liu": "long island",
            "long island university": "long island",
            "long island universi": "long island",
            "umass": "massachusetts",
            "uconn": "connecticut",
            "umbc": "maryland-baltimore county",
            "unc": "north carolina",
            "ole miss": "mississippi",
            "pitt": "pittsburgh",
            "uva": "virginia",
            "osu": "ohio saint",
            "bu": "boston university",
            "njit": "new jersey tech",
            "sju": "saint joseph's",
        ]

        if let alias = aliases[result] {
            return alias
        }
        for (key, value) in aliases {
            if result.hasPrefix(key) && result.count <= key.count + 2 {
                return value
            }
        }
        return result
    }

    private func bestGameState(ncaa: String, espn: String) -> String {
        let priority = ["live": 0, "final": 1, "pre": 2]
        let ncaaPri = priority[ncaa] ?? 3
        let espnPri = priority[espn] ?? 3
        return ncaaPri <= espnPri ? ncaa : espn
    }
}
