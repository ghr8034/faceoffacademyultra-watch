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
    private var matchupCache: [String: (matchups: [GameMatchup], timestamp: Date)] = [:]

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
        components.month = 1
        components.day = 15
        return Calendar.current.date(from: components) ?? Date()
    }

    var hasLiveOrFinalGames: Bool {
        matchups.contains { $0.isLive || $0.isFinal }
    }

    var canGoForward: Bool {
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: selectedDate) ?? selectedDate
        return tomorrow <= Calendar.current.startOfDay(for: Date()).addingTimeInterval(86400 * 7)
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
                try? await Task.sleep(for: .seconds(30))
                if !Task.isCancelled {
                    if isToday {
                        matchupCache.removeAll()
                        await loadMatchups()
                        if let game = selectedGame {
                            await loadFaceoffPlayers(for: game)
                        }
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

        if let cached = matchupCache[key] {
            let cacheAge = Date().timeIntervalSince(cached.timestamp)
            let allFinal = cached.matchups.allSatisfy { $0.isFinal || $0.isUpcoming }
            if allFinal && cacheAge < 300 {
                matchups = cached.matchups
                lastUpdated = cached.timestamp
                isLoading = false
                return
            }
            if !isToday && cacheAge < 600 {
                matchups = cached.matchups
                lastUpdated = cached.timestamp
                isLoading = false
                return
            }
        }

        do {
            let results = try await fetchMergedMatchups(for: selectedDate)
            matchups = results
            lastUpdated = Date()
            isLoading = false
            matchupCache[key] = (matchups: results, timestamp: Date())
        } catch {
            if matchups.isEmpty {
                errorMessage = "Unable to load scores. Check your connection and try again."
            }
            isLoading = false
        }
    }

    func loadFaceoffPlayers(for game: GameMatchup) async {
        guard let ncaaId = game.ncaaGameID, !ncaaId.isEmpty else {
            isLoadingFaceoff = false
            return
        }
        isLoadingFaceoff = true
        faceoffPlayers = await service.fetchFaceoffPlayers(gameID: ncaaId, teams: nil)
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
                let games = try await fetchMergedMatchups(for: pastDate)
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
        matchupCache.removeAll()
        Task { await loadMatchups() }
    }

    private func fetchMergedMatchups(for date: Date) async throws -> [GameMatchup] {
        if selectedDivision != .d1 {
            let results = try await service.fetchMatchups(for: date, division: selectedDivision, includeFaceoffs: false)
            return await fetchInlineFaceoffStats(for: results)
        }

        async let espnTask: [GameMatchup] = {
            (try? await espnService.fetchScoreboard(for: date)) ?? []
        }()
        async let ncaaTask: [GameMatchup] = {
            (try? await service.fetchMatchups(for: date, division: selectedDivision, includeFaceoffs: false)) ?? []
        }()

        let espnGames = await espnTask
        let ncaaGames = await ncaaTask

        guard !espnGames.isEmpty || !ncaaGames.isEmpty else {
            throw URLError(.badServerResponse)
        }

        var ncaaByTeamPair: [String: GameMatchup] = [:]
        for g in ncaaGames {
            let key = teamPairKey(g.homeTeam, g.awayTeam)
            ncaaByTeamPair[key] = g
        }

        var merged: [GameMatchup] = []
        var matchedNCAAKeys: Set<String> = []

        for espnGame in espnGames {
            let pairKey = teamPairKey(espnGame.homeTeam, espnGame.awayTeam)
            if let ncaaGame = ncaaByTeamPair[pairKey] {
                matchedNCAAKeys.insert(pairKey)
                merged.append(mergeGames(ncaa: ncaaGame, espn: espnGame))
            } else {
                let fuzzyMatch = ncaaGames.first { matchTeamNames($0, espnGame) }
                if let ncaaGame = fuzzyMatch {
                    let fKey = teamPairKey(ncaaGame.homeTeam, ncaaGame.awayTeam)
                    matchedNCAAKeys.insert(fKey)
                    merged.append(mergeGames(ncaa: ncaaGame, espn: espnGame))
                } else {
                    merged.append(espnGame)
                }
            }
        }

        for ncaaGame in ncaaGames {
            let key = teamPairKey(ncaaGame.homeTeam, ncaaGame.awayTeam)
            if !matchedNCAAKeys.contains(key) {
                let alreadyMerged = merged.contains { matchTeamNames($0, ncaaGame) }
                if !alreadyMerged {
                    merged.append(ncaaGame)
                }
            }
        }

        var results = await fetchInlineFaceoffStats(for: merged)

        results.sort { lhs, rhs in
            let order: [String: Int] = ["live": 0, "final": 1, "pre": 2]
            let lOrder = order[lhs.gameState] ?? 3
            let rOrder = order[rhs.gameState] ?? 3
            if lOrder != rOrder { return lOrder < rOrder }
            return lhs.startTime < rhs.startTime
        }

        return results
    }

    private func mergeGames(ncaa: GameMatchup, espn: GameMatchup) -> GameMatchup {
        let state = bestGameState(ncaa: ncaa.gameState, espn: espn.gameState)

        let useESPNScore = espn.gameState != "pre" && !espn.homeScore.isEmpty
        let useNCAAScore = ncaa.gameState != "pre" && !ncaa.homeScore.isEmpty

        let homeScore: String
        let awayScore: String
        if useESPNScore {
            homeScore = espn.homeScore
            awayScore = espn.awayScore
        } else if useNCAAScore {
            homeScore = ncaa.homeScore
            awayScore = ncaa.awayScore
        } else {
            homeScore = espn.homeScore.isEmpty ? ncaa.homeScore : espn.homeScore
            awayScore = espn.awayScore.isEmpty ? ncaa.awayScore : espn.awayScore
        }

        return GameMatchup(
            id: espn.id,
            homeTeam: ncaa.homeTeam,
            awayTeam: ncaa.awayTeam,
            homeScore: homeScore,
            awayScore: awayScore,
            homeColor: ncaa.homeColor.description == Color.gray.description ? espn.homeColor : ncaa.homeColor,
            awayColor: ncaa.awayColor.description == Color.gray.description ? espn.awayColor : ncaa.awayColor,
            homeRecord: ncaa.homeRecord.isEmpty ? espn.homeRecord : ncaa.homeRecord,
            awayRecord: ncaa.awayRecord.isEmpty ? espn.awayRecord : ncaa.awayRecord,
            homeRank: ncaa.homeRank.isEmpty ? espn.homeRank : ncaa.homeRank,
            awayRank: ncaa.awayRank.isEmpty ? espn.awayRank : ncaa.awayRank,
            gameState: state,
            startTime: espn.startTime == "TBA" ? ncaa.startTime : espn.startTime,
            currentPeriod: espn.currentPeriod.isEmpty ? ncaa.currentPeriod : espn.currentPeriod,
            contestClock: espn.contestClock.isEmpty ? ncaa.contestClock : espn.contestClock,
            finalMessage: espn.finalMessage.isEmpty ? ncaa.finalMessage : espn.finalMessage,
            homeConference: ncaa.homeConference,
            awayConference: ncaa.awayConference,
            homeFaceoffsWon: max(ncaa.homeFaceoffsWon, espn.homeFaceoffsWon),
            awayFaceoffsWon: max(ncaa.awayFaceoffsWon, espn.awayFaceoffsWon),
            totalFaceoffs: max(ncaa.totalFaceoffs, espn.totalFaceoffs),
            ncaaGameID: ncaa.id
        )
    }

    private func fetchInlineFaceoffStats(for games: [GameMatchup]) async -> [GameMatchup] {
        let activeGames = games.filter { ($0.gameState == "live" || $0.gameState == "final") && $0.totalFaceoffs == 0 }
        guard !activeGames.isEmpty else { return games }

        let gamesWithNCAAIds = activeGames.filter { game in
            let ncaaId = game.ncaaGameID ?? game.id
            return !ncaaId.isEmpty && Int(ncaaId) != nil
        }
        guard !gamesWithNCAAIds.isEmpty else { return games }

        let updated = await withTaskGroup(of: GameMatchup.self) { group in
            for game in gamesWithNCAAIds {
                group.addTask {
                    let gameId = game.ncaaGameID ?? game.id
                    let foStats = await self.service.fetchTeamFaceoffStatsFromAPI(gameID: gameId)
                    guard foStats.total > 0 else { return game }
                    return GameMatchup(
                        id: game.id,
                        homeTeam: game.homeTeam,
                        awayTeam: game.awayTeam,
                        homeScore: game.homeScore,
                        awayScore: game.awayScore,
                        homeColor: game.homeColor,
                        awayColor: game.awayColor,
                        homeRecord: game.homeRecord,
                        awayRecord: game.awayRecord,
                        homeRank: game.homeRank,
                        awayRank: game.awayRank,
                        gameState: game.gameState,
                        startTime: game.startTime,
                        currentPeriod: game.currentPeriod,
                        contestClock: game.contestClock,
                        finalMessage: game.finalMessage,
                        homeConference: game.homeConference,
                        awayConference: game.awayConference,
                        homeFaceoffsWon: foStats.homeFOWon,
                        awayFaceoffsWon: foStats.awayFOWon,
                        totalFaceoffs: foStats.total,
                        ncaaGameID: game.ncaaGameID
                    )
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

    private func matchTeamNames(_ a: GameMatchup, _ b: GameMatchup) -> Bool {
        let aHome = normalizeTeam(a.homeTeam)
        let bHome = normalizeTeam(b.homeTeam)
        let aAway = normalizeTeam(a.awayTeam)
        let bAway = normalizeTeam(b.awayTeam)

        if (aHome == bHome && aAway == bAway) || (aHome == bAway && aAway == bHome) {
            return true
        }

        let aHomeTokens = Set(aHome.split(separator: " ").map(String.init))
        let bHomeTokens = Set(bHome.split(separator: " ").map(String.init))
        let aAwayTokens = Set(aAway.split(separator: " ").map(String.init))
        let bAwayTokens = Set(bAway.split(separator: " ").map(String.init))

        let homeMatch = !aHomeTokens.intersection(bHomeTokens).isEmpty || aHome.contains(bHome) || bHome.contains(aHome)
        let awayMatch = !aAwayTokens.intersection(bAwayTokens).isEmpty || aAway.contains(bAway) || bAway.contains(aAway)
        let crossMatch1 = (!aHomeTokens.intersection(bAwayTokens).isEmpty || aHome.contains(bAway) || bAway.contains(aHome)) &&
                          (!aAwayTokens.intersection(bHomeTokens).isEmpty || aAway.contains(bHome) || bHome.contains(aAway))

        return (homeMatch && awayMatch) || crossMatch1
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
            "liup": "long island",
            "umass": "massachusetts",
            "uconn": "connecticut",
            "umbc": "maryland-baltimore county",
            "unc": "north carolina",
            "ole miss": "mississippi",
            "pitt": "pittsburgh",
            "uva": "virginia",
            "osu": "ohio state",
            "bu": "boston university",
            "njit": "new jersey tech",
            "sju": "saint joseph's",
            "saint joseph's": "saint josephs",
            "saint josephs": "saint josephs",
            "usafa": "air force",
            "air force falcons": "air force",
            "siena saints": "siena",
            "saint bonaventure": "saint bonaventure",
            "bonaventure": "saint bonaventure",
        ]

        if let alias = aliases[result] {
            return alias
        }
        for (key, value) in aliases {
            if result.hasPrefix(key) && result.count <= key.count + 3 {
                return value
            }
        }

        result = result
            .replacingOccurrences(of: "university", with: "")
            .replacingOccurrences(of: "college", with: "")
            .trimmingCharacters(in: .whitespaces)

        return result
    }

    private func bestGameState(ncaa: String, espn: String) -> String {
        let priority = ["live": 0, "final": 1, "pre": 2]
        let ncaaPri = priority[ncaa] ?? 3
        let espnPri = priority[espn] ?? 3
        return ncaaPri <= espnPri ? ncaa : espn
    }
}
