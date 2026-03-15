import SwiftUI

@Observable
@MainActor
class GameDayViewModel {
    var matchups: [GameMatchup] = []
    var recentResults: [GameMatchup] = []
    var selectedGame: GameMatchup?
    var faceoffPlayers: [FaceoffPlayer] = []
    var teamBoxscores: [TeamBoxscoreDisplay] = []
    var isLoadingBoxscore: Bool = false
    var isLoading: Bool = false
    var isLoadingFaceoff: Bool = false
    var faceoffUnavailableReason: String?
    var statsLastRefreshed: Date?
    var isLoadingRecent: Bool = false
    var errorMessage: String?
    var lastUpdated: Date?
    var selectedDate: Date = Date()
    var selectedDivision: NCAADivision = .d1

    private let service = GameDayService()
    private let espnService = ESPNScoreService()
    private let backendService = BackendScoreService()
    private let diskCache = GameCacheService()
    private var refreshTask: Task<Void, Never>?
    private var matchupCache: [String: (matchups: [GameMatchup], timestamp: Date)] = [:]
    var alertService: GameAlertService?
    var refreshCycleCount: Int = 0
    var lastRefreshError: String?
    private var consecutiveErrors: Int = 0
    private var lastScoreFingerprint: String = ""
    private var lastFaceoffFingerprint: [String: String] = [:]
    private var lastBoxscoreGameId: String = ""
    private var lastFullRefreshTime: Date = .distantPast
    private var lastStatsRefreshTime: Date = .distantPast

