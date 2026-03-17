import SwiftUI
import UserNotifications

@Observable
@MainActor
class GameAlertService {
    var followedGameIDs: Set<String> = []
    var showPermissionPrompt: Bool = false

    private var lastKnownScores: [String: (home: Int, away: Int)] = [:]
    private var lastKnownPeriods: [String: String] = [:]
    private var lastKnownClocks: [String: String] = [:]
    private var notifiedQuarterEnds: [String: Set<String>] = [:]
    private let storageKey = "followedGameIDs"

    private let baseURL: String = {
        let configURL = Config.EXPO_PUBLIC_RORK_API_BASE_URL
        if !configURL.isEmpty {
            return configURL
        }
        if let url = ProcessInfo.processInfo.environment["EXPO_PUBLIC_RORK_API_BASE_URL"], !url.isEmpty {
            return url
        }
        return ""
    }()

    init() {
        if let saved = UserDefaults.standard.array(forKey: storageKey) as? [String] {
            followedGameIDs = Set(saved)
        }
    }

    func isFollowing(_ gameID: String) -> Bool {
        followedGameIDs.contains(gameID)
    }

    func toggleFollow(for game: GameMatchup, pushService: PushNotificationService?) {
        if followedGameIDs.contains(game.id) {
            followedGameIDs.remove(game.id)
            lastKnownScores.removeValue(forKey: game.id)
            lastKnownPeriods.removeValue(forKey: game.id)
            lastKnownClocks.removeValue(forKey: game.id)
            notifiedQuarterEnds.removeValue(forKey: game.id)
            Task { await unsubscribeFromBackend(gameId: game.id, pushService: pushService) }
        } else {
            followedGameIDs.insert(game.id)
            let homeScore = Int(game.homeScore) ?? 0
            let awayScore = Int(game.awayScore) ?? 0
            lastKnownScores[game.id] = (homeScore, awayScore)
            lastKnownPeriods[game.id] = game.currentPeriod
            Task { await ensurePermissionsAndSubscribe(game: game, pushService: pushService) }
        }
        persist()
    }

    private func ensurePermissionsAndSubscribe(game: GameMatchup, pushService: PushNotificationService?) async {
        guard let pushService else { return }

        let settings = await UNUserNotificationCenter.current().notificationSettings()
        if settings.authorizationStatus == .notDetermined {
            await pushService.requestPermission()
            for _ in 0..<10 {
                if !pushService.deviceToken.isEmpty { break }
                try? await Task.sleep(for: .seconds(0.3))
            }
        } else if settings.authorizationStatus == .denied {
            showPermissionPrompt = true
            return
        }

        await subscribeToBackend(game: game, pushService: pushService)
    }

