import SwiftUI

nonisolated struct ScoreboardResponse: Codable, Sendable {
    let games: [GameWrapper]
}

nonisolated struct GameWrapper: Codable, Sendable {
    let game: ScoreboardGame
}

nonisolated struct ScoreboardGame: Codable, Sendable, Identifiable {
    var id: String { contestID ?? gameID }
    let gameID: String
    let away: ScoreboardTeam
    let home: ScoreboardTeam
    let title: String
    let startTime: String
    let startDate: String
    let gameState: String
    let currentPeriod: String
    let contestClock: String
    let finalMessage: String
    let url: String?

    var contestID: String? {
        guard let url, !url.isEmpty else { return nil }
        let parts = url.split(separator: "/")
        if let last = parts.last, let _ = Int(last) {
            return String(last)
        }
        return nil
    }
}

nonisolated struct ScoreboardTeam: Codable, Sendable {
    let score: String
    let names: TeamNames
    let winner: Bool
    let rank: String
    let conferences: [TeamConference]
}

nonisolated struct TeamNames: Codable, Sendable {
    let char6: String
    let short: String
    let seo: String
}

nonisolated struct TeamConference: Codable, Sendable {
    let conferenceName: String
    let conferenceSeo: String
}

nonisolated struct GameDetailResponse: Codable, Sendable {
    let contests: [ContestDetail]
}

nonisolated struct ContestDetail: Codable, Sendable {
    let id: String
    let gameState: String?
    let startTime: String?
    let startTimeEpoch: Int?
    let hasBoxscore: Bool?
    let hasTeamStats: Bool?
    let hasPbp: Bool?
    let clock: String?
    let currentPeriod: String?
    let finalMessage: String?
    let statusCodeDisplay: String?
    let teams: [ContestTeam]?
    let linescores: [NCAAlinescore]?

    var normalizedGameState: String {
        let raw = (statusCodeDisplay ?? gameState ?? "pre").lowercased()
        switch raw {
        case "f", "final": return "final"
        case "i", "live", "in": return "live"
        default: return "pre"
        }
    }
}

nonisolated struct ContestTeam: Codable, Sendable {
    let teamId: String
    let isHome: Bool
    let color: String?
    let seoname: String?
    let nameShort: String?
    let name6Char: String?
    let teamRank: String?
    let score: Int?
    let record: String?
    let isWinner: Bool?
}

nonisolated struct LineScore: Codable, Sendable {
    let teamId: String?
    let periods: [String]?
}

nonisolated struct NCAAlinescore: Codable, Sendable {
    let period: String?
    let home: String?
    let visit: String?
}

nonisolated struct BoxscoreResponse: Codable, Sendable {
    let status: String?
    let period: String?
    let teams: [BoxscoreTeamInfo]?
    let teamBoxscore: [BoxscoreDetails]?
}

nonisolated struct TeamStatsResponse: Codable, Sendable {
    let teams: [TeamStatsTeamInfo]?
    let teamBoxscore: [TeamStatsBoxscore]?
}

nonisolated struct TeamStatsTeamInfo: Codable, Sendable {
    let teamId: String
    let isHome: Bool
    let nameShort: String
    let color: String?
}

nonisolated struct TeamStatsBoxscore: Codable, Sendable {
    let teamId: Int
    let teamStats: TeamLacrosseStats?
}

nonisolated struct TeamLacrosseStats: Sendable {
    let shots: String?
    let shotsOnGoal: String?
    let faceoffsWon: String?
    let faceoffsLost: String?
    let groundBalls: String?
    let turnovers: String?
    let clears: String?
    let clearAttempts: String?
    let goalie: LacrosseGoalieStats?
}

