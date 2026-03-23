import SwiftUI
import WidgetKit

@Observable
@MainActor
class StorageService {
    var sessions: [DrillSession] = []
    var profile: UserProfile = UserProfile()
    var savedSettings: DrillSettings = DrillSettings()

    private let sessionsKey = "drillSessions"
    private let profileKey = "userProfile"
    private let settingsKey = "drillSettings"
    private let shared = UserDefaults(suiteName: "group.app.rork.faceoffacademyultra-clone2")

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

    func clearAllData() {
        sessions = []
        profile = UserProfile()
        savedSettings = DrillSettings()
        UserDefaults.standard.removeObject(forKey: sessionsKey)
        UserDefaults.standard.removeObject(forKey: profileKey)
        UserDefaults.standard.removeObject(forKey: settingsKey)
        syncWidget()
    }

    private func syncWidget() {
        let weekAgo = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
        let weekSessions = sessions.filter { $0.date > weekAgo }.count
        shared?.set(profile.totalReps, forKey: "widget_totalReps")
        shared?.set(Int(profile.totalPracticeMinutes), forKey: "widget_totalMinutes")
        shared?.set(sessions.count, forKey: "widget_totalSessions")
        shared?.set(weekSessions, forKey: "widget_weekSessions")
        WidgetCenter.shared.reloadAllTimelines()
    }
}
