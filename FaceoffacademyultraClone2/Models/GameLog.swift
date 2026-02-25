import Foundation

nonisolated struct GameLog: Codable, Identifiable, Sendable {
    let id: UUID
    var date: Date
    var opponent: String
    var faceoffAttempts: Int
    var faceoffsWon: Int
    var goals: Int
    var assists: Int
    var groundBalls: Int
    var notes: String

    var faceoffsLost: Int { faceoffAttempts - faceoffsWon }
    var faceoffPercentage: Double {
        guard faceoffAttempts > 0 else { return 0 }
        return (Double(faceoffsWon) / Double(faceoffAttempts)) * 100
    }
    var points: Int { goals + assists }

    init(
        id: UUID = UUID(),
        date: Date = Date(),
        opponent: String = "",
        faceoffAttempts: Int = 0,
        faceoffsWon: Int = 0,
        goals: Int = 0,
        assists: Int = 0,
        groundBalls: Int = 0,
        notes: String = ""
    ) {
        self.id = id
        self.date = date
        self.opponent = opponent
        self.faceoffAttempts = faceoffAttempts
        self.faceoffsWon = faceoffsWon
        self.goals = goals
        self.assists = assists
        self.groundBalls = groundBalls
        self.notes = notes
    }
}

nonisolated struct Season: Codable, Identifiable, Sendable {
    let id: UUID
    let year: Int
    var games: [GameLog]

    var totalFaceoffAttempts: Int { games.reduce(0) { $0 + $1.faceoffAttempts } }
    var totalFaceoffsWon: Int { games.reduce(0) { $0 + $1.faceoffsWon } }
    var totalFaceoffsLost: Int { totalFaceoffAttempts - totalFaceoffsWon }
    var totalGoals: Int { games.reduce(0) { $0 + $1.goals } }
    var totalAssists: Int { games.reduce(0) { $0 + $1.assists } }
    var totalGroundBalls: Int { games.reduce(0) { $0 + $1.groundBalls } }
    var totalPoints: Int { totalGoals + totalAssists }
    var faceoffPercentage: Double {
        guard totalFaceoffAttempts > 0 else { return 0 }
        return (Double(totalFaceoffsWon) / Double(totalFaceoffAttempts)) * 100
    }

    init(id: UUID = UUID(), year: Int, games: [GameLog] = []) {
        self.id = id
        self.year = year
        self.games = games
    }
}
