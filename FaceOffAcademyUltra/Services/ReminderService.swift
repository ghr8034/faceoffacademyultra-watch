import Foundation
import UserNotifications
import WidgetKit

@Observable
@MainActor
class ReminderService {
    var reminders: [TechniqueReminder] = []
    
    private let shared = UserDefaults(suiteName: "group.app.rork.faceoffacademyultra-clone2")
    private let remindersKey = "techniqueReminders"
    
    init() {
        loadReminders()
    }
    
    func loadReminders() {
        if let data = shared?.data(forKey: remindersKey),
           let decoded = try? JSONDecoder().decode([TechniqueReminder].self, from: data) {
            reminders = decoded
        }
    }
    
    func saveReminder(_ reminder: TechniqueReminder) {
        if let index = reminders.firstIndex(where: { $0.id == reminder.id }) {
            reminders[index] = reminder
        } else {
            reminders.append(reminder)
        }
        persistAndSync()
        scheduleNotification(for: reminder)
    }
    
    func deleteReminder(_ reminder: TechniqueReminder) {
        reminders.removeAll { $0.id == reminder.id }
        cancelNotification(for: reminder)
        persistAndSync()
    }
    
    func toggleReminder(_ reminder: TechniqueReminder) {
        guard let index = reminders.firstIndex(where: { $0.id == reminder.id }) else { return }
        reminders[index].isEnabled.toggle()
        if reminders[index].isEnabled {
            scheduleNotification(for: reminders[index])
        } else {
            cancelNotification(for: reminders[index])
        }
        persistAndSync()
    }
    
    private func persistAndSync() {
        if let data = try? JSONEncoder().encode(reminders) {
            shared?.set(data, forKey: remindersKey)
        }
        syncWidgetData()
        WidgetCenter.shared.reloadTimelines(ofKind: "FOAReminderWidget")
    }
    
    private func syncWidgetData() {
        let activeReminders = reminders.filter(\.isEnabled)
        let todayWeekday = Calendar.current.component(.weekday, from: Date())
        let todayReminders = activeReminders.filter { $0.daysOfWeek.contains(todayWeekday) }
        
        if let next = todayReminders.sorted(by: { $0.reminderTime < $1.reminderTime }).first {
            shared?.set(next.technique.rawValue, forKey: "widget_reminderTechnique")
            shared?.set(next.technique.icon, forKey: "widget_reminderIcon")
            shared?.set(next.technique.tip, forKey: "widget_reminderTip")
            shared?.set(next.reminderTime.timeIntervalSince1970, forKey: "widget_reminderTime")
        } else if let first = activeReminders.first {
            shared?.set(first.technique.rawValue, forKey: "widget_reminderTechnique")
            shared?.set(first.technique.icon, forKey: "widget_reminderIcon")
            shared?.set(first.technique.tip, forKey: "widget_reminderTip")
            shared?.set(first.reminderTime.timeIntervalSince1970, forKey: "widget_reminderTime")
        } else {
            shared?.removeObject(forKey: "widget_reminderTechnique")
            shared?.removeObject(forKey: "widget_reminderIcon")
            shared?.removeObject(forKey: "widget_reminderTip")
            shared?.removeObject(forKey: "widget_reminderTime")
        }
        shared?.set(activeReminders.count, forKey: "widget_reminderCount")
    }
    
    private func scheduleNotification(for reminder: TechniqueReminder) {
        guard reminder.isEnabled else { return }
        let center = UNUserNotificationCenter.current()
        
        cancelNotification(for: reminder)
        
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: reminder.reminderTime)
        let minute = calendar.component(.minute, from: reminder.reminderTime)
        
        for weekday in reminder.daysOfWeek {
            var dateComponents = DateComponents()
            dateComponents.hour = hour
            dateComponents.minute = minute
            dateComponents.weekday = weekday
            
            let content = UNMutableNotificationContent()
            content.title = "Time to Train: \(reminder.technique.rawValue)"
            content.body = reminder.technique.tip
            content.sound = .default
            
            let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
            let request = UNNotificationRequest(
                identifier: "\(reminder.id.uuidString)-\(weekday)",
                content: content,
                trigger: trigger
            )
            center.add(request)
        }
    }
    
    private func cancelNotification(for reminder: TechniqueReminder) {
        let center = UNUserNotificationCenter.current()
        let ids = (1...7).map { "\(reminder.id.uuidString)-\($0)" }
        center.removePendingNotificationRequests(withIdentifiers: ids)
    }
    
    func requestNotificationPermission() async {
        let center = UNUserNotificationCenter.current()
        _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
    }
}
