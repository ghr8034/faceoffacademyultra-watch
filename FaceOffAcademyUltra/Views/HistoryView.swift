import SwiftUI

struct HistoryView: View {
    let storageService: StorageService
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                FOATheme.background.ignoresSafeArea()

                if storageService.sessions.isEmpty {
                    emptyState
                } else {
                    sessionList
                }
            }
            .preferredColorScheme(.dark)
            .navigationTitle("Practice History")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(FOATheme.gold)
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "calendar.badge.clock")
                .font(.system(size: 56))
                .foregroundStyle(FOATheme.gold.opacity(0.5))
            Text("No Sessions Yet")
                .font(.title3.bold())
                .foregroundStyle(.white)
            Text("Complete a drill to see your history here")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var sessionList: some View {
        List {
            ForEach(groupedSessions, id: \.key) { dateString, sessions in
                Section {
                    ForEach(sessions) { session in
                        sessionRow(session)
                            .listRowBackground(FOATheme.cardBackground)
                    }
                    .onDelete { offsets in
                        deleteSessionsInGroup(dateString: dateString, offsets: offsets)
                    }
                } header: {
                    Text(dateString)
                        .foregroundStyle(FOATheme.gold)
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
    }

    private func sessionRow(_ session: DrillSession) -> some View {
        HStack(spacing: 12) {
            Circle()
                .fill(FOATheme.gold.opacity(0.2))
                .frame(width: 44, height: 44)
                .overlay {
                    Image(systemName: "figure.lacrosse")
                        .foregroundStyle(FOATheme.gold)
                }

            VStack(alignment: .leading, spacing: 4) {
                Text("\(session.completedReps)/\(session.totalReps) Reps")
                    .font(.headline)
                    .foregroundStyle(.white)

                Text(formatDuration(session.durationSeconds))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Text(session.date, format: .dateTime.hour().minute())
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }

    private var groupedSessions: [(key: String, value: [DrillSession])] {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        let grouped = Dictionary(grouping: storageService.sessions) { session in
            formatter.string(from: session.date)
        }
        return grouped.sorted { $0.value.first?.date ?? .distantPast > $1.value.first?.date ?? .distantPast }
    }

    private func deleteSessionsInGroup(dateString: String, offsets: IndexSet) {
        let group = groupedSessions.first { $0.key == dateString }
        guard let sessions = group?.value else { return }
        let idsToDelete = offsets.map { sessions[$0].id }
        for id in idsToDelete {
            if let globalIndex = storageService.sessions.firstIndex(where: { $0.id == id }) {
                storageService.deleteSession(at: IndexSet(integer: globalIndex))
            }
        }
    }

    private func formatDuration(_ seconds: Double) -> String {
        let mins = Int(seconds) / 60
        let secs = Int(seconds) % 60
        return "\(mins)m \(secs)s"
    }
}
