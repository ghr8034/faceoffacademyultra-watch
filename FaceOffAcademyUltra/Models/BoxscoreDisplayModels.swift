import SwiftUI

struct TeamBoxscoreDisplay: Identifiable, Sendable {
    let id: String
    let teamName: String
    let teamColor: Color
    let isHome: Bool
    let players: [PlayerBoxscoreDisplay]

    var totalGoals: Int { players.reduce(0) { $0 + $1.goals } }
    var totalAssists: Int { players.reduce(0) { $0 + $1.assists } }
    var totalPoints: Int { totalGoals + totalAssists }
    var totalGroundBalls: Int { players.reduce(0) { $0 + $1.groundBalls } }
    var totalTurnovers: Int { players.reduce(0) { $0 + $1.turnovers } }
    var totalCausedTurnovers: Int { players.reduce(0) { $0 + $1.causedTurnovers } }
}

struct PlayerBoxscoreDisplay: Identifiable, Sendable {
    let id: String
    let firstName: String
    let lastName: String
    let number: Int
    let position: String
    let isStarter: Bool
    let goals: Int
    let assists: Int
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
