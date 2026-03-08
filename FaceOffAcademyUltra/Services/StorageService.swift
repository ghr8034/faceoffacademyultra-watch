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
    private let dailyDateKey = "dailyStatsDate"
    private let dailyRepsKey = "dailyReps"
    private let dailyMinutesKey = "dailyMinutes"
    private let dailySessionsKey = "dailySessions"

    var todayReps: Int = 0
    var todayMinutes: Double = 0
    var todaySessions: Int = 0
    private let shared = UserDefaults(suiteName: "group.app.rork.faceoffacademy")

    init() {
        loadAll()
        loadDailyStats()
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
        addDailyStats(reps: session.completedReps, minutes: session.durationSeconds / 60.0)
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

    private func loadDailyStats() {
        let today = Calendar.current.startOfDay(for: Date())
        let storedDate = UserDefaults.standard.object(forKey: dailyDateKey) as? Date ?? .distantPast
        if Calendar.current.isDate(storedDate, inSameDayAs: today) {
            todayReps = UserDefaults.standard.integer(forKey: dailyRepsKey)
            todayMinutes = UserDefaults.standard.double(forKey: dailyMinutesKey)
            todaySessions = UserDefaults.standard.integer(forKey: dailySessionsKey)
        } else {
            todayReps = 0
            todayMinutes = 0
            todaySessions = 0
            persistDailyStats()
        }
    }

    private func addDailyStats(reps: Int, minutes: Double) {
        let today = Calendar.current.startOfDay(for: Date())
        let storedDate = UserDefaults.standard.object(forKey: dailyDateKey) as? Date ?? .distantPast
        if !Calendar.current.isDate(storedDate, inSameDayAs: today) {
            todayReps = 0
            todayMinutes = 0
            todaySessions = 0
        }
        todayReps += reps
        todayMinutes += minutes
        todaySessions += 1
        persistDailyStats()
    }

    private func persistDailyStats() {
        let today = Calendar.current.startOfDay(for: Date())
        UserDefaults.standard.set(today, forKey: dailyDateKey)
        UserDefaults.standard.set(todayReps, forKey: dailyRepsKey)
        UserDefaults.standard.set(todayMinutes, forKey: dailyMinutesKey)
        UserDefaults.standard.set(todaySessions, forKey: dailySessionsKey)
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
