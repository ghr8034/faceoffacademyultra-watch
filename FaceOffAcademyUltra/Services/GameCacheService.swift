import SwiftUI

class GameCacheService {
    private let cacheDir: URL
    private let scoreboardDir: URL
    private let gameDetailDir: URL

    init() {
        let fm = FileManager.default
        let base = fm.urls(for: .cachesDirectory, in: .userDomainMask).first!.appendingPathComponent("GameCache", isDirectory: true)
        cacheDir = base
        scoreboardDir = base.appendingPathComponent("scoreboards", isDirectory: true)
        gameDetailDir = base.appendingPathComponent("details", isDirectory: true)
        try? fm.createDirectory(at: scoreboardDir, withIntermediateDirectories: true)
        try? fm.createDirectory(at: gameDetailDir, withIntermediateDirectories: true)
    }

    private func scoreboardFile(dateKey: String) -> URL {
        scoreboardDir.appendingPathComponent("\(dateKey).json")
    }

    private func gameDetailFile(gameId: String) -> URL {
        gameDetailDir.appendingPathComponent("\(gameId).json")
    }

    func loadCachedScoreboard(dateKey: String) -> CachedScoreboardDay? {
        let url = scoreboardFile(dateKey: dateKey)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(CachedScoreboardDay.self, from: data)
    }

    func cacheScoreboard(dateKey: String, matchups: [GameMatchup]) {
        let allFinal = matchups.allSatisfy { $0.isFinal }
        guard allFinal && !matchups.isEmpty else { return }

        let cached = CachedScoreboardDay(
            matchups: matchups.map { toCachedMatchup($0) },
            cachedAt: Date()
        )
        guard let data = try? JSONEncoder().encode(cached) else { return }
        try? data.write(to: scoreboardFile(dateKey: dateKey), options: .atomic)
    }

    func loadCachedGameDetail(gameId: String) -> CachedGameDetail? {
        let url = gameDetailFile(gameId: gameId)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(CachedGameDetail.self, from: data)
    }

    func cacheGameDetail(gameId: String, faceoffPlayers: [FaceoffPlayer], teamBoxscores: [TeamBoxscoreDisplay]) {
        guard !faceoffPlayers.isEmpty || !teamBoxscores.isEmpty else { return }

        let cached = CachedGameDetail(
            gameId: gameId,
            faceoffPlayers: faceoffPlayers.map { toCachedFaceoffPlayer($0) },
            teamBoxscores: teamBoxscores.map { toCachedTeamBoxscore($0) },
            cachedAt: Date()
        )
        guard let data = try? JSONEncoder().encode(cached) else { return }
        try? data.write(to: gameDetailFile(gameId: gameId), options: .atomic)
    }

    func restoreMatchups(from cached: CachedScoreboardDay) -> [GameMatchup] {
        cached.matchups.map { fromCachedMatchup($0) }
    }

    func restoreFaceoffPlayers(from cached: CachedGameDetail) -> [FaceoffPlayer] {
        cached.faceoffPlayers.map { fromCachedFaceoffPlayer($0) }
    }

    func restoreTeamBoxscores(from cached: CachedGameDetail) -> [TeamBoxscoreDisplay] {
        cached.teamBoxscores.map { fromCachedTeamBoxscore($0) }
    }

