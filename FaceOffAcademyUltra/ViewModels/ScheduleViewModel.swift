import SwiftUI
import EventKit

@Observable
@MainActor
class ScheduleViewModel {
    var games: [ScheduleGame] = []
    var calendarAccessGranted: Bool = false
    var showCalendarAlert: Bool = false

    private let storageKey = "playerSchedule"
    private let eventStore = EKEventStore()

    var upcomingGames: [ScheduleGame] {
        games.filter { $0.isUpcoming }.sorted { $0.date < $1.date }
    }

    var pastGames: [ScheduleGame] {
        games.filter { !$0.isUpcoming }.sorted { $0.date > $1.date }
    }

    var nextGame: ScheduleGame? {
        upcomingGames.first
    }

    init() {
        loadGames()
        checkCalendarAccess()
    }

    func checkCalendarAccess() {
        let status = EKEventStore.authorizationStatus(for: .event)
        calendarAccessGranted = status == .fullAccess || status == .authorized
    }

    func requestCalendarAccess() async {
        do {
            let granted = try await eventStore.requestFullAccessToEvents()
            calendarAccessGranted = granted
            if !granted {
                showCalendarAlert = true
            }
        } catch {
            showCalendarAlert = true
        }
    }

    func addGame(_ game: ScheduleGame, addToCalendar: Bool) async {
        var newGame = game
        if addToCalendar && calendarAccessGranted {
            if let eventId = createCalendarEvent(for: game) {
                newGame.calendarEventId = eventId
            }
        }
        games.append(newGame)
        persistGames()
    }

    func updateGame(_ game: ScheduleGame, updateCalendar: Bool) async {
        guard let idx = games.firstIndex(where: { $0.id == game.id }) else { return }
        let oldGame = games[idx]
        var updatedGame = game

        if updateCalendar && calendarAccessGranted {
            if let oldEventId = oldGame.calendarEventId {
                removeCalendarEvent(id: oldEventId)
            }
            if let eventId = createCalendarEvent(for: game) {
                updatedGame.calendarEventId = eventId
            }
        }

        games[idx] = updatedGame
        persistGames()
    }

    func deleteGame(_ game: ScheduleGame) {
        if let eventId = game.calendarEventId, calendarAccessGranted {
            removeCalendarEvent(id: eventId)
        }
        games.removeAll { $0.id == game.id }
        persistGames()
    }

    func linkGameLog(scheduleGameId: UUID, gameLogId: UUID) {
        guard let idx = games.firstIndex(where: { $0.id == scheduleGameId }) else { return }
        games[idx].linkedGameLogId = gameLogId
        persistGames()
    }

    func syncAllToCalendar() async {
        guard calendarAccessGranted else {
            await requestCalendarAccess()
            guard calendarAccessGranted else { return }
            return
        }

        for i in games.indices {
            if games[i].calendarEventId == nil {
                if let eventId = createCalendarEvent(for: games[i]) {
                    games[i].calendarEventId = eventId
                }
            }
        }
        persistGames()
    }

    private func createCalendarEvent(for game: ScheduleGame) -> String? {
        let event = EKEvent(eventStore: eventStore)
        let homeAway = game.isHome ? "Home" : "Away"
        event.title = "🥍 \(homeAway) vs \(game.opponent)"
        event.startDate = game.date
        event.endDate = Calendar.current.date(byAdding: .hour, value: 2, to: game.date)
        event.location = game.location.isEmpty ? nil : game.location
        event.notes = game.notes.isEmpty ? nil : game.notes

        let alarm = EKAlarm(relativeOffset: -3600)
        event.addAlarm(alarm)

        event.calendar = eventStore.defaultCalendarForNewEvents

        do {
            try eventStore.save(event, span: .thisEvent)
            return event.eventIdentifier
        } catch {
            return nil
        }
    }

    private func removeCalendarEvent(id: String) {
        guard let event = eventStore.event(withIdentifier: id) else { return }
        try? eventStore.remove(event, span: .thisEvent)
    }

    private func loadGames() {
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode([ScheduleGame].self, from: data) {
            games = decoded
        }
    }

    private func persistGames() {
        if let data = try? JSONEncoder().encode(games) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }
}
