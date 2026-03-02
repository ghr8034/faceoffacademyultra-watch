import SwiftUI

struct TechniqueReminderView: View {
    let reminderService: ReminderService
    @State private var showAddReminder: Bool = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                FOATheme.background.ignoresSafeArea()

                if reminderService.reminders.isEmpty {
                    emptyState
                } else {
                    reminderList
                }
            }
            .navigationTitle("BYO Training Program")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(FOATheme.gold)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showAddReminder = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .foregroundStyle(FOATheme.gold)
                    }
                }
            }
            .sheet(isPresented: $showAddReminder) {
                ReminderEditView(reminderService: reminderService, reminder: nil)
            }
        }
        .preferredColorScheme(.dark)
        .task {
            await reminderService.requestNotificationPermission()
        }
    }

    private var emptyState: some View {
        VStack(spacing: 20) {
            Image(systemName: "bell.badge.fill")
                .font(.system(size: 56))
                .foregroundStyle(FOATheme.gold.opacity(0.4))

            Text("No Reminders Yet")
                .font(.title3.bold())
                .foregroundStyle(.white)

            Text("Set daily reminders to practice\nspecific faceoff techniques.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.5))
                .multilineTextAlignment(.center)

            Button {
                showAddReminder = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "plus")
                    Text("Add Reminder")
                }
                .font(.headline)
                .foregroundStyle(.black)
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
                .background(FOATheme.gold)
                .clipShape(.capsule)
            }
            .padding(.top, 8)
        }
    }

    private var reminderList: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                ForEach(reminderService.reminders) { reminder in
                    ReminderCardView(
                        reminder: reminder,
                        onToggle: { reminderService.toggleReminder(reminder) },
                        onEdit: { showAddReminder = true },
                        onDelete: { reminderService.deleteReminder(reminder) },
                        reminderService: reminderService
                    )
                }
            }
            .padding(.horizontal)
            .padding(.top, 16)
        }
    }
}

private struct ReminderCardView: View {
    let reminder: TechniqueReminder
    let onToggle: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void
    let reminderService: ReminderService
    @State private var showEdit: Bool = false

    private var timeString: String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: reminder.reminderTime)
    }

    private var daysString: String {
        let allDays: Set<Int> = Set(1...7)
        if reminder.daysOfWeek == allDays { return "Every day" }
        let weekdays: Set<Int> = [2, 3, 4, 5, 6]
        if reminder.daysOfWeek == weekdays { return "Weekdays" }
        let weekend: Set<Int> = [1, 7]
        if reminder.daysOfWeek == weekend { return "Weekends" }

        let symbols = Calendar.current.veryShortWeekdaySymbols
        let sorted = reminder.daysOfWeek.sorted()
        return sorted.map { symbols[$0 - 1] }.joined(separator: ", ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: reminder.technique.icon)
                    .font(.title2)
                    .foregroundStyle(FOATheme.gold)
                    .frame(width: 44, height: 44)
                    .background(FOATheme.gold.opacity(0.15))
                    .clipShape(.rect(cornerRadius: 10))

                VStack(alignment: .leading, spacing: 2) {
                    Text(reminder.technique.rawValue)
                        .font(.headline)
                        .foregroundStyle(.white)

                    Text(timeString)
                        .font(.caption)
                        .foregroundStyle(FOATheme.gold.opacity(0.8))
                }

                Spacer()

                Toggle("", isOn: Binding(
                    get: { reminder.isEnabled },
                    set: { _ in onToggle() }
                ))
                .tint(FOATheme.gold)
                .labelsHidden()
            }

            Text(reminder.technique.tip)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.5))
                .italic()

            HStack {
                Text(daysString)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.white.opacity(0.4))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.white.opacity(0.06))
                    .clipShape(.capsule)

                Spacer()

                Button {
                    showEdit = true
                } label: {
                    Image(systemName: "pencil")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.4))
                        .frame(width: 30, height: 30)
                }

                Button(role: .destructive) {
                    onDelete()
                } label: {
                    Image(systemName: "trash")
                        .font(.caption)
                        .foregroundStyle(.red.opacity(0.6))
                        .frame(width: 30, height: 30)
                }
            }
        }
        .padding(16)
        .background(FOATheme.cardBackground)
        .clipShape(.rect(cornerRadius: 14))
        .opacity(reminder.isEnabled ? 1 : 0.5)
        .sheet(isPresented: $showEdit) {
            ReminderEditView(reminderService: reminderService, reminder: reminder)
        }
    }
}

private struct ReminderEditView: View {
    let reminderService: ReminderService
    let reminder: TechniqueReminder?
    @Environment(\.dismiss) private var dismiss
    @State private var selectedTechnique: FaceoffTechnique = .clamp
    @State private var reminderTime: Date = Calendar.current.date(from: DateComponents(hour: 8, minute: 0)) ?? Date()
    @State private var selectedDays: Set<Int> = Set(1...7)

