import SwiftUI

nonisolated struct TeamBoxscoreDisplay: Identifiable, Sendable {
    let id: String
    let teamName: String
    let teamColor: Color
    let isHome: Bool
    let players: [PlayerBoxscoreDisplay]
    let goalies: [GoalieBoxscoreDisplay]
    var teamLevelStats: TeamLevelStats?

    init(id: String, teamName: String, teamColor: Color, isHome: Bool, players: [PlayerBoxscoreDisplay], goalies: [GoalieBoxscoreDisplay] = [], teamLevelStats: TeamLevelStats? = nil) {
        self.id = id
        self.teamName = teamName
        self.teamColor = teamColor
        self.isHome = isHome
        self.players = players
        self.goalies = goalies
        self.teamLevelStats = teamLevelStats
    }

    var totalGoals: Int { teamLevelStats?.goals ?? players.reduce(0) { $0 + $1.goals } }
    var totalAssists: Int { players.reduce(0) { $0 + $1.assists } }
    var totalPoints: Int { totalGoals + totalAssists }
    var totalShots: Int { teamLevelStats?.shots ?? players.reduce(0) { $0 + $1.shots } }
    var totalSOG: Int { teamLevelStats?.shotsOnGoal ?? players.reduce(0) { $0 + $1.shotsOnGoal } }
    var totalGroundBalls: Int { teamLevelStats?.groundBalls ?? players.reduce(0) { $0 + $1.groundBalls } }
    var totalTurnovers: Int { teamLevelStats?.turnovers ?? players.reduce(0) { $0 + $1.turnovers } }
    var totalCausedTurnovers: Int { players.reduce(0) { $0 + $1.causedTurnovers } }
    var totalSaves: Int { teamLevelStats?.saves ?? goalies.reduce(0) { $0 + $1.saves } }
    var totalFaceoffsWon: Int { teamLevelStats?.faceoffsWon ?? 0 }
    var totalFaceoffsLost: Int { teamLevelStats?.faceoffsLost ?? 0 }
    var savePercentage: String {
        let ga = totalGoals
        let sv = totalSaves
        let total = sv + ga
        guard total > 0 else { return "-" }
        return String(format: "%.0f%%", Double(sv) / Double(total) * 100)
    }
}

nonisolated struct TeamLevelStats: Sendable {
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

nonisolated struct GoalieBoxscoreDisplay: Identifiable, Sendable {
    let id: String
    let firstName: String
    let lastName: String
    let number: Int
    let saves: Int
    let goalsAllowed: Int

    var displayName: String {
        let f = firstName.prefix(1).uppercased() + firstName.dropFirst().lowercased()
        let l = lastName.prefix(1).uppercased() + lastName.dropFirst().lowercased()
        return "\(f) \(l)"
    }

    var savePercentage: String {
        let total = saves + goalsAllowed
        guard total > 0 else { return "-" }
        return String(format: "%.1f%%", Double(saves) / Double(total) * 100)
    }
}

nonisolated struct PlayerBoxscoreDisplay: Identifiable, Sendable {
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

    var points: Int { goals + assists }
    var displayName: String {
        let f = firstName.prefix(1).uppercased() + firstName.dropFirst().lowercased()
        let l = lastName.prefix(1).uppercased() + lastName.dropFirst().lowercased()
        return "\(f) \(l)"
    }
}
