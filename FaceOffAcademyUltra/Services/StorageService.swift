import SwiftUI

@Observable
@MainActor
class StorageService {
    var sessions: [DrillSession] = []
    var profile: UserProfile = UserProfile()
    var savedSettings: DrillSettings = DrillSettings()

    private let sessionsKey = "drillSessions"
    private let profileKey = "userProfile"
    private let settingsKey = "drillSettings"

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
    }

    func saveSession(_ session: DrillSession) {
        sessions.insert(session, at: 0)
        profile.totalReps += session.completedReps
        profile.totalPracticeMinutes += session.durationSeconds / 60.0
        persistSessions()
        persistProfile()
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
}
