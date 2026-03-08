import SwiftUI
import UserNotifications

@Observable
@MainActor
class GameAlertService {
    var followedGameIDs: Set<String> = []

    private var lastKnownScores: [String: (home: Int, away: Int)] = [:]
    private var lastKnownPeriods: [String: String] = [:]
    private var notifiedQuarterEnds: [String: Set<String>] = [:]
    private let storageKey = "followedGameIDs"

    init() {
        if let saved = UserDefaults.standard.array(forKey: storageKey) as? [String] {
            followedGameIDs = Set(saved)
        }
    }

    func isFollowing(_ gameID: String) -> Bool {
        followedGameIDs.contains(gameID)
    }

    func toggleFollow(for game: GameMatchup) {
        if followedGameIDs.contains(game.id) {
            followedGameIDs.remove(game.id)
            lastKnownScores.removeValue(forKey: game.id)
            lastKnownPeriods.removeValue(forKey: game.id)
            notifiedQuarterEnds.removeValue(forKey: game.id)
        } else {
            followedGameIDs.insert(game.id)
            let homeScore = Int(game.homeScore) ?? 0
            let awayScore = Int(game.awayScore) ?? 0
            lastKnownScores[game.id] = (homeScore, awayScore)
            lastKnownPeriods[game.id] = game.currentPeriod
        }
        persist()
    }

    func cleanupFinishedGames(_ games: [GameMatchup]) {
        let activeIDs = Set(games.filter { $0.isLive || $0.isUpcoming }.map(\.id))
        let toRemove = followedGameIDs.subtracting(activeIDs)
        for id in toRemove {
            let game = games.first { $0.id == id }
            if game?.isFinal == true {
                followedGameIDs.remove(id)
                lastKnownScores.removeValue(forKey: id)
                lastKnownPeriods.removeValue(forKey: id)
                notifiedQuarterEnds.removeValue(forKey: id)
            }
        }
        if !toRemove.isEmpty { persist() }
    }

    func processUpdates(oldGames: [GameMatchup], newGames: [GameMatchup]) {
        for newGame in newGames {
            guard followedGameIDs.contains(newGame.id) else { continue }
            guard newGame.isLive || newGame.isFinal else { continue }

            let newHome = Int(newGame.homeScore) ?? 0
            let newAway = Int(newGame.awayScore) ?? 0
            let oldScores = lastKnownScores[newGame.id]
            let oldPeriod = lastKnownPeriods[newGame.id] ?? ""

            if let old = oldScores {
                let homeScored = newHome - old.home
                let awayScored = newAway - old.away

                if homeScored > 0 && isInFinalMinutes(newGame) {
                    sendGoalNotification(game: newGame, scoringTeam: newGame.homeTeam, newScore: "\(newAway) - \(newHome)", goalsScored: homeScored)
                }
                if awayScored > 0 && isInFinalMinutes(newGame) {
                    sendGoalNotification(game: newGame, scoringTeam: newGame.awayTeam, newScore: "\(newAway) - \(newHome)", goalsScored: awayScored)
                }
            }

            if newGame.isFinal && !(lastKnownPeriods[newGame.id] == "FINAL") {
                sendFinalScoreNotification(game: newGame)
            } else if !newGame.currentPeriod.isEmpty && newGame.currentPeriod != oldPeriod {
                let endedPeriod = detectQuarterEnd(oldPeriod: oldPeriod, newPeriod: newGame.currentPeriod, clock: newGame.contestClock)
                if let ended = endedPeriod {
                    var notified = notifiedQuarterEnds[newGame.id] ?? []
                    if !notified.contains(ended) {
                        notified.insert(ended)
                        notifiedQuarterEnds[newGame.id] = notified
                        sendQuarterEndNotification(game: newGame, endedPeriod: ended, score: "\(newAway) - \(newHome)")
                    }
                }
            }

            lastKnownScores[newGame.id] = (newHome, newAway)
            lastKnownPeriods[newGame.id] = newGame.isFinal ? "FINAL" : newGame.currentPeriod
        }
    }

    private func isInFinalMinutes(_ game: GameMatchup) -> Bool {
        guard game.isLive else { return false }
        let period = game.currentPeriod.lowercased()
        let isFourthOrOT = period.contains("4") || period.contains("ot") || period.contains("overtime")
        guard isFourthOrOT else { return false }

        let clock = game.contestClock.trimmingCharacters(in: .whitespaces)
        guard !clock.isEmpty else { return true }
        let parts = clock.split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2 else { return true }
        let totalSeconds = parts[0] * 60 + parts[1]
        return totalSeconds <= 300
    }

    private func detectQuarterEnd(oldPeriod: String, newPeriod: String, clock: String) -> String? {
        let old = oldPeriod.lowercased().trimmingCharacters(in: .whitespaces)
        let new = newPeriod.lowercased().trimmingCharacters(in: .whitespaces)
        guard old != new, !old.isEmpty else { return nil }

        let periodNames = ["1st", "2nd", "3rd", "4th", "ot", "1st quarter", "2nd quarter", "3rd quarter", "4th quarter", "q1", "q2", "q3", "q4", "1st qtr", "2nd qtr", "3rd qtr", "4th qtr"]
        let oldIsPeriod = periodNames.contains(where: { old.contains($0) })
        let newIsPeriod = periodNames.contains(where: { new.contains($0) })

        if oldIsPeriod && newIsPeriod {
            return oldPeriod
        }
        return nil
    }

    private func sendGoalNotification(game: GameMatchup, scoringTeam: String, newScore: String, goalsScored: Int) {
        let title = "\(game.awayTeam) vs \(game.homeTeam)"
        let goalText = goalsScored > 1 ? "\(goalsScored) goals" : "GOAL"
        let body = "\(scoringTeam) \(goalText)! Score: \(newScore)"
        scheduleLocal(id: "goal-\(game.id)-\(Date().timeIntervalSince1970)", title: title, body: body)
    }

    private func sendQuarterEndNotification(game: GameMatchup, endedPeriod: String, score: String) {
        let title = "\(game.awayTeam) vs \(game.homeTeam)"
        let body = "End of \(endedPeriod) — Score: \(score)"
        scheduleLocal(id: "quarter-\(game.id)-\(endedPeriod)", title: title, body: body)
    }

    private func sendFinalScoreNotification(game: GameMatchup) {
        let title = "\(game.awayTeam) vs \(game.homeTeam)"
        let body = "Final Score: \(game.awayScore) - \(game.homeScore)"
        scheduleLocal(id: "final-\(game.id)", title: title, body: body)
    }

    private func scheduleLocal(id: String, title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)

        UNUserNotificationCenter.current().add(request)
    }

    private func persist() {
        UserDefaults.standard.set(Array(followedGameIDs), forKey: storageKey)
    }
}
