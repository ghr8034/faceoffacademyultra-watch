import SwiftUI

// MARK: - laxshop API Response Models

/// Response from action=getScores — games keyed by date string
nonisolated struct LaxScoresResponse: Codable, Sendable {
    let games: LaxGamesContainer
    let conf_standings: [LaxConfStandings]?

    enum CodingKeys: String, CodingKey {
        case games, conf_standings
    }
}

/// Games can be either a dict keyed by date or an empty array
nonisolated struct LaxGamesContainer: Codable, Sendable {
    let gamesByDate: [String: [LaxGame]]

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let dict = try? container.decode([String: [LaxGame]].self) {
            gamesByDate = dict
        } else {
            // Empty array case when no games
            _ = try? container.decode([String].self)
            gamesByDate = [:]
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(gamesByDate)
    }
}

nonisolated struct LaxConfStandings: Codable, Sendable {}

/// A single game from getScores or getLastGames
nonisolated struct LaxGame: Codable, Sendable {
    let game_id: String
    let home_name: String?
    let away_name: String?
    let home_goals: String?
    let away_goals: String?
    let home_wins: String?
    let home_losses: String?
    let away_wins: String?
    let away_losses: String?
    let home_rank: String?
    let away_rank: String?
    let game_status: String?
    let clock_status: String?
    let date: String?
    let time: String?
    let winner: String?
    let is_final: String?
    let is_started: String?
    let home_conference_id: String?
    let away_conference_id: String?
    let quarter: String?
    // Embedded team info (present in getLastGames, absent in getScores)
    let home_team: [LaxTeamInfo]?
    let away_team: [LaxTeamInfo]?
    // Additional info with top performers (present in getScores)
    let additional_info: LaxAdditionalInfo?
}

nonisolated struct LaxAdditionalInfo: Codable, Sendable {
    let players: LaxTopPerformers?
}

nonisolated struct LaxTopPerformers: Codable, Sendable {
    let goalsPlayer: LaxTopPlayer?
    let assistsPlayer: LaxTopPlayer?
    let savesPlayer: LaxTopPlayer?
}

nonisolated struct LaxTopPlayer: Codable, Sendable {
    let team_id: String?
    let name: String?
    let id: String?
    let goals: String?
    let assists: String?
    let shots_saved: String?
    let team_name: String?
}

/// Team info embedded in game objects
nonisolated struct LaxTeamInfo: Codable, Sendable {
    let team_id: String?
    let name: String
    let url_name: String?
    let conference_id: String?
    let conference_name: String?
    let main_color: String?
    let secondary_color: String?
    let wins: String?
    let losses: String?
    let rank: String?
    let faceoffs: FlexibleDouble?
    let logo_url: String?
}

/// Conference list response from action=getConferences
nonisolated struct LaxConferencesResponse: Codable, Sendable {
    let conferences: [LaxConference]
}

nonisolated struct LaxConference: Codable, Sendable {
    let label: String
    let value: String
}

// MARK: - laxshop Match Detail (action=getMatch)

nonisolated struct LaxMatchResponse: Codable, Sendable {
    let game_data: LaxGameData?
    let players: LaxPlayersData?
    let teams: LaxTeamsData?
}

nonisolated struct LaxGameData: Codable, Sendable {
    let home_name: String?
    let away_name: String?
    let home_goals: String?
    let away_goals: String?
    let clock_status: String?
    let home_rank: String?
    let away_rank: String?
    let home_wins: String?
    let home_losses: String?
    let away_wins: String?
    let away_losses: String?
}

nonisolated struct LaxPlayersData: Codable, Sendable {
    let home_stats: [LaxPlayerStat]?
    let away_stats: [LaxPlayerStat]?
}

nonisolated struct LaxPlayerStat: Codable, Sendable {
    let player_id: String?
    let name: String?
    let goals: String?
    let assists: String?
    let ground_balls: String?
    let turnovers: String?
    let caused_turnovers: String?
    let faceoffs_won: String?
    let faceoffs_taken: String?
    let shots_saved: String?
    let shots_faced: FlexibleInt?
    let shots: String?
    let array_index: FlexibleInt?
}

nonisolated struct LaxTeamsData: Codable, Sendable {
    let home_team: [LaxTeamInfo]?
    let away_team: [LaxTeamInfo]?
}

