import Foundation

nonisolated struct LeaderboardEntry: Codable, Identifiable, Sendable {
    let id: UUID
    let userEmail: String
    let userName: String
    let state: String
    let totalReps: Int
    let totalMinutes: Double
    let totalSessions: Int
    let lastActive: Date?

    nonisolated enum CodingKeys: String, CodingKey {
        case id
        case userEmail = "user_email"
        case userName = "user_name"
        case state
        case totalReps = "total_reps"
        case totalMinutes = "total_minutes"
        case totalSessions = "total_sessions"
        case lastActive = "last_active"
    }
}