    func clearOldCache(olderThan days: Int = 30) {
        let cutoff = Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date()
        let fm = FileManager.default
        for dir in [scoreboardDir, gameDetailDir] {
            guard let files = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.contentModificationDateKey]) else { continue }
            for file in files {
                guard let attrs = try? file.resourceValues(forKeys: [.contentModificationDateKey]),
                      let modified = attrs.contentModificationDate,
                      modified < cutoff else { continue }
                try? fm.removeItem(at: file)
            }
        }
    }

    private func hexFromColor(_ color: Color) -> String {
        let resolved = UIColor(color)
        var r: CGFloat = 0; var g: CGFloat = 0; var b: CGFloat = 0; var a: CGFloat = 0
        resolved.getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "#%02X%02X%02X", Int(r * 255), Int(g * 255), Int(b * 255))
    }

    private func colorFromHex(_ hex: String) -> Color {
        var sanitized = hex.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "#", with: "")
        if sanitized.count != 6 { sanitized = "888888" }
        var rgb: UInt64 = 0
        Scanner(string: sanitized).scanHexInt64(&rgb)
        return Color(
            red: Double((rgb & 0xFF0000) >> 16) / 255.0,
            green: Double((rgb & 0x00FF00) >> 8) / 255.0,
            blue: Double(rgb & 0x0000FF) / 255.0
        )
    }

    private func toCachedMatchup(_ m: GameMatchup) -> CachedMatchup {
        CachedMatchup(
            id: m.id, homeTeam: m.homeTeam, awayTeam: m.awayTeam,
            homeScore: m.homeScore, awayScore: m.awayScore,
            homeColorHex: hexFromColor(m.homeColor), awayColorHex: hexFromColor(m.awayColor),
            homeRecord: m.homeRecord, awayRecord: m.awayRecord,
            homeRank: m.homeRank, awayRank: m.awayRank,
            gameState: m.gameState, startTime: m.startTime,
            currentPeriod: m.currentPeriod, contestClock: m.contestClock,
            finalMessage: m.finalMessage,
            homeConference: m.homeConference, awayConference: m.awayConference,
            homeFaceoffsWon: m.homeFaceoffsWon, awayFaceoffsWon: m.awayFaceoffsWon,
            totalFaceoffs: m.totalFaceoffs,
            ncaaGameID: m.ncaaGameID, ncaaHomeIsESPNHome: m.ncaaHomeIsESPNHome,
            backendContestId: m.backendContestId,
            homeLinescores: m.homeLinescores, awayLinescores: m.awayLinescores
        )
    }

    private func fromCachedMatchup(_ c: CachedMatchup) -> GameMatchup {
        GameMatchup(
            id: c.id, homeTeam: c.homeTeam, awayTeam: c.awayTeam,
            homeScore: c.homeScore, awayScore: c.awayScore,
            homeColor: colorFromHex(c.homeColorHex), awayColor: colorFromHex(c.awayColorHex),
            homeRecord: c.homeRecord, awayRecord: c.awayRecord,
            homeRank: c.homeRank, awayRank: c.awayRank,
            gameState: c.gameState, startTime: c.startTime,
            currentPeriod: c.currentPeriod, contestClock: c.contestClock,
            finalMessage: c.finalMessage,
            homeConference: c.homeConference, awayConference: c.awayConference,
            homeFaceoffsWon: c.homeFaceoffsWon, awayFaceoffsWon: c.awayFaceoffsWon,
            totalFaceoffs: c.totalFaceoffs,
            ncaaGameID: c.ncaaGameID, ncaaHomeIsESPNHome: c.ncaaHomeIsESPNHome,
            backendContestId: c.backendContestId,
            homeLinescores: c.homeLinescores, awayLinescores: c.awayLinescores
        )
    }

    private func toCachedFaceoffPlayer(_ p: FaceoffPlayer) -> CachedFaceoffPlayer {
        CachedFaceoffPlayer(
            id: p.id, name: p.name, number: p.number,
            teamName: p.teamName, teamColorHex: hexFromColor(p.teamColor),
            groundBalls: p.groundBalls, faceoffsWon: p.faceoffsWon,
            faceoffsLost: p.faceoffsLost, position: p.position
        )
    }

    private func fromCachedFaceoffPlayer(_ c: CachedFaceoffPlayer) -> FaceoffPlayer {
        FaceoffPlayer(
            id: c.id, name: c.name, number: c.number,
            teamName: c.teamName, teamColor: colorFromHex(c.teamColorHex),
            groundBalls: c.groundBalls, faceoffsWon: c.faceoffsWon,
            faceoffsLost: c.faceoffsLost, position: c.position
        )
    }

    private func toCachedTeamBoxscore(_ t: TeamBoxscoreDisplay) -> CachedTeamBoxscore {
        CachedTeamBoxscore(
            id: t.id, teamName: t.teamName, teamColorHex: hexFromColor(t.teamColor),
            isHome: t.isHome,
            players: t.players.map {
                CachedPlayerBoxscore(
                    id: $0.id, firstName: $0.firstName, lastName: $0.lastName,
                    number: $0.number, position: $0.position, isStarter: $0.isStarter,
                    goals: $0.goals, assists: $0.assists, shots: $0.shots,
                    shotsOnGoal: $0.shotsOnGoal, groundBalls: $0.groundBalls,
                    turnovers: $0.turnovers, causedTurnovers: $0.causedTurnovers
                )
            },
            goalies: t.goalies.map {
                CachedGoalieBoxscore(
                    id: $0.id, firstName: $0.firstName, lastName: $0.lastName,
                    number: $0.number, saves: $0.saves, goalsAllowed: $0.goalsAllowed
                )
            },
            teamLevelStats: t.teamLevelStats.map {
                CachedTeamLevelStats(
                    goals: $0.goals, shots: $0.shots, shotsOnGoal: $0.shotsOnGoal,
                    groundBalls: $0.groundBalls, turnovers: $0.turnovers, saves: $0.saves,
                    faceoffsWon: $0.faceoffsWon, faceoffsLost: $0.faceoffsLost,
                    clears: $0.clears, clearAttempts: $0.clearAttempts
                )
            }
        )
    }

    private func fromCachedTeamBoxscore(_ c: CachedTeamBoxscore) -> TeamBoxscoreDisplay {
        TeamBoxscoreDisplay(
            id: c.id, teamName: c.teamName, teamColor: colorFromHex(c.teamColorHex),
            isHome: c.isHome,
            players: c.players.map {
                PlayerBoxscoreDisplay(
                    id: $0.id, firstName: $0.firstName, lastName: $0.lastName,
                    number: $0.number, position: $0.position, isStarter: $0.isStarter,
                    goals: $0.goals, assists: $0.assists, shots: $0.shots,
                    shotsOnGoal: $0.shotsOnGoal, groundBalls: $0.groundBalls,
                    turnovers: $0.turnovers, causedTurnovers: $0.causedTurnovers
                )
            },
            goalies: c.goalies.map {
                GoalieBoxscoreDisplay(
                    id: $0.id, firstName: $0.firstName, lastName: $0.lastName,
                    number: $0.number, saves: $0.saves, goalsAllowed: $0.goalsAllowed
                )
            },
            teamLevelStats: c.teamLevelStats.map {
                TeamLevelStats(
                    goals: $0.goals, shots: $0.shots, shotsOnGoal: $0.shotsOnGoal,
                    groundBalls: $0.groundBalls, turnovers: $0.turnovers, saves: $0.saves,
                    faceoffsWon: $0.faceoffsWon, faceoffsLost: $0.faceoffsLost,
                    clears: $0.clears, clearAttempts: $0.clearAttempts
                )
            }
        )
    }
}