    private let daySymbols = Calendar.current.veryShortWeekdaySymbols

    var body: some View {
        NavigationStack {
            ZStack {
                FOATheme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 24) {
                        techniquePicker
                        timePicker
                        daysPicker
                        tipPreview
                    }
                    .padding()
                    .padding(.top, 8)
                }
            }
            .navigationTitle(reminder == nil ? "New Reminder" : "Edit Reminder")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(.white.opacity(0.6))
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        saveReminder()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(FOATheme.gold)
                }
            }
            .onAppear {
                if let r = reminder {
                    selectedTechnique = r.technique
                    reminderTime = r.reminderTime
                    selectedDays = r.daysOfWeek
                }
            }
        }
        .presentationDetents([.large])
        .preferredColorScheme(.dark)
    }

    private var techniquePicker: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("TECHNIQUE")
                .font(.caption.weight(.heavy))
                .foregroundStyle(FOATheme.gold.opacity(0.6))
                .tracking(1)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 8)], spacing: 8) {
                ForEach(FaceoffTechnique.allCases, id: \.self) { technique in
                    Button {
                        selectedTechnique = technique
                    } label: {
                        VStack(spacing: 6) {
                            Image(systemName: technique.icon)
                                .font(.title3)
                            Text(technique.rawValue)
                                .font(.caption2.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .foregroundStyle(selectedTechnique == technique ? .black : .white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(selectedTechnique == technique ? FOATheme.gold : FOATheme.cardBackground)
                        .clipShape(.rect(cornerRadius: 10))
                    }
                }
            }
        }
    }

    private var timePicker: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("TIME")
                .font(.caption.weight(.heavy))
                .foregroundStyle(FOATheme.gold.opacity(0.6))
                .tracking(1)

            DatePicker("Reminder Time", selection: $reminderTime, displayedComponents: .hourAndMinute)
                .datePickerStyle(.wheel)
                .labelsHidden()
                .frame(maxWidth: .infinity)
                .frame(height: 120)
                .clipped()
                .colorScheme(.dark)
        }
    }

    private var daysPicker: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("REPEAT")
                .font(.caption.weight(.heavy))
                .foregroundStyle(FOATheme.gold.opacity(0.6))
                .tracking(1)

            HStack(spacing: 6) {
                ForEach(1...7, id: \.self) { day in
                    let isSelected = selectedDays.contains(day)
                    Button {
                        if isSelected {
                            if selectedDays.count > 1 {
                                selectedDays.remove(day)
                            }
                        } else {
                            selectedDays.insert(day)
                        }
                    } label: {
                        Text(daySymbols[day - 1])
                            .font(.caption.bold())
                            .foregroundStyle(isSelected ? .black : .white.opacity(0.5))
                            .frame(maxWidth: .infinity)
                            .frame(height: 40)
                            .background(isSelected ? FOATheme.gold : FOATheme.cardBackground)
                            .clipShape(.rect(cornerRadius: 8))
                    }
                }
            }

            HStack(spacing: 8) {
                quickDayButton("Every Day", days: Set(1...7))
                quickDayButton("Weekdays", days: [2, 3, 4, 5, 6])
                quickDayButton("Weekends", days: [1, 7])
            }
        }
    }

    private func quickDayButton(_ title: String, days: Set<Int>) -> some View {
        Button {
            selectedDays = days
        } label: {
            Text(title)
                .font(.caption2.weight(.medium))
                .foregroundStyle(selectedDays == days ? .black : .white.opacity(0.5))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(selectedDays == days ? FOATheme.gold : FOATheme.surfaceBackground)
                .clipShape(.capsule)
        }
    }

    private var tipPreview: some View {
        HStack(spacing: 12) {
            Image(systemName: selectedTechnique.icon)
                .font(.title2)
                .foregroundStyle(FOATheme.gold)

            VStack(alignment: .leading, spacing: 4) {
                Text(selectedTechnique.rawValue)
                    .font(.subheadline.bold())
                    .foregroundStyle(.white)
                Text(selectedTechnique.tip)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.5))
                    .italic()
            }

            Spacer()
        }
        .padding(14)
        .background(FOATheme.cardBackground)
        .clipShape(.rect(cornerRadius: 12))
    }

    private func saveReminder() {
        let updated = TechniqueReminder(
            id: reminder?.id ?? UUID(),
            technique: selectedTechnique,
            reminderTime: reminderTime,
            isEnabled: reminder?.isEnabled ?? true,
            daysOfWeek: selectedDays
        )
        reminderService.saveReminder(updated)
    }
}
