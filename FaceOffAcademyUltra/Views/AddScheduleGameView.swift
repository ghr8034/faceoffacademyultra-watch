import SwiftUI

struct AddScheduleGameView: View {
    let viewModel: ScheduleViewModel
    let existingGame: ScheduleGame?

    @State private var opponent: String = ""
    @State private var isHome: Bool = true
    @State private var date: Date = Date()
    @State private var location: String = ""
    @State private var notes: String = ""
    @State private var addToCalendar: Bool = true
    @Environment(\.dismiss) private var dismiss

    init(viewModel: ScheduleViewModel, existingGame: ScheduleGame? = nil) {
        self.viewModel = viewModel
        self.existingGame = existingGame
    }

    var body: some View {
        NavigationStack {
            ZStack {
                FOATheme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 20) {
                        previewCard
                        opponentSection
                        homeAwaySection
                        dateTimeSection
                        locationSection
                        notesSection
                        calendarToggle
                    }
                    .padding()
                }
            }
            .preferredColorScheme(.dark)
            .navigationTitle(existingGame == nil ? "Add Game" : "Edit Game")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(FOATheme.gold)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") { saveGame() }
                        .fontWeight(.semibold)
                        .foregroundStyle(opponent.isEmpty ? .secondary : FOATheme.gold)
                        .disabled(opponent.isEmpty)
                }
            }
            .onAppear {
                if let game = existingGame {
                    opponent = game.opponent
                    isHome = game.isHome
                    date = game.date
                    location = game.location
                    notes = game.notes
                }
            }
        }
    }

    private var previewCard: some View {
        VStack(spacing: 10) {
            if !opponent.isEmpty {
                HStack(spacing: 16) {
                    VStack(spacing: 4) {
                        Image(systemName: isHome ? "house.fill" : "airplane")
                            .font(.title)
                            .foregroundStyle(isHome ? .green : .orange)
                        Text(isHome ? "HOME" : "AWAY")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("vs \(opponent)")
                            .font(.title3.bold())
                            .foregroundStyle(.white)
                        Text(date.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.7))
                        Text(date.formatted(.dateTime.hour().minute()))
                            .font(.subheadline.bold())
                            .foregroundStyle(FOATheme.gold)
                    }

                    Spacer()
                }
            } else {
                Image(systemName: "calendar.badge.plus")
                    .font(.system(size: 32))
                    .foregroundStyle(FOATheme.gold.opacity(0.3))
                Text("Enter game details below")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .padding(.horizontal, 16)
        .background(FOATheme.cardBackground)
        .clipShape(.rect(cornerRadius: 16))
    }

    private var opponentSection: some View {
        VStack(spacing: 4) {
            sectionHeader("Opponent")
            HStack(spacing: 12) {
                Image(systemName: "shield.fill")
                    .foregroundStyle(FOATheme.gold)
                    .frame(width: 24)
                TextField("Team Name", text: $opponent)
                    .foregroundStyle(.white)
                    .autocorrectionDisabled()
            }
            .padding(14)
            .background(FOATheme.cardBackground)
            .clipShape(.rect(cornerRadius: 12))
        }
    }

    private var homeAwaySection: some View {
        VStack(spacing: 4) {
            sectionHeader("Home / Away")
            HStack(spacing: 12) {
                homeAwayButton(title: "Home", icon: "house.fill", color: .green, selected: isHome) {
                    withAnimation(.spring(duration: 0.3)) { isHome = true }
                }
                homeAwayButton(title: "Away", icon: "airplane", color: .orange, selected: !isHome) {
                    withAnimation(.spring(duration: 0.3)) { isHome = false }
                }
            }
        }
    }

    private func homeAwayButton(title: String, icon: String, color: Color, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundStyle(selected ? color : .secondary)
                Text(title)
                    .font(.subheadline.bold())
                    .foregroundStyle(selected ? .white : .secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(selected ? color.opacity(0.15) : FOATheme.cardBackground)
            .clipShape(.rect(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(selected ? color.opacity(0.5) : .clear, lineWidth: 1.5)
            )
        }
    }

    private var dateTimeSection: some View {
        VStack(spacing: 4) {
            sectionHeader("Date & Time")
            VStack(spacing: 12) {
                DatePicker("Date", selection: $date, displayedComponents: .date)
                    .tint(FOATheme.gold)
                    .padding(14)
                    .background(FOATheme.cardBackground)
                    .clipShape(.rect(cornerRadius: 12))

                DatePicker("Time", selection: $date, displayedComponents: .hourAndMinute)
                    .tint(FOATheme.gold)
                    .padding(14)
                    .background(FOATheme.cardBackground)
                    .clipShape(.rect(cornerRadius: 12))
            }
        }
    }

    private var locationSection: some View {
        VStack(spacing: 4) {
            sectionHeader("Location")
            HStack(spacing: 12) {
                Image(systemName: "mappin.circle.fill")
                    .foregroundStyle(FOATheme.gold)
                    .frame(width: 24)
                TextField("Field / Venue Name", text: $location)
                    .foregroundStyle(.white)
            }
            .padding(14)
            .background(FOATheme.cardBackground)
            .clipShape(.rect(cornerRadius: 12))
        }
    }

    private var notesSection: some View {
        VStack(spacing: 4) {
            sectionHeader("Notes")
            TextEditor(text: $notes)
                .frame(minHeight: 60)
                .scrollContentBackground(.hidden)
                .padding(12)
                .background(FOATheme.cardBackground)
                .clipShape(.rect(cornerRadius: 12))
                .foregroundStyle(.white)
        }
    }

    private var calendarToggle: some View {
        HStack(spacing: 12) {
            Image(systemName: "calendar")
                .foregroundStyle(FOATheme.gold)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text("Add to Calendar")
                    .font(.subheadline.bold())
                    .foregroundStyle(.white)
                Text("Creates an event with a 1-hour reminder")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Toggle("", isOn: $addToCalendar)
                .tint(FOATheme.gold)
                .labelsHidden()
        }
        .padding(14)
        .background(FOATheme.cardBackground)
        .clipShape(.rect(cornerRadius: 12))
    }

    private func sectionHeader(_ title: String) -> some View {
        HStack {
            Text(title)
                .font(.headline)
                .foregroundStyle(.white)
            Spacer()
        }
        .padding(.bottom, 8)
    }

    private func saveGame() {
        let game = ScheduleGame(
            id: existingGame?.id ?? UUID(),
            opponent: opponent.trimmingCharacters(in: .whitespaces),
            isHome: isHome,
            date: date,
            location: location.trimmingCharacters(in: .whitespaces),
            notes: notes.trimmingCharacters(in: .whitespaces),
            calendarEventId: existingGame?.calendarEventId,
            linkedGameLogId: existingGame?.linkedGameLogId
        )

        Task {
            if existingGame != nil {
                await viewModel.updateGame(game, updateCalendar: addToCalendar)
            } else {
                await viewModel.addGame(game, addToCalendar: addToCalendar)
            }
        }

        dismiss()
    }
}
