import SwiftUI
import WidgetKit

@Observable
@MainActor
class StorageService {
    var sessions: [DrillSession] = []
    var profile: UserProfile = UserProfile()
    var savedSettings: DrillSettings = DrillSettings()
    var handSpeedSessions: [HandSpeedSession] = []

    private let sessionsKey = "drillSessions"
    private let profileKey = "userProfile"
    private let settingsKey = "drillSettings"
    private let handSpeedKey = "handSpeedSessions"
    private let defaults = UserDefaults.standard

    init() {
        loadAll()
    }

    func loadAll() {
        if let data = UserDefaults.standard.data(forKey: sessionsKey),
           let decoded = try? JSONDecoder().decode([DrillSession].self, from: data) {
            sessions = decoded
        }
        if let data = UserDefaults.standard.data(forKey: profileKey),
           let decoded = try? JSONDecoder().decode(UserProfile.self, from: data) {
            profile = decoded
        }
        if let data = UserDefaults.standard.data(forKey: settingsKey),
           let decoded = try? JSONDecoder().decode(DrillSettings.self, from: data) {
            savedSettings = decoded
        }
        if let data = UserDefaults.standard.data(forKey: handSpeedKey),
           let decoded = try? JSONDecoder().decode([HandSpeedSession].self, from: data) {
            handSpeedSessions = decoded
        }
        syncWidget()
    }

    func saveSession(_ session: DrillSession) {
        sessions.insert(session, at: 0)
        profile.totalReps += session.completedReps
        profile.totalPracticeMinutes += session.durationSeconds / 60.0
        persistSessions()
        persistProfile()
        syncWidget()
    }

    func saveSettings(_ settings: DrillSettings) {
        savedSettings = settings
        if let data = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(data, forKey: settingsKey)
        }
    }

    func saveProfile(_ newProfile: UserProfile) {
        profile = newProfile
        persistProfile()
    }

    func deleteSession(at offsets: IndexSet) {
        sessions.remove(atOffsets: offsets)
        persistSessions()
    }

    func persistSessionsAfterDelete() {
        persistSessions()
        syncWidget()
    }

    private func persistSessions() {
        if let data = try? JSONEncoder().encode(sessions) {
            UserDefaults.standard.set(data, forKey: sessionsKey)
        }
    }

    private func persistProfile() {
        if let data = try? JSONEncoder().encode(profile) {
            UserDefaults.standard.set(data, forKey: profileKey)
        }
    }

    func saveHandSpeedSession(_ session: HandSpeedSession) {
        handSpeedSessions.insert(session, at: 0)
        persistHandSpeedSessions()
    }

    var recentReactionTimes: [ReactionTimeResult] {
        handSpeedSessions
            .flatMap(\.validResults)
            .prefix(10)
            .map { $0 }
    }

    var bestReactionTimeMs: Double? {
        handSpeedSessions.compactMap(\.bestMs).min()
    }

    var averageReactionTimeMs: Double? {
        let allValid = handSpeedSessions.flatMap(\.validResults)
        guard !allValid.isEmpty else { return nil }
        return allValid.map(\.reactionTimeMs).reduce(0, +) / Double(allValid.count)
    }

    private func persistHandSpeedSessions() {
        if let data = try? JSONEncoder().encode(handSpeedSessions) {
            UserDefaults.standard.set(data, forKey: handSpeedKey)
        }
    }

    func clearAllData() {
        sessions = []
        profile = UserProfile()
        savedSettings = DrillSettings()
        handSpeedSessions = []
        UserDefaults.standard.removeObject(forKey: sessionsKey)
        UserDefaults.standard.removeObject(forKey: profileKey)
        UserDefaults.standard.removeObject(forKey: settingsKey)
        UserDefaults.standard.removeObject(forKey: handSpeedKey)
        syncWidget()
    }

    private func syncWidget() {
        let weekAgo = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
        let weekSessions = sessions.filter { $0.date > weekAgo }.count
        defaults.set(profile.totalReps, forKey: "widget_totalReps")
        defaults.set(Int(profile.totalPracticeMinutes), forKey: "widget_totalMinutes")
        defaults.set(sessions.count, forKey: "widget_totalSessions")
        defaults.set(weekSessions, forKey: "widget_weekSessions")
        WidgetCenter.shared.reloadAllTimelines()
    }
}