// MARK: - Flexible Type Decoders

nonisolated struct FlexibleInt: Codable, Sendable {
    let value: Int?

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let intVal = try? container.decode(Int.self) {
            value = intVal
        } else if let strVal = try? container.decode(String.self) {
            value = Int(strVal)
        } else {
            value = nil
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(value)
    }
}

nonisolated struct FlexibleDouble: Codable, Sendable {
    let value: Double?

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let dblVal = try? container.decode(Double.self) {
            value = dblVal
        } else if let strVal = try? container.decode(String.self) {
            value = Double(strVal)
        } else {
            value = nil
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(value)
    }
}

// MARK: - Team Stats (used by UI)

nonisolated struct TeamLacrosseStats: Codable, Sendable {
    let faceoffsWon: String?
    let faceoffsLost: String?
    let groundBalls: String?
    let goals: String?
    let assists: String?
    let turnovers: String?
    let causedTurnovers: String?
}

// MARK: - App UI Models (unchanged interface)

struct GameMatchup: Identifiable, Sendable, Equatable {
    static func == (lhs: GameMatchup, rhs: GameMatchup) -> Bool {
        lhs.id == rhs.id &&
        lhs.homeScore == rhs.homeScore &&
        lhs.awayScore == rhs.awayScore &&
        lhs.gameState == rhs.gameState &&
        lhs.currentPeriod == rhs.currentPeriod &&
        lhs.contestClock == rhs.contestClock &&
        lhs.homeFaceoffsWon == rhs.homeFaceoffsWon &&
        lhs.awayFaceoffsWon == rhs.awayFaceoffsWon &&
        lhs.totalFaceoffs == rhs.totalFaceoffs &&
        lhs.homeTeamStats?.goals == rhs.homeTeamStats?.goals &&
        lhs.awayTeamStats?.goals == rhs.awayTeamStats?.goals
    }

    let id: String
    let homeTeam: String
    let awayTeam: String
    let homeScore: String
    let awayScore: String
    let homeColor: Color
    let awayColor: Color
    let homeRecord: String
    let awayRecord: String
    let homeRank: String
    let awayRank: String
    let gameState: String
    let startTime: String
    let currentPeriod: String
    let contestClock: String
    let finalMessage: String
    let homeConference: String
    let awayConference: String
    let homeFaceoffsWon: Int
    let awayFaceoffsWon: Int
    let totalFaceoffs: Int
    let homeTeamStats: TeamLacrosseStats?
    let awayTeamStats: TeamLacrosseStats?

    var homeFOPercent: String {
        guard totalFaceoffs > 0 else { return "" }
        let pct = Double(homeFaceoffsWon) / Double(totalFaceoffs) * 100
        return String(format: "%.0f%%", pct)
    }

    var awayFOPercent: String {
        guard totalFaceoffs > 0 else { return "" }
        let pct = Double(awayFaceoffsWon) / Double(totalFaceoffs) * 100
        return String(format: "%.0f%%", pct)
    }

    var statusText: String {
        switch gameState {
        case "final":
            return finalMessage.isEmpty ? "FINAL" : finalMessage.uppercased()
        case "live":
            let period = currentPeriod.isEmpty ? "" : currentPeriod
            let clock = contestClock == "0:00" ? "" : contestClock
            if !period.isEmpty && !clock.isEmpty {
                return "\(period) - \(clock)"
            } else if !period.isEmpty {
                return period
            }
            return "LIVE"
        default:
            return startTime == "TBA" ? "TBA" : startTime
        }
    }

    var isLive: Bool { gameState == "live" }
    var isFinal: Bool { gameState == "final" }
    var isUpcoming: Bool { gameState == "pre" }
}

struct FaceoffPlayer: Identifiable, Sendable {
    let id: String
    let name: String
    let number: Int?
    let teamName: String
    let teamColor: Color
    let groundBalls: Int
    let faceoffsWon: Int
    let faceoffsLost: Int
    let position: String

    var faceoffPercentage: Double {
        let total = faceoffsWon + faceoffsLost
        guard total > 0 else { return 0 }
        return Double(faceoffsWon) / Double(total) * 100
    }
}
