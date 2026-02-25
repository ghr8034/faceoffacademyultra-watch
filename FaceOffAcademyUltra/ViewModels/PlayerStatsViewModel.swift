import SwiftUI

@Observable
@MainActor
class PlayerStatsViewModel {
    var seasons: [Season] = []
    var selectedSeasonIndex: Int = 0

    private let storageKey = "playerSeasons"

    var currentSeason: Season? {
        guard !seasons.isEmpty, selectedSeasonIndex < seasons.count else { return nil }
        return seasons[selectedSeasonIndex]
    }

    init() {
        loadSeasons()
        if seasons.isEmpty {
            let currentYear = Calendar.current.component(.year, from: Date())
            seasons.append(Season(year: currentYear))
            persistSeasons()
        }
    }

    func addSeason(year: Int) {
        guard !seasons.contains(where: { $0.year == year }) else { return }
        seasons.append(Season(year: year))
        seasons.sort { $0.year > $1.year }
        if let idx = seasons.firstIndex(where: { $0.year == year }) {
            selectedSeasonIndex = idx
        }
        persistSeasons()
    }

    func addGame(_ game: GameLog, toSeasonAt index: Int) {
        guard index < seasons.count else { return }
        seasons[index].games.append(game)
        seasons[index].games.sort { $0.date > $1.date }
        persistSeasons()
    }

    func updateGame(_ game: GameLog, inSeasonAt index: Int) {
        guard index < seasons.count else { return }
        if let gameIdx = seasons[index].games.firstIndex(where: { $0.id == game.id }) {
            seasons[index].games[gameIdx] = game
            persistSeasons()
        }
    }

    func deleteGame(at offsets: IndexSet, inSeasonAt index: Int) {
        guard index < seasons.count else { return }
        seasons[index].games.remove(atOffsets: offsets)
        persistSeasons()
    }

    func deleteSeason(at index: Int) {
        guard index < seasons.count else { return }
        seasons.remove(at: index)
        if selectedSeasonIndex >= seasons.count {
            selectedSeasonIndex = max(0, seasons.count - 1)
        }
        persistSeasons()
    }

    private func loadSeasons() {
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode([Season].self, from: data) {
            seasons = decoded.sorted { $0.year > $1.year }
        }
    }

    private func persistSeasons() {
        if let data = try? JSONEncoder().encode(seasons) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }
}
