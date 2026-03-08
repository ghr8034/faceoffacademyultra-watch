import Foundation

nonisolated struct LeaderboardEntry: Codable, Identifiable, Sendable {
    let id: UUID
    let userEmail: String
    let userName: String
    let state: String
    let playerLevel: String
    let totalReps: Int
    let totalMinutes: Double
    let totalSessions: Int
    let lastActive: Date?
    let foWins: Int
    let foAttempts: Int
    let groundBalls: Int
    let goals: Int
    let assists: Int
    let highlightLink1: String
    let highlightLink2: String
    let highlightLink3: String

    var foPercentage: Double {
        guard foAttempts > 0 else { return 0 }
        return (Double(foWins) / Double(foAttempts)) * 100
    }

    nonisolated enum CodingKeys: String, CodingKey {
        case id
        case userEmail = "user_email"
        case userName = "user_name"
        case state
        case playerLevel = "player_level"
        case totalReps = "total_reps"
        case totalMinutes = "total_minutes"
        case totalSessions = "total_sessions"
        case lastActive = "last_active"
        case foWins = "fo_wins"
        case foAttempts = "fo_attempts"
        case groundBalls = "ground_balls"
        case goals
        case assists
        case highlightLink1 = "highlight_link_1"
        case highlightLink2 = "highlight_link_2"
        case highlightLink3 = "highlight_link_3"
    }

    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        userEmail = try container.decode(String.self, forKey: .userEmail)
        userName = try container.decode(String.self, forKey: .userName)
        state = try container.decode(String.self, forKey: .state)
        playerLevel = try container.decodeIfPresent(String.self, forKey: .playerLevel) ?? ""
        totalReps = try container.decode(Int.self, forKey: .totalReps)
        totalMinutes = try container.decode(Double.self, forKey: .totalMinutes)
        totalSessions = try container.decode(Int.self, forKey: .totalSessions)
        lastActive = try container.decodeIfPresent(Date.self, forKey: .lastActive)
        foWins = try container.decodeIfPresent(Int.self, forKey: .foWins) ?? 0
        foAttempts = try container.decodeIfPresent(Int.self, forKey: .foAttempts) ?? 0
        groundBalls = try container.decodeIfPresent(Int.self, forKey: .groundBalls) ?? 0
        goals = try container.decodeIfPresent(Int.self, forKey: .goals) ?? 0
        assists = try container.decodeIfPresent(Int.self, forKey: .assists) ?? 0
        highlightLink1 = try container.decodeIfPresent(String.self, forKey: .highlightLink1) ?? ""
        highlightLink2 = try container.decodeIfPresent(String.self, forKey: .highlightLink2) ?? ""
        highlightLink3 = try container.decodeIfPresent(String.self, forKey: .highlightLink3) ?? ""
    }
}
