import WidgetKit
import SwiftUI
import Foundation

nonisolated struct FOAStatsEntry: TimelineEntry {
    let date: Date
    let totalReps: Int
    let totalMinutes: Int
    let totalSessions: Int
    let weekSessions: Int
}

nonisolated struct FOAProvider: TimelineProvider {
    private let shared = UserDefaults(suiteName: "group.app.rork.faceoffacademy")

    func placeholder(in context: Context) -> FOAStatsEntry {
        FOAStatsEntry(date: .now, totalReps: 250, totalMinutes: 45, totalSessions: 12, weekSessions: 3)
    }

    func getSnapshot(in context: Context, completion: @escaping (FOAStatsEntry) -> Void) {
        completion(readEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<FOAStatsEntry>) -> Void) {
        let entry = readEntry()
        let nextUpdate = Calendar.current.date(byAdding: .hour, value: 1, to: Date())!
        completion(Timeline(entries: [entry], policy: .after(nextUpdate)))
    }

    private func readEntry() -> FOAStatsEntry {
        let reps = shared?.integer(forKey: "widget_totalReps") ?? 0
        let mins = shared?.integer(forKey: "widget_totalMinutes") ?? 0
        let sessions = shared?.integer(forKey: "widget_totalSessions") ?? 0
        let week = shared?.integer(forKey: "widget_weekSessions") ?? 0
        return FOAStatsEntry(date: .now, totalReps: reps, totalMinutes: mins, totalSessions: sessions, weekSessions: week)
    }
}

struct FOAWidgetSmallView: View {
    let entry: FOAStatsEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "figure.lacrosse")
                    .font(.caption)
                    .foregroundStyle(.orange)
                Text("FOA")
                    .font(.caption.bold())
                    .foregroundStyle(.orange)
            }

            Spacer()

            Text("\(entry.totalReps)")
                .font(.system(.title, design: .rounded).bold())
                .foregroundStyle(.white)
                .contentTransition(.numericText())

            Text("Total Reps")
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.6))

            Spacer()

            HStack(spacing: 12) {
                miniStat(value: "\(entry.weekSessions)", label: "THIS WK")
                miniStat(value: "\(entry.totalMinutes)m", label: "TIME")
            }
        }
        .containerBackground(for: .widget) {
            Color(red: 0.08, green: 0.08, blue: 0.10)
        }
    }

    private func miniStat(value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(value)
                .font(.system(.caption, design: .rounded).bold())
                .foregroundStyle(.orange)
            Text(label)
                .font(.system(size: 8, weight: .semibold))
                .foregroundStyle(.white.opacity(0.35))
        }
    }
}

struct FOAWidgetMediumView: View {
    let entry: FOAStatsEntry

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "figure.lacrosse")
                        .font(.caption)
                        .foregroundStyle(.orange)
                    Text("FACEOFF ACADEMY")
                        .font(.system(size: 9, weight: .heavy))
                        .foregroundStyle(.orange)
                }

                Spacer()

                Text("\(entry.totalReps)")
                    .font(.system(.largeTitle, design: .rounded).bold())
                    .foregroundStyle(.white)
                    .contentTransition(.numericText())

                Text("Total Reps")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.6))
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(spacing: 10) {
                statPill(icon: "clock.fill", value: "\(entry.totalMinutes)", label: "MIN")
                statPill(icon: "calendar", value: "\(entry.totalSessions)", label: "SESSIONS")
                statPill(icon: "flame.fill", value: "\(entry.weekSessions)", label: "THIS WEEK")
            }
            .frame(maxWidth: .infinity)
        }
        .containerBackground(for: .widget) {
            Color(red: 0.08, green: 0.08, blue: 0.10)
        }
    }

    private func statPill(icon: String, value: String, label: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 10))
                .foregroundStyle(.orange)
                .frame(width: 14)

            VStack(alignment: .leading, spacing: 0) {
                Text(value)
                    .font(.system(.caption, design: .rounded).bold())
                    .foregroundStyle(.white)
                Text(label)
                    .font(.system(size: 7, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.35))
            }

            Spacer()
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(Color.white.opacity(0.06))
        .clipShape(.rect(cornerRadius: 8))
    }
}

struct FOAWidget: Widget {
    let kind: String = "FOAWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: FOAProvider()) { entry in
            FOAWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("FOA Training")
        .description("Track your faceoff training progress.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct FOAWidgetEntryView: View {
    @Environment(\.widgetFamily) var family
    let entry: FOAStatsEntry

    var body: some View {
        switch family {
        case .systemSmall:
            FOAWidgetSmallView(entry: entry)
        default:
            FOAWidgetMediumView(entry: entry)
        }
    }
}
