import Foundation

nonisolated struct ScheduleGame: Codable, Identifiable, Hashable, Sendable {
    let id: UUID
    var opponent: String
    var isHome: Bool
    var date: Date
    var location: String
    var notes: String
    var calendarEventId: String?
    var linkedGameLogId: UUID?

    var isUpcoming: Bool {
        date > Date()
    }

    var formattedDate: String {
        date.formatted(.dateTime.weekday(.wide).month(.abbreviated).day())
    }

    var formattedTime: String {
        date.formatted(.dateTime.hour().minute())
    }

    init(
        id: UUID = UUID(),
        opponent: String = "",
        isHome: Bool = true,
        date: Date = Date(),
        location: String = "",
        notes: String = "",
        calendarEventId: String? = nil,
        linkedGameLogId: UUID? = nil
    ) {
        self.id = id
        self.opponent = opponent
        self.isHome = isHome
        self.date = date
        self.location = location
        self.notes = notes
        self.calendarEventId = calendarEventId
        self.linkedGameLogId = linkedGameLogId
    }
}
