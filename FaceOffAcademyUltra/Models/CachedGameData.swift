import SwiftUI

nonisolated struct CachedMatchup: Codable, Sendable {
    let id: String
    let homeTeam: String
    let awayTeam: String
    let homeScore: String
    let awayScore: String
    let homeColorHex: String
    let awayColorHex: String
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
    let ncaaGameID: String?
    let ncaaHomeIsESPNHome: Bool?
    let backendContestId: String?
    let homeLinescores: [String]?
    let awayLinescores: [String]?
}

nonisolated struct CachedFaceoffPlayer: Codable, Sendable {
    let id: String
    let name: String
    let number: Int
    let teamName: String
    let teamColorHex: String
    let groundBalls: Int
    let faceoffsWon: Int
    let faceoffsLost: Int
    let position: String
}

nonisolated struct CachedTeamBoxscore: Codable, Sendable {
    let id: String
    let teamName: String
    let teamColorHex: String
    let isHome: Bool
    let players: [CachedPlayerBoxscore]
    let goalies: [CachedGoalieBoxscore]
    let teamLevelStats: CachedTeamLevelStats?
}

nonisolated struct CachedPlayerBoxscore: Codable, Sendable {
    let id: String
    let firstName: String
    let lastName: String
    let number: Int
    let position: String
    let isStarter: Bool
    let goals: Int
    let assists: Int
    let shots: Int
    let shotsOnGoal: Int
    let groundBalls: Int
    let turnovers: Int
    let causedTurnovers: Int
}

nonisolated struct CachedGoalieBoxscore: Codable, Sendable {
    let id: String
    let firstName: String
    let lastName: String
    let number: Int
    let saves: Int
    let goalsAllowed: Int
}

nonisolated struct CachedTeamLevelStats: Codable, Sendable {
    let goals: Int?
    let shots: Int?
    let shotsOnGoal: Int?
    let groundBalls: Int?
    let turnovers: Int?
    let saves: Int?
    let faceoffsWon: Int?
    let faceoffsLost: Int?
    let clears: Int?
    let clearAttempts: Int?
}

nonisolated struct CachedScoreboardDay: Codable, Sendable {
    let matchups: [CachedMatchup]
    let cachedAt: Date
}

nonisolated struct CachedGameDetail: Codable, Sendable {
    let gameId: String
    let faceoffPlayers: [CachedFaceoffPlayer]
    let teamBoxscores: [CachedTeamBoxscore]
    let cachedAt: Date
}