extension TeamLacrosseStats: Codable {
    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        shots = try? container.decode(String.self, forKey: .shots)
        shotsOnGoal = try? container.decode(String.self, forKey: .shotsOnGoal)
        faceoffsWon = try? container.decode(String.self, forKey: .faceoffsWon)
        faceoffsLost = try? container.decode(String.self, forKey: .faceoffsLost)
        groundBalls = try? container.decode(String.self, forKey: .groundBalls)
        turnovers = try? container.decode(String.self, forKey: .turnovers)
        clears = try? container.decode(String.self, forKey: .clears)
        clearAttempts = try? container.decode(String.self, forKey: .clearAttempts)
        goalie = try? container.decode(LacrosseGoalieStats.self, forKey: .goalie)
    }

    private enum CodingKeys: String, CodingKey {
        case shots, shotsOnGoal, faceoffsWon, faceoffsLost, groundBalls
        case turnovers, clears, clearAttempts, goalie
    }
}

nonisolated struct PlayByPlayResponse: Codable, Sendable {
    let periods: [PlayByPlayPeriod]?
    let teams: [PlayByPlayTeam]?
}

nonisolated struct PlayByPlayTeam: Codable, Sendable {
    let teamId: String
    let nameShort: String
    let name6Char: String
}

nonisolated struct PlayByPlayPeriod: Codable, Sendable {
    let periodNumber: Int
    let playbyplayStats: [PlayByPlayStat]?
}

nonisolated struct PlayByPlayStat: Codable, Sendable {
    let teamId: FlexibleInt?
    let plays: [PlayByPlayEntry]?
}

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

nonisolated struct PlayByPlayEntry: Codable, Sendable {
    let playText: String?
}

nonisolated struct BoxscoreTeamInfo: Codable, Sendable {
    let teamId: String
    let isHome: Bool?
    let nameShort: String
    let color: String?
}

nonisolated struct BoxscoreDetails: Codable, Sendable {
    let teamId: Int
    let playerStats: [PlayerStatsLacrosse]?
    let teamStats: BoxscoreTeamStats?
}

nonisolated struct LacrosseGoalieStats: Sendable {
    let saves: String?
    let goalsAllowed: String?
    let minutesPlayed: String?
}

extension LacrosseGoalieStats: Codable {
    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        saves = try? container.decode(String.self, forKey: .saves)
        goalsAllowed = try? container.decode(String.self, forKey: .goalsAllowed)
        minutesPlayed = try? container.decode(String.self, forKey: .minutesPlayed)
    }

    private enum CodingKeys: String, CodingKey {
        case saves, goalsAllowed, minutesPlayed
    }
}

nonisolated struct BoxscoreTeamStats: Sendable {
    let shots: String?
    let shotsOnGoal: String?
    let faceoffsWon: String?
    let faceoffsLost: String?
    let groundBalls: String?
    let turnovers: String?
    let clears: String?
    let clearAttempts: String?
    let goalie: LacrosseGoalieStats?
}

extension BoxscoreTeamStats: Codable {
    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        shots = try? container.decode(String.self, forKey: .shots)
        shotsOnGoal = try? container.decode(String.self, forKey: .shotsOnGoal)
        faceoffsWon = try? container.decode(String.self, forKey: .faceoffsWon)
        faceoffsLost = try? container.decode(String.self, forKey: .faceoffsLost)
        groundBalls = try? container.decode(String.self, forKey: .groundBalls)
        turnovers = try? container.decode(String.self, forKey: .turnovers)
        clears = try? container.decode(String.self, forKey: .clears)
        clearAttempts = try? container.decode(String.self, forKey: .clearAttempts)
        goalie = try? container.decode(LacrosseGoalieStats.self, forKey: .goalie)
    }

    private enum CodingKeys: String, CodingKey {
        case shots, shotsOnGoal, faceoffsWon, faceoffsLost, groundBalls
        case turnovers, clears, clearAttempts, goalie
    }
}

nonisolated struct PlayerGoalieStats: Sendable {
    let saves: String
    let goalsAllowed: String
    let minutesPlayed: String
}