    init() {
        diskCache.clearOldCache(olderThan: 30)
    }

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
        lastScoreFingerprint = ""
        lastFaceoffFingerprint.removeAll()
        lastBoxscoreGameId = ""
        lastFullRefreshTime = .distantPast
        lastStatsRefreshTime = .distantPast
        Task { await loadMatchups() }
    }

    func runAutoRefresh() async {
        refreshTask?.cancel()
        refreshTask = nil
        refreshCycleCount = 0
        consecutiveErrors = 0
        lastRefreshError = nil
        lastFullRefreshTime = .distantPast
        lastStatsRefreshTime = .distantPast

        await loadMatchups()
        if isToday && !hasLiveOrFinalGames {
            await loadRecentResults()
        }

        while !Task.isCancelled {
            let hasLive = matchups.contains(where: \.isLive)
            let hasGamesExpectingScores = selectedDivision != .d1 && matchups.contains { !$0.isLive && !$0.isFinal && !$0.homeScore.isEmpty }
            let hasUpcomingOnly = !matchups.isEmpty && matchups.allSatisfy { $0.isUpcoming }

            let interval: Duration
            if hasLive {
                interval = consecutiveErrors > 2 ? .seconds(10) : .seconds(5)
            } else if hasGamesExpectingScores {
                interval = .seconds(10)
            } else if hasUpcomingOnly {
                interval = .seconds(60)
            } else {
                interval = .seconds(20)
            }

            do {
                try await Task.sleep(for: interval)
            } catch {
                break
            }

            guard !Task.isCancelled else { break }

            if isToday {
                await performRefreshCycle()
            }
        }
    }

    private func scoreFingerprint(for games: [GameMatchup]) -> String {
        games.map { "\($0.id):\($0.homeScore)-\($0.awayScore):\($0.gameState):\($0.currentPeriod):\($0.contestClock)" }.joined(separator: "|")
    }

    private func faceoffFingerprint(for game: GameMatchup) -> String {
        "\(game.homeFaceoffsWon)-\(game.awayFaceoffsWon)-\(game.totalFaceoffs)"
    }

    private func performRefreshCycle() async {
        let cycleStart = Date()
        let hasLive = matchups.contains(where: \.isLive)
        let oldMatchupCount = matchups.count
        let oldFingerprint = lastScoreFingerprint
        let timeSinceFullRefresh = Date().timeIntervalSince(lastFullRefreshTime)
        let timeSinceStatsRefresh = Date().timeIntervalSince(lastStatsRefreshTime)

        let needsFullRefresh = timeSinceFullRefresh > (hasLive ? 20 : 45)

        if hasLive && !needsFullRefresh {
            await performFastScoreRefresh()
        } else {
            await loadMatchups(bypassCache: true)
            lastFullRefreshTime = Date()
        }

        let newFingerprint = scoreFingerprint(for: matchups)
        let scoresChanged = newFingerprint != oldFingerprint
        lastScoreFingerprint = newFingerprint

        if scoresChanged {
            syncSelectedGame()
        }

        let newHasLive = matchups.contains(where: \.isLive)

        if matchups.isEmpty && oldMatchupCount > 0 {
            consecutiveErrors += 1
            lastRefreshError = "API returned empty results"
            print("[GameDay] ⚠️ Refresh returned empty matchups (error #\(consecutiveErrors))")
        } else {
            if consecutiveErrors > 0 {
                print("[GameDay] ✅ Recovered after \(consecutiveErrors) errors")
            }
            consecutiveErrors = 0
            lastRefreshError = nil
        }

        let statsInterval: TimeInterval = hasLive ? 15 : 30
        let shouldFetchDetailedStats = (scoresChanged && timeSinceStatsRefresh > 10) || timeSinceStatsRefresh > statsInterval

        let hasActiveOrMissing = matchups.contains { $0.isLive || ($0.isFinal && $0.totalFaceoffs == 0) }

        if let game = selectedGame, (game.isLive || game.isFinal) {
            let isNewSelection = lastBoxscoreGameId != game.id
            let gameChanged = scoresChanged || isNewSelection
            let liveNeedsPeriodicRefresh = game.isLive && timeSinceStatsRefresh > 10
            lastBoxscoreGameId = game.id

            if gameChanged || liveNeedsPeriodicRefresh {
                async let faceoffTask: Void = loadFaceoffPlayers(for: game)
                async let boxscoreTask: Void = loadFullBoxscore(for: game)
                if hasActiveOrMissing && (shouldFetchDetailedStats || liveNeedsPeriodicRefresh) {
                    async let liveStatsTask: Void = refreshLiveFaceoffStats()
                    _ = await (faceoffTask, boxscoreTask, liveStatsTask)
                    lastStatsRefreshTime = Date()
                    syncSelectedGame()
                } else {
                    _ = await (faceoffTask, boxscoreTask)
                }
            } else if hasActiveOrMissing && shouldFetchDetailedStats {
                await refreshLiveFaceoffStats()
                lastStatsRefreshTime = Date()
                syncSelectedGame()
            }
        } else if hasActiveOrMissing && shouldFetchDetailedStats {
            await refreshLiveFaceoffStats()
            lastStatsRefreshTime = Date()
            syncSelectedGame()
        }

        refreshCycleCount += 1
        let elapsed = Date().timeIntervalSince(cycleStart)
        let mode = (hasLive && !needsFullRefresh) ? "fast" : "full"
        print("[GameDay] Cycle #\(refreshCycleCount) [\(mode)] done in \(String(format: "%.1f", elapsed))s — \(matchups.count) games, live=\(newHasLive), changed=\(scoresChanged)")
    }

    private func performFastScoreRefresh() async {
        do {
            let espnGames: [GameMatchup]
            if selectedDivision == .d1 {
                espnGames = (try? await espnService.fetchScoreboard(for: selectedDate)) ?? []
            } else {
                let ncaaLW = (try? await service.fetchMatchups(for: selectedDate, division: selectedDivision, includeFaceoffs: false, lightweight: true)) ?? []
                espnGames = ncaaLW
            }

            guard !espnGames.isEmpty else { return }

            var updated = false
            for freshGame in espnGames {
                guard let idx = matchups.firstIndex(where: { matchTeamNames($0, freshGame) }) else { continue }
                let existing = matchups[idx]

                let freshState = freshGame.gameState
                let freshHomeScore = freshGame.homeScore
                let freshAwayScore = freshGame.awayScore
                let freshPeriod = freshGame.currentPeriod
                let freshClock = freshGame.contestClock

                let scoreChanged = freshHomeScore != existing.homeScore || freshAwayScore != existing.awayScore
                let stateChanged = freshState != existing.gameState
                let clockChanged = freshPeriod != existing.currentPeriod || freshClock != existing.contestClock

                guard scoreChanged || stateChanged || clockChanged else { continue }

                let bestState: String
                let statePriority = ["live": 0, "final": 1, "pre": 2]
                if (statePriority[freshState] ?? 3) <= (statePriority[existing.gameState] ?? 3) {
                    bestState = freshState
                } else {
                    bestState = existing.gameState
                }

                let useNewScore = !freshHomeScore.isEmpty && (freshState == "live" || freshState == "final")

                matchups[idx] = GameMatchup(
                    id: existing.id,
                    homeTeam: existing.homeTeam,
                    awayTeam: existing.awayTeam,
                    homeScore: useNewScore ? freshHomeScore : existing.homeScore,
                    awayScore: useNewScore ? freshAwayScore : existing.awayScore,
                    homeColor: existing.homeColor,
                    awayColor: existing.awayColor,
                    homeRecord: existing.homeRecord,
                    awayRecord: existing.awayRecord,
                    homeRank: existing.homeRank,
                    awayRank: existing.awayRank,
                    gameState: bestState,
                    startTime: existing.startTime,
                    currentPeriod: freshPeriod.isEmpty ? existing.currentPeriod : freshPeriod,
                    contestClock: freshClock.isEmpty ? existing.contestClock : freshClock,
                    finalMessage: bestState == "final" ? (freshGame.finalMessage.isEmpty ? existing.finalMessage : freshGame.finalMessage) : existing.finalMessage,
                    homeConference: existing.homeConference,
                    awayConference: existing.awayConference,
                    homeFaceoffsWon: existing.homeFaceoffsWon,
                    awayFaceoffsWon: existing.awayFaceoffsWon,
                    totalFaceoffs: existing.totalFaceoffs,
                    ncaaGameID: existing.ncaaGameID,
                    ncaaHomeIsESPNHome: existing.ncaaHomeIsESPNHome,
                    backendContestId: existing.backendContestId,
                    homeLinescores: freshGame.homeLinescores ?? existing.homeLinescores,
                    awayLinescores: freshGame.awayLinescores ?? existing.awayLinescores,
                    espnGameId: existing.espnGameId
                )
                updated = true
            }

            if updated {
                lastUpdated = Date()
                let key = cacheKey(for: selectedDate, division: selectedDivision)
                matchupCache[key] = (matchups: matchups, timestamp: Date())
                let oldGames = matchups
                alertService?.processUpdates(oldGames: oldGames, newGames: matchups)
            }
        }
    }

    func startAutoRefresh() {
        refreshTask?.cancel()
        refreshTask = Task {
            await runAutoRefresh()
        }
    }

    func stopAutoRefresh() {
        refreshTask?.cancel()
        refreshTask = nil
    }

    private func preserveFaceoffData(old: [GameMatchup], new: [GameMatchup]) -> [GameMatchup] {
        guard !old.isEmpty else { return new }
        var oldFOMap: [String: (Int, Int, Int)] = [:]
        for game in old where game.totalFaceoffs > 0 {
            oldFOMap[game.id] = (game.homeFaceoffsWon, game.awayFaceoffsWon, game.totalFaceoffs)
        }
        guard !oldFOMap.isEmpty else { return new }
        var result = new
        for i in result.indices {
            let game = result[i]
            if game.totalFaceoffs == 0, let cached = oldFOMap[game.id] {
                result[i] = GameMatchup(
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
                    homeFaceoffsWon: cached.0,
                    awayFaceoffsWon: cached.1,
                    totalFaceoffs: cached.2,
                    ncaaGameID: game.ncaaGameID,
                    ncaaHomeIsESPNHome: game.ncaaHomeIsESPNHome,
                    backendContestId: game.backendContestId,
                    homeLinescores: game.homeLinescores,
                    awayLinescores: game.awayLinescores,
                    espnGameId: game.espnGameId
                )
            }
        }
        return result
    }

    private func syncSelectedGame() {
        guard let current = selectedGame else { return }
        if let updated = matchups.first(where: { $0.id == current.id }) {
            selectedGame = GameMatchup(
                id: updated.id,
                homeTeam: updated.homeTeam,
                awayTeam: updated.awayTeam,
                homeScore: updated.homeScore,
                awayScore: updated.awayScore,
                homeColor: updated.homeColor,
                awayColor: updated.awayColor,
                homeRecord: updated.homeRecord,
                awayRecord: updated.awayRecord,
                homeRank: updated.homeRank,
                awayRank: updated.awayRank,
                gameState: updated.gameState,
                startTime: updated.startTime,
                currentPeriod: updated.currentPeriod,
                contestClock: updated.contestClock,
                finalMessage: updated.finalMessage,
                homeConference: updated.homeConference,
                awayConference: updated.awayConference,
                homeFaceoffsWon: max(current.homeFaceoffsWon, updated.homeFaceoffsWon),
                awayFaceoffsWon: max(current.awayFaceoffsWon, updated.awayFaceoffsWon),
                totalFaceoffs: max(current.totalFaceoffs, updated.totalFaceoffs),
                ncaaGameID: current.ncaaGameID ?? updated.ncaaGameID,
                ncaaHomeIsESPNHome: current.ncaaHomeIsESPNHome ?? updated.ncaaHomeIsESPNHome,
                backendContestId: current.backendContestId ?? updated.backendContestId,
                homeLinescores: updated.homeLinescores ?? current.homeLinescores,
                awayLinescores: updated.awayLinescores ?? current.awayLinescores,
                espnGameId: current.espnGameId ?? updated.espnGameId
            )
        }
    }

    func loadMatchups(bypassCache: Bool = false) async {
        if matchups.isEmpty { isLoading = true }
        errorMessage = nil

        let key = cacheKey(for: selectedDate, division: selectedDivision)

        if !bypassCache, let cached = matchupCache[key] {
            let cacheAge = Date().timeIntervalSince(cached.timestamp)
            let allFinal = cached.matchups.allSatisfy { $0.isFinal || $0.isUpcoming }
            let hasLive = cached.matchups.contains(where: \.isLive)
            if hasLive && cacheAge < 8 {
                matchups = cached.matchups
                lastUpdated = cached.timestamp
                isLoading = false
                return
            }
            if allFinal && cacheAge < 600 {
                matchups = cached.matchups
                lastUpdated = cached.timestamp
                isLoading = false
                return
            }
            if !isToday && cacheAge < 1800 {
                matchups = cached.matchups
                lastUpdated = cached.timestamp
                isLoading = false
                return
            }
        }

        if !isToday, matchupCache[key] == nil,
           let diskCached = diskCache.loadCachedScoreboard(dateKey: key) {
            let restored = diskCache.restoreMatchups(from: diskCached)
            if !restored.isEmpty && restored.allSatisfy({ $0.isFinal }) {
                matchups = restored
                lastUpdated = diskCached.cachedAt
                matchupCache[key] = (matchups: restored, timestamp: diskCached.cachedAt)
                isLoading = false
                return
            }
        }

        do {
            let oldMatchups = matchups
            let results = try await fetchMergedMatchups(for: selectedDate)
            if results.isEmpty && !oldMatchups.isEmpty {
                print("[GameDay] ⚠️ API returned empty but we have \(oldMatchups.count) existing games — keeping existing")
                lastUpdated = Date()
                isLoading = false
                return
            }

            let preserved = preserveFaceoffData(old: oldMatchups, new: results)
            let newFP = scoreFingerprint(for: preserved)
            let changed = newFP != lastScoreFingerprint

            if changed || matchups.isEmpty {
                matchups = preserved
                lastScoreFingerprint = newFP
                syncSelectedGame()
                alertService?.processUpdates(oldGames: oldMatchups, newGames: preserved)
                alertService?.cleanupFinishedGames(preserved)
            }

            lastUpdated = Date()
            isLoading = false
            matchupCache[key] = (matchups: preserved, timestamp: Date())
            diskCache.cacheScoreboard(dateKey: key, matchups: preserved)
        } catch {
            print("[GameDay] ❌ loadMatchups error: \(error.localizedDescription)")
            if matchups.isEmpty {
                errorMessage = "Unable to load scores. Check your connection and try again."
            }
            isLoading = false
        }
    }

    func loadFaceoffPlayers(for game: GameMatchup) async {
        faceoffUnavailableReason = nil
        let ncaaId: String?
        if let existing = game.ncaaGameID, !existing.isEmpty {
            ncaaId = existing
        } else {
            ncaaId = await findNCAAGameID(for: game)
        }

        let hasBackendContestId = game.backendContestId != nil && !game.backendContestId!.isEmpty

        guard (ncaaId != nil && !ncaaId!.isEmpty) || hasBackendContestId else {
            if game.isLive || game.isFinal {
                faceoffUnavailableReason = "NCAA game data not linked"
            }
            isLoadingFaceoff = false
            return
        }
        isLoadingFaceoff = true

        if let ncaaId, !ncaaId.isEmpty {
            faceoffPlayers = await service.fetchFaceoffPlayers(gameID: ncaaId, teams: nil, expectedHome: game.homeTeam, expectedAway: game.awayTeam)
        }

        if faceoffPlayers.isEmpty, let contestId = game.backendContestId, !contestId.isEmpty {
            let backendPlayers = await backendService.fetchFaceoffPlayers(contestId: contestId)
            if !backendPlayers.isEmpty {
                faceoffPlayers = backendPlayers
            }
        }

        if game.isLive || game.isFinal {
            var homeFO = 0
            var awayFO = 0
            var totalFO = 0

            var foStats: (homeFOWon: Int, awayFOWon: Int, total: Int) = (0, 0, 0)

            if let ncaaId, !ncaaId.isEmpty, backendService.isAvailable {
                let combinedStats = await backendService.fetchCombinedFaceoffStats(gameId: ncaaId, contestId: game.backendContestId, espnGameId: game.espnGameId)
                if combinedStats.total > 0 {
                    foStats = combinedStats
                }
            }

            if foStats.total == 0, let ncaaId, !ncaaId.isEmpty {
                foStats = await service.fetchTeamFaceoffStatsFromAPI(gameID: ncaaId, expectedHome: game.homeTeam, expectedAway: game.awayTeam)
            }
            if foStats.total == 0, let contestId = game.backendContestId, !contestId.isEmpty {
                foStats = await backendService.fetchFaceoffStats(contestId: contestId, homeTeam: game.homeTeam, awayTeam: game.awayTeam)
            }

            if foStats.total > 0 {
                let homeIsNCAAHome = game.ncaaHomeIsESPNHome ?? true
                homeFO = homeIsNCAAHome ? foStats.homeFOWon : foStats.awayFOWon
                awayFO = homeIsNCAAHome ? foStats.awayFOWon : foStats.homeFOWon
                totalFO = foStats.total
            } else if !faceoffPlayers.isEmpty {
                let homeTeam = game.homeTeam.lowercased()
                let awayTeam = game.awayTeam.lowercased()
                for player in faceoffPlayers {
                    let playerTeam = player.teamName.lowercased()
                    if playerTeam == homeTeam || homeTeam.contains(playerTeam) || playerTeam.contains(homeTeam) {
                        homeFO += player.faceoffsWon
                    } else if playerTeam == awayTeam || awayTeam.contains(playerTeam) || playerTeam.contains(awayTeam) {
                        awayFO += player.faceoffsWon
                    }
                }
                totalFO = homeFO + awayFO
            }

            if totalFO > 0 {
                if let idx = matchups.firstIndex(where: { $0.id == game.id }) {
                    matchups[idx] = GameMatchup(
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
                        homeFaceoffsWon: homeFO,
                        awayFaceoffsWon: awayFO,
                        totalFaceoffs: totalFO,
                        ncaaGameID: ncaaId,
                        ncaaHomeIsESPNHome: game.ncaaHomeIsESPNHome,
                        backendContestId: game.backendContestId,
                        espnGameId: game.espnGameId
                    )
                    selectedGame = matchups[idx]
                }
            }
        }

        if faceoffPlayers.isEmpty && (game.isLive || game.isFinal) {
            faceoffUnavailableReason = "Face-off stats are not yet available for this game. Tap Retry to check again."
        }

        isLoadingFaceoff = false
    }

    private func findNCAAGameID(for game: GameMatchup) async -> String? {
        guard let ncaaGames = try? await service.fetchScoreboard(for: selectedDate, division: selectedDivision) else { return nil }
        let target = GameMatchup(
            id: "", homeTeam: game.homeTeam, awayTeam: game.awayTeam,
            homeScore: "", awayScore: "", homeColor: .gray, awayColor: .gray,
            homeRecord: "", awayRecord: "", homeRank: "", awayRank: "",
            gameState: "", startTime: "", currentPeriod: "", contestClock: "",
            finalMessage: "", homeConference: "", awayConference: "",
            homeFaceoffsWon: 0, awayFaceoffsWon: 0, totalFaceoffs: 0
        )
        for ncaaGame in ncaaGames {
            let ncaaMatchup = GameMatchup(
                id: ncaaGame.contestID ?? ncaaGame.gameID, homeTeam: ncaaGame.home.names.short, awayTeam: ncaaGame.away.names.short,
                homeScore: "", awayScore: "", homeColor: .gray, awayColor: .gray,
                homeRecord: "", awayRecord: "", homeRank: "", awayRank: "",
                gameState: "", startTime: "", currentPeriod: "", contestClock: "",
                finalMessage: "", homeConference: "", awayConference: "",
                homeFaceoffsWon: 0, awayFaceoffsWon: 0, totalFaceoffs: 0
            )
            if matchTeamNames(target, ncaaMatchup) {
                return ncaaGame.contestID ?? ncaaGame.gameID
            }
        }
        return nil
    }

    func selectGame(_ game: GameMatchup) {
        selectedGame = game

        if game.isFinal, let gameId = game.ncaaGameID ?? (game.id.isEmpty ? nil : game.id),
           let cached = diskCache.loadCachedGameDetail(gameId: gameId) {
            let restoredFO = diskCache.restoreFaceoffPlayers(from: cached)
            let restoredBS = diskCache.restoreTeamBoxscores(from: cached)
            if !restoredFO.isEmpty || !restoredBS.isEmpty {
                faceoffPlayers = restoredFO
                teamBoxscores = restoredBS
                isLoadingFaceoff = false
                isLoadingBoxscore = false
                return
            }
        }

        Task {
            async let faceoffTask: Void = loadFaceoffPlayers(for: game)
            async let boxscoreTask: Void = loadFullBoxscore(for: game)
            _ = await (faceoffTask, boxscoreTask)
            cacheGameDetailIfFinal(game)
        }
    }

    private func cacheGameDetailIfFinal(_ game: GameMatchup) {
        guard game.isFinal else { return }
        guard !faceoffPlayers.isEmpty || !teamBoxscores.isEmpty else { return }
        let gameId = game.ncaaGameID ?? game.id
        guard !gameId.isEmpty else { return }
        diskCache.cacheGameDetail(gameId: gameId, faceoffPlayers: faceoffPlayers, teamBoxscores: teamBoxscores)
    }

    func clearSelection() {
        selectedGame = nil
        faceoffPlayers = []
        teamBoxscores = []
        faceoffUnavailableReason = nil
    }

    func loadFullBoxscore(for game: GameMatchup) async {
        isLoadingBoxscore = true
        teamBoxscores = []

        let ncaaId: String?
        if let existing = game.ncaaGameID, !existing.isEmpty {
            ncaaId = existing
        } else {
            ncaaId = await findNCAAGameID(for: game)
        }

        guard let ncaaId, !ncaaId.isEmpty else {
            print("[GameDay] ⚠️ loadFullBoxscore: No NCAA ID found for \(game.homeTeam) vs \(game.awayTeam)")
            isLoadingBoxscore = false
            return
        }

        guard let boxscore = try? await service.fetchBoxscore(gameID: ncaaId) else {
            print("[GameDay] ⚠️ loadFullBoxscore: Failed to fetch boxscore for NCAA ID \(ncaaId)")
            isLoadingBoxscore = false
            return
        }

        let teams = boxscore.teams ?? []
        let teamBoxscoreData = boxscore.teamBoxscore ?? []

        guard !teamBoxscoreData.isEmpty else {
            print("[GameDay] ⚠️ loadFullBoxscore: Empty boxscore data for NCAA ID \(ncaaId) (NCAA may be delayed)")
            isLoadingBoxscore = false
            return
        }

        if !game.homeTeam.isEmpty && !game.awayTeam.isEmpty && !teams.isEmpty {
            let teamNames = teams.map { $0.nameShort.lowercased() }
            let homeMatch = teamNames.contains { fuzzyBoxscoreMatch($0, game.homeTeam.lowercased()) }
            let awayMatch = teamNames.contains { fuzzyBoxscoreMatch($0, game.awayTeam.lowercased()) }
            if !homeMatch && !awayMatch {
                print("[GameDay] ⚠️ loadFullBoxscore: Team mismatch — boxscore teams: \(teamNames), expected: \(game.homeTeam)/\(game.awayTeam)")
                isLoadingBoxscore = false
                return
            }
        }

        let flipped = !(game.ncaaHomeIsESPNHome ?? true)

        var teamInfoMap: [Int: BoxscoreTeamInfo] = [:]
        for t in teams {
            if let tid = Int(t.teamId) {
                teamInfoMap[tid] = t
            }
        }

        var displays: [TeamBoxscoreDisplay] = []
        for tb in teamBoxscoreData {
            let info = teamInfoMap[tb.teamId]
            let teamName = info?.nameShort ?? "Unknown"
            let teamColor = colorFromHex(info?.color ?? "#888888")
            var rawIsHome = info?.isHome ?? false
            if flipped { rawIsHome = !rawIsHome }

            let players = (tb.playerStats ?? []).compactMap { p -> PlayerBoxscoreDisplay? in
                guard p.goalie == nil else { return nil }
                return PlayerBoxscoreDisplay(
                    id: "\(tb.teamId)-\(p.number)",
                    firstName: p.firstName,
                    lastName: p.lastName,
                    number: p.number,
                    position: p.position.uppercased(),
                    isStarter: p.starter,
                    goals: Int(p.goals) ?? 0,
                    assists: Int(p.assists) ?? 0,
                    shots: Int(p.shots) ?? 0,
                    shotsOnGoal: Int(p.shotsOnGoal) ?? 0,
                    groundBalls: Int(p.groundBalls) ?? 0,
                    turnovers: Int(p.turnovers) ?? 0,
                    causedTurnovers: Int(p.causedTurnovers) ?? 0
                )
            }.sorted { lhs, rhs in
                if lhs.points != rhs.points { return lhs.points > rhs.points }
                if lhs.goals != rhs.goals { return lhs.goals > rhs.goals }
                return lhs.groundBalls > rhs.groundBalls
            }

            let goalies = (tb.playerStats ?? []).compactMap { p -> GoalieBoxscoreDisplay? in
                guard let g = p.goalie else { return nil }
                let sv = Int(g.saves) ?? 0
                let ga = Int(g.goalsAllowed) ?? 0
                guard sv > 0 || ga > 0 else { return nil }
                return GoalieBoxscoreDisplay(
                    id: "gk-\(tb.teamId)-\(p.number)",
                    firstName: p.firstName,
                    lastName: p.lastName,
                    number: p.number,
                    saves: sv,
                    goalsAllowed: ga
                )
            }

            let ts = tb.teamStats
            let teamLevel = TeamLevelStats(
                goals: nil,
                shots: ts.flatMap { Int($0.shots ?? "") },
                shotsOnGoal: ts.flatMap { Int($0.shotsOnGoal ?? "") },
                groundBalls: ts.flatMap { Int($0.groundBalls ?? "") },
                turnovers: ts.flatMap { Int($0.turnovers ?? "") },
                saves: ts.flatMap { Int($0.goalie?.saves ?? "") },
                faceoffsWon: ts.flatMap { Int($0.faceoffsWon ?? "") },
                faceoffsLost: ts.flatMap { Int($0.faceoffsLost ?? "") },
                clears: ts.flatMap { Int($0.clears ?? "") },
                clearAttempts: ts.flatMap { Int($0.clearAttempts ?? "") }
            )

            displays.append(TeamBoxscoreDisplay(
                id: String(tb.teamId),
                teamName: teamName,
                teamColor: teamColor,
                isHome: rawIsHome,
                players: players,
                goalies: goalies,
                teamLevelStats: teamLevel
            ))
        }

        displays.sort { !$0.isHome && $1.isHome }

        let hasFOData = displays.contains { ($0.teamLevelStats?.faceoffsWon ?? 0) > 0 }
        if !hasFOData && (game.isLive || game.isFinal) {
            let foStats = await service.fetchTeamFaceoffStatsFromAPI(gameID: ncaaId, expectedHome: game.homeTeam, expectedAway: game.awayTeam)
            if foStats.total > 0 {
                let homeIsNCAAHome = game.ncaaHomeIsESPNHome ?? true
                for i in displays.indices {
                    let isDisplayHome = displays[i].isHome
                    let foWon: Int
                    let foLost: Int
                    if isDisplayHome {
                        foWon = homeIsNCAAHome ? foStats.homeFOWon : foStats.awayFOWon
                        foLost = homeIsNCAAHome ? foStats.awayFOWon : foStats.homeFOWon
                    } else {
                        foWon = homeIsNCAAHome ? foStats.awayFOWon : foStats.homeFOWon
                        foLost = homeIsNCAAHome ? foStats.homeFOWon : foStats.awayFOWon
                    }
                    let existing = displays[i].teamLevelStats
                    displays[i].teamLevelStats = TeamLevelStats(
                        goals: existing?.goals,
                        shots: existing?.shots,
                        shotsOnGoal: existing?.shotsOnGoal,
                        groundBalls: existing?.groundBalls,
                        turnovers: existing?.turnovers,
                        saves: existing?.saves,
                        faceoffsWon: foWon,
                        faceoffsLost: foLost,
                        clears: existing?.clears,
                        clearAttempts: existing?.clearAttempts
                    )
                }
            }
        }

        teamBoxscores = displays
        isLoadingBoxscore = false
    }

    private func fuzzyBoxscoreMatch(_ a: String, _ b: String) -> Bool {
        if a == b { return true }
        if a.contains(b) || b.contains(a) { return true }
        let aTokens = Set(a.split(separator: " ").map(String.init).filter { $0.count > 2 })
        let bTokens = Set(b.split(separator: " ").map(String.init).filter { $0.count > 2 })
        let shared = aTokens.intersection(bTokens)
        return shared.contains { $0.count >= 4 }
    }

    private func colorFromHex(_ hex: String) -> Color {
        var hexSanitized = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        hexSanitized = hexSanitized.replacingOccurrences(of: "#", with: "")
        var rgb: UInt64 = 0
        Scanner(string: hexSanitized).scanHexInt64(&rgb)
        let r = Double((rgb & 0xFF0000) >> 16) / 255.0
        let g = Double((rgb & 0x00FF00) >> 8) / 255.0
        let b = Double(rgb & 0x0000FF) / 255.0
        return Color(red: r, green: g, blue: b)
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

    private func refreshLiveFaceoffStats() async {
        let eligibleGames = matchups.filter { game in
            if game.isLive { return true }
            if game.isFinal && game.totalFaceoffs == 0 { return true }
            return false
        }
        guard !eligibleGames.isEmpty else { return }

        let refreshIDMap = await resolveNCAAGameIDs(for: eligibleGames)
        for (gameId, ncaaId) in refreshIDMap {
            if let idx = matchups.firstIndex(where: { $0.id == gameId }), (matchups[idx].ncaaGameID ?? "").isEmpty {
                matchups[idx] = matchups[idx].updatingIDs(ncaaGameID: ncaaId)
            }
        }

        let maxConcurrentFO = min(eligibleGames.count, 4)
        let batched = stride(from: 0, to: eligibleGames.count, by: maxConcurrentFO).map {
            Array(eligibleGames[$0..<min($0 + maxConcurrentFO, eligibleGames.count)])
        }

        var allUpdated: [(String, Int, Int, Int)] = []
        for batch in batched {
            let batchResults = await withTaskGroup(of: (String, Int, Int, Int)?.self) { group in
                for game in batch {
                    group.addTask {
                        var ncaaId = game.ncaaGameID ?? ""
                        let contestId = game.backendContestId

                        if ncaaId.isEmpty, let resolved = refreshIDMap[game.id] {
                            ncaaId = resolved
                        }

                        guard !ncaaId.isEmpty || (contestId != nil && !contestId!.isEmpty) else { return nil }

                        var foStats: (homeFOWon: Int, awayFOWon: Int, total: Int) = (0, 0, 0)

                        if !ncaaId.isEmpty && self.backendService.isAvailable {
                            let combinedStats = await self.backendService.fetchCombinedFaceoffStats(gameId: ncaaId, contestId: contestId, espnGameId: game.espnGameId)
                            if combinedStats.total > 0 {
                                foStats = combinedStats
                            }
                        }

                        if foStats.total == 0 && !ncaaId.isEmpty {
                            foStats = await self.service.fetchTeamFaceoffStatsFromAPI(gameID: ncaaId, expectedHome: game.homeTeam, expectedAway: game.awayTeam)
                        }

                        if foStats.total == 0, let contestId, !contestId.isEmpty {
                            foStats = await self.backendService.fetchFaceoffStats(contestId: contestId, homeTeam: game.homeTeam, awayTeam: game.awayTeam)
                        }

                        guard foStats.total > 0 else { return nil }

                        let homeIsNCAAHome = game.ncaaHomeIsESPNHome ?? true
                        let homeFO = homeIsNCAAHome ? foStats.homeFOWon : foStats.awayFOWon
                        let awayFO = homeIsNCAAHome ? foStats.awayFOWon : foStats.homeFOWon
                        return (game.id, homeFO, awayFO, foStats.total)
                    }
                }
                var results: [(String, Int, Int, Int)] = []
                for await result in group {
                    if let result { results.append(result) }
                }
                return results
            }
            allUpdated.append(contentsOf: batchResults)
        }

        let updated = allUpdated

        var didUpdate = false
        for (gameId, homeFO, awayFO, totalFO) in updated {
            guard let idx = matchups.firstIndex(where: { $0.id == gameId }) else { continue }
            let game = matchups[idx]
            let newFP = "\(homeFO)-\(awayFO)-\(totalFO)"
            let oldFP = lastFaceoffFingerprint[gameId] ?? ""
            guard newFP != oldFP else { continue }
            lastFaceoffFingerprint[gameId] = newFP
            if totalFO > game.totalFaceoffs || (homeFO + awayFO) > (game.homeFaceoffsWon + game.awayFaceoffsWon) {
                matchups[idx] = GameMatchup(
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
                    homeFaceoffsWon: homeFO,
                    awayFaceoffsWon: awayFO,
                    totalFaceoffs: totalFO,
                    ncaaGameID: game.ncaaGameID,
                    ncaaHomeIsESPNHome: game.ncaaHomeIsESPNHome,
                    backendContestId: game.backendContestId,
                    espnGameId: game.espnGameId
                )
                didUpdate = true
            }
        }
        if didUpdate {
            statsLastRefreshed = Date()
        }
    }

    func switchDivision(to division: NCAADivision) {
        guard division != selectedDivision else { return }
        selectedDivision = division
        clearSelection()
        matchups = []
        matchupCache.removeAll()
        lastScoreFingerprint = ""
        lastFaceoffFingerprint.removeAll()
        lastBoxscoreGameId = ""
        lastFullRefreshTime = .distantPast
        lastStatsRefreshTime = .distantPast
        Task { await loadMatchups() }
    }

    private func fetchMergedMatchups(for date: Date) async throws -> [GameMatchup] {
        if selectedDivision != .d1 {
            async let ncaaTask: [GameMatchup] = {
                (try? await service.fetchMatchups(for: date, division: selectedDivision, includeFaceoffs: false)) ?? []
            }()
            async let backendTask: [GameMatchup] = {
                (try? await backendService.fetchScoreboard(for: date, division: selectedDivision)) ?? []
            }()

            let ncaaGames = await ncaaTask
            let backendGames = await backendTask

            let merged = mergeWithBackendScores(primary: ncaaGames, backend: backendGames)
            return await fetchInlineFaceoffStats(for: merged)
        }

        async let espnTask: [GameMatchup] = {
            (try? await espnService.fetchScoreboard(for: date)) ?? []
        }()
        async let ncaaTask: [GameMatchup] = {
            (try? await service.fetchMatchups(for: date, division: selectedDivision, includeFaceoffs: false, lightweight: true)) ?? []
        }()
        async let backendTask: [GameMatchup] = {
            (try? await backendService.fetchScoreboard(for: date, division: selectedDivision)) ?? []
        }()

        let espnGames = await espnTask
        let ncaaGames = await ncaaTask
        let backendGames = await backendTask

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

        let mergedWithBackend = mergeWithBackendScores(primary: merged, backend: backendGames)
        var results = await fetchInlineFaceoffStats(for: mergedWithBackend)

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
        let flipped = isHomeAwayFlipped(ncaa: ncaa, espn: espn)

        let ncaaHome = flipped ? ncaa.awayTeam : ncaa.homeTeam
        let ncaaAway = flipped ? ncaa.homeTeam : ncaa.awayTeam
        let ncaaHomeScore = flipped ? ncaa.awayScore : ncaa.homeScore
        let ncaaAwayScore = flipped ? ncaa.homeScore : ncaa.awayScore
        let ncaaHomeColor = flipped ? ncaa.awayColor : ncaa.homeColor
        let ncaaAwayColor = flipped ? ncaa.homeColor : ncaa.awayColor
        let ncaaHomeRecord = flipped ? ncaa.awayRecord : ncaa.homeRecord
        let ncaaAwayRecord = flipped ? ncaa.homeRecord : ncaa.awayRecord
        let ncaaHomeRank = flipped ? ncaa.awayRank : ncaa.homeRank
        let ncaaAwayRank = flipped ? ncaa.homeRank : ncaa.awayRank
        let ncaaHomeConf = flipped ? ncaa.awayConference : ncaa.homeConference
        let ncaaAwayConf = flipped ? ncaa.homeConference : ncaa.awayConference

        let espnIsLive = espn.gameState == "live"
        let espnIsFinal = espn.gameState == "final"
        let ncaaIsLive = ncaa.gameState == "live"
        let ncaaIsFinal = ncaa.gameState == "final"

        let state: String
        if espnIsLive || ncaaIsLive {
            state = "live"
        } else if espnIsFinal || ncaaIsFinal {
            state = "final"
        } else {
            state = "pre"
        }

        let espnHasScore = !espn.homeScore.isEmpty && (espnIsLive || espnIsFinal)
        let ncaaHasScore = !ncaaHomeScore.isEmpty && (ncaaIsLive || ncaaIsFinal)

        let homeScore: String
        let awayScore: String
        if espnHasScore && ncaaHasScore {
            let espnTotal = (Int(espn.homeScore) ?? 0) + (Int(espn.awayScore) ?? 0)
            let ncaaTotal = (Int(ncaaHomeScore) ?? 0) + (Int(ncaaAwayScore) ?? 0)
            if espnIsLive || espnTotal >= ncaaTotal {
                homeScore = espn.homeScore
                awayScore = espn.awayScore
            } else {
                homeScore = ncaaHomeScore
                awayScore = ncaaAwayScore
            }
        } else if espnHasScore {
            homeScore = espn.homeScore
            awayScore = espn.awayScore
        } else if ncaaHasScore {
            homeScore = ncaaHomeScore
            awayScore = ncaaAwayScore
        } else {
            homeScore = espn.homeScore.isEmpty ? ncaaHomeScore : espn.homeScore
            awayScore = espn.awayScore.isEmpty ? ncaaAwayScore : espn.awayScore
        }

        return GameMatchup(
            id: espn.id,
            homeTeam: ncaaHome.isEmpty ? espn.homeTeam : ncaaHome,
            awayTeam: ncaaAway.isEmpty ? espn.awayTeam : ncaaAway,
            homeScore: homeScore,
            awayScore: awayScore,
            homeColor: ncaaHomeColor.description == Color.gray.description ? espn.homeColor : ncaaHomeColor,
            awayColor: ncaaAwayColor.description == Color.gray.description ? espn.awayColor : ncaaAwayColor,
            homeRecord: ncaaHomeRecord.isEmpty ? espn.homeRecord : ncaaHomeRecord,
            awayRecord: ncaaAwayRecord.isEmpty ? espn.awayRecord : ncaaAwayRecord,
            homeRank: ncaaHomeRank.isEmpty ? espn.homeRank : ncaaHomeRank,
            awayRank: ncaaAwayRank.isEmpty ? espn.awayRank : ncaaAwayRank,
            gameState: state,
            startTime: espn.startTime == "TBA" ? ncaa.startTime : espn.startTime,
            currentPeriod: espnIsLive ? (espn.currentPeriod.isEmpty ? ncaa.currentPeriod : espn.currentPeriod) : (ncaa.currentPeriod.isEmpty ? espn.currentPeriod : ncaa.currentPeriod),
            contestClock: espnIsLive ? (espn.contestClock.isEmpty ? ncaa.contestClock : espn.contestClock) : (ncaa.contestClock.isEmpty ? espn.contestClock : ncaa.contestClock),
            finalMessage: espn.finalMessage.isEmpty ? ncaa.finalMessage : espn.finalMessage,
            homeConference: ncaaHomeConf,
            awayConference: ncaaAwayConf,
            homeFaceoffsWon: max(ncaa.homeFaceoffsWon, espn.homeFaceoffsWon),
            awayFaceoffsWon: max(ncaa.awayFaceoffsWon, espn.awayFaceoffsWon),
            totalFaceoffs: max(ncaa.totalFaceoffs, espn.totalFaceoffs),
            ncaaGameID: ncaa.id,
            ncaaHomeIsESPNHome: !flipped,
            backendContestId: ncaa.backendContestId ?? espn.backendContestId,
            homeLinescores: flipped ? ncaa.awayLinescores ?? espn.awayLinescores : ncaa.homeLinescores ?? espn.homeLinescores,
            awayLinescores: flipped ? ncaa.homeLinescores ?? espn.homeLinescores : ncaa.awayLinescores ?? espn.awayLinescores,
            espnGameId: espn.espnGameId ?? ncaa.espnGameId
        )
    }

    private func isHomeAwayFlipped(ncaa: GameMatchup, espn: GameMatchup) -> Bool {
        let espnHomeNorm = normalizeTeam(espn.homeTeam)
        let ncaaHomeNorm = normalizeTeam(ncaa.homeTeam)
        let ncaaAwayNorm = normalizeTeam(ncaa.awayTeam)

        if espnHomeNorm == ncaaHomeNorm { return false }
        if espnHomeNorm == ncaaAwayNorm { return true }
        if fuzzyTeamMatch(espnHomeNorm, ncaaHomeNorm) { return false }
        if fuzzyTeamMatch(espnHomeNorm, ncaaAwayNorm) { return true }
        return false
    }

    private func resolveNCAAGameIDs(for games: [GameMatchup]) async -> [String: String] {
        let needsResolution = games.filter { ($0.ncaaGameID ?? "").isEmpty }
        guard !needsResolution.isEmpty else { return [:] }

        guard let ncaaGames = try? await service.fetchScoreboard(for: selectedDate, division: selectedDivision) else { return [:] }

        var idMap: [String: String] = [:]
        for game in needsResolution {
            let target = GameMatchup(
                id: "", homeTeam: game.homeTeam, awayTeam: game.awayTeam,
                homeScore: "", awayScore: "", homeColor: .gray, awayColor: .gray,
                homeRecord: "", awayRecord: "", homeRank: "", awayRank: "",
                gameState: "", startTime: "", currentPeriod: "", contestClock: "",
                finalMessage: "", homeConference: "", awayConference: "",
                homeFaceoffsWon: 0, awayFaceoffsWon: 0, totalFaceoffs: 0
            )
            for ncaaGame in ncaaGames {
                let ncaaMatchup = GameMatchup(
                    id: ncaaGame.contestID ?? ncaaGame.gameID, homeTeam: ncaaGame.home.names.short, awayTeam: ncaaGame.away.names.short,
                    homeScore: "", awayScore: "", homeColor: .gray, awayColor: .gray,
                    homeRecord: "", awayRecord: "", homeRank: "", awayRank: "",
                    gameState: "", startTime: "", currentPeriod: "", contestClock: "",
                    finalMessage: "", homeConference: "", awayConference: "",
                    homeFaceoffsWon: 0, awayFaceoffsWon: 0, totalFaceoffs: 0
                )
                if matchTeamNames(target, ncaaMatchup) {
                    idMap[game.id] = ncaaGame.contestID ?? ncaaGame.gameID
                    break
                }
            }
        }
        return idMap
    }

    private func fetchInlineFaceoffStats(for games: [GameMatchup]) async -> [GameMatchup] {
        let eligibleGames = games.filter { game in
            guard game.gameState == "live" || game.gameState == "final" else { return false }
            if game.totalFaceoffs > 0 { return false }
            return true
        }
        guard !eligibleGames.isEmpty else { return games }

        let ncaaIDMap = await resolveNCAAGameIDs(for: eligibleGames)

        let maxConcurrent = 4
        var allUpdated: [GameMatchup] = []

        for batchStart in stride(from: 0, to: eligibleGames.count, by: maxConcurrent) {
            let batchEnd = min(batchStart + maxConcurrent, eligibleGames.count)
            let batch = Array(eligibleGames[batchStart..<batchEnd])

            if batchStart > 0 {
                try? await Task.sleep(for: .milliseconds(300))
            }

            let batchResults = await withTaskGroup(of: GameMatchup.self) { group in
                for game in batch {
                    group.addTask {
                        var ncaaId = game.ncaaGameID ?? ""
                        let contestId = game.backendContestId

                        if ncaaId.isEmpty, let resolved = ncaaIDMap[game.id] {
                            ncaaId = resolved
                        }

                        guard !ncaaId.isEmpty || (contestId != nil && !contestId!.isEmpty) else {
                            return game
                        }

                        var foStats: (homeFOWon: Int, awayFOWon: Int, total: Int) = (0, 0, 0)

                        if !ncaaId.isEmpty && self.backendService.isAvailable {
                            let combinedStats = await self.backendService.fetchCombinedFaceoffStats(gameId: ncaaId, contestId: contestId, espnGameId: game.espnGameId)
                            if combinedStats.total > 0 {
                                foStats = combinedStats
                            }
                        }

                        if foStats.total == 0 && !ncaaId.isEmpty {
                            foStats = await self.service.fetchTeamFaceoffStatsFromAPI(gameID: ncaaId, expectedHome: game.homeTeam, expectedAway: game.awayTeam)
                        }

                        if foStats.total == 0, let contestId, !contestId.isEmpty {
                            foStats = await self.backendService.fetchFaceoffStats(contestId: contestId, homeTeam: game.homeTeam, awayTeam: game.awayTeam)
                        }

                        let resolvedNCAAId = ncaaId.isEmpty ? game.ncaaGameID : ncaaId

                        guard foStats.total > 0 else {
                            if resolvedNCAAId != game.ncaaGameID {
                                return game.updatingIDs(ncaaGameID: resolvedNCAAId)
                            }
                            return game
                        }

                        let homeIsNCAAHome = game.ncaaHomeIsESPNHome ?? true
                        let homeFO = homeIsNCAAHome ? foStats.homeFOWon : foStats.awayFOWon
                        let awayFO = homeIsNCAAHome ? foStats.awayFOWon : foStats.homeFOWon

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
                            homeFaceoffsWon: homeFO,
                            awayFaceoffsWon: awayFO,
                            totalFaceoffs: foStats.total,
                            ncaaGameID: resolvedNCAAId,
                            ncaaHomeIsESPNHome: game.ncaaHomeIsESPNHome,
                            backendContestId: game.backendContestId,
                            homeLinescores: game.homeLinescores,
                            awayLinescores: game.awayLinescores,
                            espnGameId: game.espnGameId
                        )
                    }
                }
                var results: [GameMatchup] = []
                for await result in group {
                    results.append(result)
                }
                return results
            }
            allUpdated.append(contentsOf: batchResults)
        }

        var mutable = games
        for updatedGame in allUpdated {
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

        let homeMatchDirect = fuzzyTeamMatch(aHome, bHome)
        let awayMatchDirect = fuzzyTeamMatch(aAway, bAway)
        let crossHome = fuzzyTeamMatch(aHome, bAway)
        let crossAway = fuzzyTeamMatch(aAway, bHome)

        return (homeMatchDirect && awayMatchDirect) || (crossHome && crossAway)
    }

    private func fuzzyTeamMatch(_ a: String, _ b: String) -> Bool {
        if a == b { return true }
        if a.isEmpty || b.isEmpty { return false }

        if a.contains(b) || b.contains(a) { return true }

        let aTokens = Set(a.split(separator: " ").map(String.init).filter { $0.count > 2 })
        let bTokens = Set(b.split(separator: " ").map(String.init).filter { $0.count > 2 })

        let shared = aTokens.intersection(bTokens)
        if shared.isEmpty { return false }

        let smaller = min(aTokens.count, bTokens.count)
        if smaller <= 1 {
            return shared.count >= 1 && shared.first.map { $0.count >= 4 } == true
        }
        return shared.count >= 2 || (Double(shared.count) / Double(smaller) >= 0.6)
    }

    private func normalizeTeam(_ name: String) -> String {
        var result = name.lowercased()
            .replacingOccurrences(of: "st.", with: "saint")
            .replacingOccurrences(of: "st ", with: "saint ")
            .replacingOccurrences(of: "'", with: "")
            .replacingOccurrences(of: "\u{2019}", with: "")
            .replacingOccurrences(of: "-", with: " ")
            .trimmingCharacters(in: .whitespaces)

        let aliases: [String: String] = [
            "liu": "long island",
            "liu brooklyn": "long island",
            "long island university": "long island",
            "long island universi": "long island",
            "liup": "long island",
            "umass": "massachusetts",
            "umass lowell": "umass lowell",
            "uconn": "connecticut",
            "umbc": "maryland baltimore county",
            "maryland baltimore county": "maryland baltimore county",
            "unc": "north carolina",
            "ole miss": "mississippi",
            "pitt": "pittsburgh",
            "uva": "virginia",
            "osu": "ohio state",
            "bu": "boston university",
            "njit": "new jersey tech",
            "sju": "saint josephs",
            "saint josephs": "saint josephs",
            "usafa": "air force",
            "air force falcons": "air force",
            "siena saints": "siena",
            "saint bonaventure": "saint bonaventure",
            "bonaventure": "saint bonaventure",
            "mount saint marys": "mount saint marys",
            "mt saint marys": "mount saint marys",
            "mt. saint marys": "mount saint marys",
            "hobart": "hobart",
            "hobart william smith": "hobart",
            "le moyne": "le moyne",
            "lemoyne": "le moyne",
            "merrimack warriors": "merrimack",
            "canisius golden griffins": "canisius",
            "holy cross crusaders": "holy cross",
            "stony brook seawolves": "stony brook",
            "cornell big red": "cornell",
            "dartmouth big green": "dartmouth",
            "rutgers scarlet knights": "rutgers",
            "monmouth hawks": "monmouth",
            "bellarmine knights": "bellarmine",
            "ualbany": "albany",
            "saint johns": "saint johns",
            "johns hopkins": "johns hopkins",
            "penn": "pennsylvania",
            "army west point": "army",
            "army black knights": "army",
            "navy midshipmen": "navy",
            "rpi": "rensselaer",
            "rensselaer polytechnic": "rensselaer",
            "uml": "umass lowell",
            "sbu": "stony brook",
            "uri": "rhode island",
            "sacred heart pioneers": "sacred heart",
            "wagner seahawks": "wagner",
            "detroit mercy": "detroit",
            "detroit mercy titans": "detroit",
            "loyola maryland": "loyola",
            "loyola md": "loyola",
            "umass amherst": "massachusetts",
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

    private func mergeWithBackendScores(primary: [GameMatchup], backend: [GameMatchup]) -> [GameMatchup] {
        guard !backend.isEmpty else { return primary }

        var result = primary

        for backendGame in backend {
            if let idx = result.firstIndex(where: { matchTeamNames($0, backendGame) }) {
                let existing = result[idx]
                let backendHasScore = !backendGame.homeScore.isEmpty && !backendGame.awayScore.isEmpty
                let existingHasScore = !existing.homeScore.isEmpty && !existing.awayScore.isEmpty
                let backendMoreAdvanced = bestGameState(ncaa: backendGame.gameState, espn: existing.gameState) == backendGame.gameState && backendGame.gameState != existing.gameState

                if (!existingHasScore && backendHasScore) || backendMoreAdvanced {
                    let state = bestGameState(ncaa: backendGame.gameState, espn: existing.gameState)
                    result[idx] = GameMatchup(
                        id: existing.id,
                        homeTeam: existing.homeTeam,
                        awayTeam: existing.awayTeam,
                        homeScore: backendHasScore ? backendGame.homeScore : existing.homeScore,
                        awayScore: backendHasScore ? backendGame.awayScore : existing.awayScore,
                        homeColor: existing.homeColor,
                        awayColor: existing.awayColor,
                        homeRecord: existing.homeRecord.isEmpty ? backendGame.homeRecord : existing.homeRecord,
                        awayRecord: existing.awayRecord.isEmpty ? backendGame.awayRecord : existing.awayRecord,
                        homeRank: existing.homeRank,
                        awayRank: existing.awayRank,
                        gameState: state,
                        startTime: existing.startTime,
                        currentPeriod: existing.currentPeriod,
                        contestClock: existing.contestClock,
                        finalMessage: state == "final" ? (existing.finalMessage.isEmpty ? backendGame.finalMessage : existing.finalMessage) : existing.finalMessage,
                        homeConference: existing.homeConference,
                        awayConference: existing.awayConference,
                        homeFaceoffsWon: max(existing.homeFaceoffsWon, backendGame.homeFaceoffsWon),
                        awayFaceoffsWon: max(existing.awayFaceoffsWon, backendGame.awayFaceoffsWon),
                        totalFaceoffs: max(existing.totalFaceoffs, backendGame.totalFaceoffs),
                        ncaaGameID: existing.ncaaGameID ?? backendGame.ncaaGameID,
                        ncaaHomeIsESPNHome: existing.ncaaHomeIsESPNHome,
                        backendContestId: existing.backendContestId ?? backendGame.backendContestId,
                        homeLinescores: existing.homeLinescores ?? backendGame.homeLinescores,
                        awayLinescores: existing.awayLinescores ?? backendGame.awayLinescores,
                        espnGameId: existing.espnGameId ?? backendGame.espnGameId
                    )
                } else {
                    let resolvedContestId = existing.backendContestId ?? backendGame.backendContestId
                    let resolvedNCAAId = existing.ncaaGameID ?? backendGame.ncaaGameID
                    if resolvedContestId != existing.backendContestId || resolvedNCAAId != existing.ncaaGameID {
                        result[idx] = existing.updatingIDs(
                            ncaaGameID: resolvedNCAAId,
                            backendContestId: resolvedContestId
                        )
                    }
                }
            } else {
                let alreadyExists = result.contains { matchTeamNames($0, backendGame) }
                if !alreadyExists {
                    result.append(backendGame)
                }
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