    private func subscribeToBackend(game: GameMatchup, pushService: PushNotificationService?) async {
        guard let pushService, !pushService.deviceToken.isEmpty else { return }
        guard !baseURL.isEmpty else { return }

        let url = URL(string: "\(baseURL)/api/trpc/gameAlerts.subscribeToGame")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let payload: [String: Any] = [
            "json": [
                "deviceToken": pushService.deviceToken,
                "gameId": game.id,
                "homeTeam": game.homeTeam,
                "awayTeam": game.awayTeam
            ]
        ]

        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: payload)
            let (_, _) = try await URLSession.shared.data(for: request)
        } catch {}
    }

    private func unsubscribeFromBackend(gameId: String, pushService: PushNotificationService?) async {
        guard let pushService, !pushService.deviceToken.isEmpty else { return }
        guard !baseURL.isEmpty else { return }

        let url = URL(string: "\(baseURL)/api/trpc/gameAlerts.unsubscribeFromGame")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let payload: [String: Any] = [
            "json": [
                "deviceToken": pushService.deviceToken,
                "gameId": gameId
            ]
        ]

        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: payload)
            let (_, _) = try await URLSession.shared.data(for: request)
        } catch {}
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
                lastKnownClocks.removeValue(forKey: id)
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

                if homeScored > 0 {
                    sendGoalNotification(game: newGame, scoringTeam: newGame.homeTeam, newScore: "\(newAway) - \(newHome)", goalsScored: homeScored, isCrunchTime: isInFinalMinutes(newGame))
                }
                if awayScored > 0 {
                    sendGoalNotification(game: newGame, scoringTeam: newGame.awayTeam, newScore: "\(newAway) - \(newHome)", goalsScored: awayScored, isCrunchTime: isInFinalMinutes(newGame))
                }
            }

            if newGame.isFinal && !(lastKnownPeriods[newGame.id] == "FINAL") {
                sendFinalScoreNotification(game: newGame)
            } else if newGame.isLive {
                let oldClock = lastKnownClocks[newGame.id] ?? ""
                let newClock = newGame.contestClock.trimmingCharacters(in: .whitespaces)
                let periodChanged = !newGame.currentPeriod.isEmpty && newGame.currentPeriod != oldPeriod && !oldPeriod.isEmpty
                let clockHitZero = isClockAtZero(newClock) && !isClockAtZero(oldClock) && !newGame.currentPeriod.isEmpty

                if periodChanged {
                    let endedPeriod = detectQuarterEnd(oldPeriod: oldPeriod, newPeriod: newGame.currentPeriod, clock: newGame.contestClock)
                    if let ended = endedPeriod {
                        var notified = notifiedQuarterEnds[newGame.id] ?? []
                        if !notified.contains(ended) {
                            notified.insert(ended)
                            notifiedQuarterEnds[newGame.id] = notified
                            sendQuarterEndNotification(game: newGame, endedPeriod: ended, score: "\(newAway) - \(newHome)")
                        }
                    }
                } else if clockHitZero {
                    let currentPeriod = newGame.currentPeriod
                    var notified = notifiedQuarterEnds[newGame.id] ?? []
                    if !notified.contains(currentPeriod) {
                        notified.insert(currentPeriod)
                        notifiedQuarterEnds[newGame.id] = notified
                        sendQuarterEndNotification(game: newGame, endedPeriod: currentPeriod, score: "\(newAway) - \(newHome)")
                    }
                }
            }

            lastKnownScores[newGame.id] = (newHome, newAway)
            lastKnownPeriods[newGame.id] = newGame.isFinal ? "FINAL" : newGame.currentPeriod
            lastKnownClocks[newGame.id] = newGame.contestClock.trimmingCharacters(in: .whitespaces)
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

    private func isClockAtZero(_ clock: String) -> Bool {
        let trimmed = clock.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty { return false }
        if trimmed == "0:00" || trimmed == "00:00" || trimmed == "0" { return true }
        let parts = trimmed.split(separator: ":").compactMap { Int($0) }
        if parts.count == 2 { return parts[0] == 0 && parts[1] == 0 }
        if parts.count == 1 { return parts[0] == 0 }
        return false
    }

    private func detectQuarterEnd(oldPeriod: String, newPeriod: String, clock: String) -> String? {
        let old = oldPeriod.lowercased().trimmingCharacters(in: .whitespaces)
        let new = newPeriod.lowercased().trimmingCharacters(in: .whitespaces)
        guard old != new, !old.isEmpty else { return nil }

        let periodNames = [
            "1st", "2nd", "3rd", "4th", "ot",
            "1st quarter", "2nd quarter", "3rd quarter", "4th quarter",
            "q1", "q2", "q3", "q4",
            "1st qtr", "2nd qtr", "3rd qtr", "4th qtr",
            "1st period", "2nd period", "3rd period", "4th period",
            "overtime"
        ]
        let oldIsPeriod = periodNames.contains(where: { old.contains($0) })

        if oldIsPeriod {
            return oldPeriod
        }
        return nil
    }

    private func sendGoalNotification(game: GameMatchup, scoringTeam: String, newScore: String, goalsScored: Int, isCrunchTime: Bool = false) {
        let title = "\(game.awayTeam) vs \(game.homeTeam)"
        let crunchPrefix = isCrunchTime ? "🚨 " : ""
        let goalText = goalsScored > 1 ? "\(goalsScored) goals" : "GOAL"
        let periodInfo = game.currentPeriod.isEmpty ? "" : " (\(game.currentPeriod))"
        let body = "\(crunchPrefix)\(scoringTeam) \(goalText)! Score: \(newScore)\(periodInfo)"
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