extension PlayerGoalieStats: Codable {
    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        saves = (try? container.decode(String.self, forKey: .saves)) ?? "0"
        goalsAllowed = (try? container.decode(String.self, forKey: .goalsAllowed)) ?? "0"
        minutesPlayed = (try? container.decode(String.self, forKey: .minutesPlayed)) ?? "0"
    }

    private enum CodingKeys: String, CodingKey {
        case saves, goalsAllowed, minutesPlayed
    }
}

nonisolated struct PlayerStatsLacrosse: Sendable {
    let firstName: String
    let lastName: String
    let position: String
    let number: Int
    let starter: Bool
    let groundBalls: String
    let drawControls: String
    let goals: String
    let assists: String
    let shots: String
    let shotsOnGoal: String
    let turnovers: String
    let causedTurnovers: String
    let goalie: PlayerGoalieStats?
}

extension PlayerStatsLacrosse: Codable {
    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        firstName = (try? container.decode(String.self, forKey: .firstName)) ?? ""
        lastName = (try? container.decode(String.self, forKey: .lastName)) ?? ""
        position = (try? container.decode(String.self, forKey: .position)) ?? ""
        starter = (try? container.decode(Bool.self, forKey: .starter)) ?? false
        groundBalls = (try? container.decode(String.self, forKey: .groundBalls)) ?? "0"
        drawControls = (try? container.decode(String.self, forKey: .drawControls)) ?? "0"
        goals = (try? container.decode(String.self, forKey: .goals)) ?? "0"
        assists = (try? container.decode(String.self, forKey: .assists)) ?? "0"
        shots = (try? container.decode(String.self, forKey: .shots)) ?? "0"
        shotsOnGoal = (try? container.decode(String.self, forKey: .shotsOnGoal)) ?? "0"
        turnovers = (try? container.decode(String.self, forKey: .turnovers)) ?? "0"
        causedTurnovers = (try? container.decode(String.self, forKey: .causedTurnovers)) ?? "0"
        goalie = try? container.decode(PlayerGoalieStats.self, forKey: .goalie)
        if let intNum = try? container.decode(Int.self, forKey: .number) {
            number = intNum
        } else if let strNum = try? container.decode(String.self, forKey: .number), let parsed = Int(strNum) {
            number = parsed
        } else {
            number = 0
        }
    }

    private enum CodingKeys: String, CodingKey {
        case firstName, lastName, position, number, starter
        case groundBalls, drawControls, goals, assists, shots, shotsOnGoal
        case turnovers, causedTurnovers, goalie
    }
}

nonisolated struct GameMatchup: Identifiable, Sendable {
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
    var ncaaGameID: String?
    var ncaaHomeIsESPNHome: Bool?
    var backendContestId: String?
    var homeLinescores: [String]?
    var awayLinescores: [String]?
    var espnGameId: String?

    func updatingIDs(ncaaGameID: String? = nil, backendContestId: String? = nil, espnGameId: String? = nil) -> GameMatchup {
        GameMatchup(
            id: id, homeTeam: homeTeam, awayTeam: awayTeam,
            homeScore: homeScore, awayScore: awayScore,
            homeColor: homeColor, awayColor: awayColor,
            homeRecord: homeRecord, awayRecord: awayRecord,
            homeRank: homeRank, awayRank: awayRank,
            gameState: gameState, startTime: startTime,
            currentPeriod: currentPeriod, contestClock: contestClock,
            finalMessage: finalMessage,
            homeConference: homeConference, awayConference: awayConference,
            homeFaceoffsWon: homeFaceoffsWon, awayFaceoffsWon: awayFaceoffsWon,
            totalFaceoffs: totalFaceoffs,
            ncaaGameID: ncaaGameID ?? self.ncaaGameID,
            ncaaHomeIsESPNHome: ncaaHomeIsESPNHome,
            backendContestId: backendContestId ?? self.backendContestId,
            homeLinescores: homeLinescores,
            awayLinescores: awayLinescores,
            espnGameId: espnGameId ?? self.espnGameId
        )
    }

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

nonisolated struct FaceoffPlayer: Identifiable, Sendable {
    let id: String
    let name: String
    let number: Int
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
