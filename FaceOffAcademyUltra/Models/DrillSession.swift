import Foundation

nonisolated struct DrillSession: Codable, Identifiable, Sendable {
    let id: UUID
    let date: Date
    let totalReps: Int
    let completedReps: Int
    let durationSeconds: Double
    var notes: String

    init(id: UUID = UUID(), date: Date = Date(), totalReps: Int, completedReps: Int, durationSeconds: Double, notes: String = "") {
        self.id = id
        self.date = date
        self.totalReps = totalReps
        self.completedReps = completedReps
        self.durationSeconds = durationSeconds
        self.notes = notes
    }
}
