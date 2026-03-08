import WidgetKit
import SwiftUI
import Foundation

nonisolated struct FOAReminderEntry: TimelineEntry {
    let date: Date
    let technique: String
    let icon: String
    let tip: String
    let reminderTime: Date?
    let reminderCount: Int
    let isEmpty: Bool
}

nonisolated struct FOAReminderProvider: TimelineProvider {
    private let shared = UserDefaults(suiteName: "group.app.rork.faceoffacademy")

    func placeholder(in context: Context) -> FOAReminderEntry {
        FOAReminderEntry(date: .now, technique: "Clamp", icon: "hand.raised.fill", tip: "Focus on getting ball stop to the ball", reminderTime: nil, reminderCount: 3, isEmpty: false)
    }

    func getSnapshot(in context: Context, completion: @escaping (FOAReminderEntry) -> Void) {
        completion(readEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<FOAReminderEntry>) -> Void) {
        let entry = readEntry()
        let nextUpdate = Calendar.current.date(byAdding: .hour, value: 1, to: Date())!
        completion(Timeline(entries: [entry], policy: .after(nextUpdate)))
    }

    private func readEntry() -> FOAReminderEntry {
        let technique = shared?.string(forKey: "widget_reminderTechnique")
        let icon = shared?.string(forKey: "widget_reminderIcon") ?? "bell.fill"
        let tip = shared?.string(forKey: "widget_reminderTip") ?? ""
        let count = shared?.integer(forKey: "widget_reminderCount") ?? 0
        let timeInterval = shared?.double(forKey: "widget_reminderTime")
        let reminderTime = timeInterval.map { $0 > 0 ? Date(timeIntervalSince1970: $0) : nil } ?? nil

        if let technique {
            return FOAReminderEntry(date: .now, technique: technique, icon: icon, tip: tip, reminderTime: reminderTime, reminderCount: count, isEmpty: false)
        }
        return FOAReminderEntry(date: .now, technique: "", icon: "bell.fill", tip: "", reminderTime: nil, reminderCount: 0, isEmpty: true)
    }
}

struct FOAReminderSmallView: View {
    let entry: FOAReminderEntry

    var body: some View {
        if entry.isEmpty {
            emptyView
        } else {
            activeView
        }
    }

    private var emptyView: some View {
        VStack(spacing: 8) {
            Image(systemName: "bell.badge.fill")
                .font(.title)
                .foregroundStyle(.orange.opacity(0.5))

            Text("Set a Reminder")
                .font(.caption.bold())
                .foregroundStyle(.white.opacity(0.7))

            Text("Open app to add\ntechnique reminders")
                .font(.system(size: 9))
                .foregroundStyle(.white.opacity(0.35))
                .multilineTextAlignment(.center)
        }
        .containerBackground(for: .widget) {
            Color(red: 0.08, green: 0.08, blue: 0.10)
        }
    }

    private var activeView: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Image(systemName: "bell.fill")
                    .font(.system(size: 9))
                    .foregroundStyle(.orange)
                Text("REMINDER")
                    .font(.system(size: 8, weight: .heavy))
                    .foregroundStyle(.orange)
            }

            Spacer()

            Image(systemName: entry.icon)
                .font(.title2)
                .foregroundStyle(.orange)

            Text(entry.technique)
                .font(.system(.callout, design: .rounded).bold())
                .foregroundStyle(.white)
                .lineLimit(1)

            Spacer()

            if let time = entry.reminderTime {
                Text(time, style: .time)
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.4))
            }
        }
        .containerBackground(for: .widget) {
            Color(red: 0.08, green: 0.08, blue: 0.10)
        }
    }
}

struct FOAReminderMediumView: View {
    let entry: FOAReminderEntry

    var body: some View {
        if entry.isEmpty {
            emptyMediumView
        } else {
            activeMediumView
        }
    }

    private var emptyMediumView: some View {
        HStack(spacing: 16) {
            Image(systemName: "bell.badge.fill")
                .font(.largeTitle)
                .foregroundStyle(.orange.opacity(0.4))

            VStack(alignment: .leading, spacing: 4) {
                Text("No Reminders Set")
                    .font(.headline)
                    .foregroundStyle(.white.opacity(0.7))
                Text("Open app to set daily technique reminders")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.35))
            }

            Spacer()
        }
        .containerBackground(for: .widget) {
            Color(red: 0.08, green: 0.08, blue: 0.10)
        }
    }

    private var activeMediumView: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 5) {
                    Image(systemName: "bell.fill")
                        .font(.system(size: 9))
                        .foregroundStyle(.orange)
                    Text("TODAY'S FOCUS")
                        .font(.system(size: 8, weight: .heavy))
                        .foregroundStyle(.orange)
                }

                Spacer()

                Image(systemName: entry.icon)
                    .font(.title)
                    .foregroundStyle(.orange)

                Text(entry.technique)
                    .font(.system(.title3, design: .rounded).bold())
                    .foregroundStyle(.white)

                if let time = entry.reminderTime {
                    Text(time, style: .time)
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.4))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .leading, spacing: 8) {
                Text("TIP")
                    .font(.system(size: 8, weight: .heavy))
                    .foregroundStyle(.orange.opacity(0.6))

                Text(entry.tip)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.6))
                    .italic()
                    .lineLimit(3)

                Spacer()

                HStack(spacing: 4) {
                    Image(systemName: "repeat")
                        .font(.system(size: 9))
                    Text("\(entry.reminderCount) active")
                        .font(.system(size: 9, weight: .semibold))
                }
                .foregroundStyle(.white.opacity(0.3))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 12)
        }
        .containerBackground(for: .widget) {
            Color(red: 0.08, green: 0.08, blue: 0.10)
        }
    }
}

struct FOAReminderWidget: Widget {
    let kind: String = "FOAReminderWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: FOAReminderProvider()) { entry in
            FOAReminderWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("BYO Training Program")
        .description("Daily reminders to work on faceoff techniques.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct FOAReminderWidgetEntryView: View {
    @Environment(\.widgetFamily) var family
    let entry: FOAReminderEntry

    var body: some View {
        switch family {
        case .systemSmall:
            FOAReminderSmallView(entry: entry)
        default:
            FOAReminderMediumView(entry: entry)
        }
    }
}
