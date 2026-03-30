import SwiftUI

@Observable
@MainActor
class GameDayViewModel {
    var matchups: [GameMatchup] = []
    var selectedGame: GameMatchup?
    var faceoffPlayers: [FaceoffPlayer] = []
    var isLoading: Bool = false
    var isLoadingFaceoff: Bool = false
    var isLoadingFaceoffStats: Bool = false
    var errorMessage: String?
    var lastUpdated: Date?
    var selectedDate: Date = Date()
    var selectedDivision: NCAADivision = .d1

    private let service = GameDayService()
    private var refreshTask: Task<Void, Never>?
    private var faceoffTask: Task<Void, Never>?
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
        let now = Date()
        let year = Calendar.current.component(.year, from: now)
        let month = Calendar.current.component(.month, from: now)
        let seasonYear = month >= 8 ? year + 1 : year
        var components = DateComponents()
        components.year = seasonYear
        components.month = 2
        components.day = 1
        let startDate = Calendar.current.date(from: components) ?? now
        return startDate > now ? Calendar.current.date(from: DateComponents(year: seasonYear - 1, month: 2, day: 1)) ?? now : startDate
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
        faceoffTask?.cancel()
        matchups = []
        errorMessage = nil
        Task { await loadMatchups() }
    }

    func startAutoRefresh() {
        refreshTask?.cancel()
        refreshTask = Task {
            await loadMatchups()
            var backoffSeconds: Double = 60
            while !Task.isCancelled {
                // Adaptive polling: 60s if live games, 300s otherwise
                let hasLiveGames = matchups.contains { $0.isLive }
                let interval = hasLiveGames ? 60.0 : 300.0
                // Add jitter (±10s) to prevent thundering herd
                let jitter = Double.random(in: -10...10)
                try? await Task.sleep(for: .seconds(max(30, interval + jitter)))
                if !Task.isCancelled && isToday {
                    do {
                        await loadMatchups()
                        backoffSeconds = 60 // reset on success
                    }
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
            let results = try await service.fetchMatchups(for: dateToFetch, division: selectedDivision, includeFaceoffs: false)
            if matchups.isEmpty || results.count != matchups.count || !resultsMatch(results) {
                matchups = results
            } else {
                mergeUpdates(from: results)
            }
            lastUpdated = Date()
            isLoading = false

            backfillFaceoffStats(for: matchups, cacheKey: key)
        } catch {
            if matchups.isEmpty {
                errorMessage = "No games found for this date."
            }
            isLoading = false
        }
    }

    private func backfillFaceoffStats(for games: [GameMatchup], cacheKey key: String) {
        faceoffTask?.cancel()
        let needsFaceoffs = games.filter { $0.gameState == "live" || $0.gameState == "final" }
        guard !needsFaceoffs.isEmpty else {
            if !isToday { matchupCache[key] = matchups }
            return
        }

        isLoadingFaceoffStats = true
        faceoffTask = Task {
            let maxConcurrent = 6
            for batchStart in stride(from: 0, to: needsFaceoffs.count, by: maxConcurrent) {
                guard !Task.isCancelled else { return }
                let batchEnd = min(batchStart + maxConcurrent, needsFaceoffs.count)
                let batch = Array(needsFaceoffs[batchStart..<batchEnd])

                let updated = await withTaskGroup(of: GameMatchup.self) { group in
                    for game in batch {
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

                guard !Task.isCancelled else { return }
                for updatedGame in updated {
                    if let idx = matchups.firstIndex(where: { $0.id == updatedGame.id }) {
                        if matchups[idx] != updatedGame {
                            matchups[idx] = updatedGame
                        }
                        if selectedGame?.id == updatedGame.id {
                            selectedGame = updatedGame
                        }
                    }
                }
            }

            isLoadingFaceoffStats = false
            if !isToday {
                matchupCache[key] = matchups
            }
        }
    }

    func loadFaceoffPlayers(for game: GameMatchup) async {
        let showLoading = faceoffPlayers.isEmpty
        if showLoading { isLoadingFaceoff = true }
        let newPlayers = await service.fetchFaceoffPlayers(gameID: game.id, teams: nil)
        if newPlayers.map(\.id) != faceoffPlayers.map(\.id) ||
           newPlayers.map(\.faceoffsWon) != faceoffPlayers.map(\.faceoffsWon) ||
           newPlayers.map(\.faceoffsLost) != faceoffPlayers.map(\.faceoffsLost) {
            faceoffPlayers = newPlayers
        }
        isLoadingFaceoff = false
    }

    func selectGame(_ game: GameMatchup) {
        if let latest = matchups.first(where: { $0.id == game.id }) {
            selectedGame = latest
        } else {
            selectedGame = game
        }
        Task {
            await loadFaceoffPlayers(for: game)
        }
    }

    func clearSelection() {
        selectedGame = nil
        faceoffPlayers = []
    }

    func switchDivision(to division: NCAADivision) {
        guard division != selectedDivision else { return }
        selectedDivision = division
        clearSelection()
        matchups = []
        Task { await loadMatchups() }
    }

    private func resultsMatch(_ results: [GameMatchup]) -> Bool {
        for result in results {
            guard let existing = matchups.first(where: { $0.id == result.id }) else {
                return false
            }
            if existing != result { return false }
        }
        return true
    }

    private func mergeUpdates(from results: [GameMatchup]) {
        for result in results {
            if let idx = matchups.firstIndex(where: { $0.id == result.id }) {
                if matchups[idx] != result {
                    matchups[idx] = result
                }
            }
        }
    }
}
