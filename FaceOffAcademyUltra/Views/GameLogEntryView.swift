import SwiftUI

struct GameLogEntryView: View {
    let viewModel: PlayerStatsViewModel
    let seasonIndex: Int
    let existingGame: GameLog?
    let supabaseService: SupabaseService
    let authService: AuthService
    let storageService: StorageService
    let scheduleGame: ScheduleGame?
    let scheduleViewModel: ScheduleViewModel?

    @State private var date: Date = Date()
    @State private var opponent: String = ""
    @State private var faceoffAttempts: String = ""
    @State private var faceoffsWon: String = ""
    @State private var goals: String = ""
    @State private var assists: String = ""
    @State private var groundBalls: String = ""
    @State private var notes: String = ""
    @State private var isPlayerStatsExpanded: Bool = false
    @Environment(\.dismiss) private var dismiss

    init(viewModel: PlayerStatsViewModel, seasonIndex: Int, existingGame: GameLog? = nil, supabaseService: SupabaseService, authService: AuthService, storageService: StorageService, scheduleGame: ScheduleGame? = nil, scheduleViewModel: ScheduleViewModel? = nil) {
        self.viewModel = viewModel
        self.seasonIndex = seasonIndex
        self.existingGame = existingGame
        self.supabaseService = supabaseService
        self.authService = authService
        self.storageService = storageService
        self.scheduleGame = scheduleGame
        self.scheduleViewModel = scheduleViewModel
    }

    private var foLost: Int {
        max(0, (Int(faceoffAttempts) ?? 0) - (Int(faceoffsWon) ?? 0))
    }

    private var foPercentage: Double {
        let att = Int(faceoffAttempts) ?? 0
        let won = Int(faceoffsWon) ?? 0
        guard att > 0 else { return 0 }
        return (Double(won) / Double(att)) * 100
    }

    private var hasPlayerStats: Bool {
        (Int(goals) ?? 0) > 0 || (Int(assists) ?? 0) > 0 || (Int(groundBalls) ?? 0) > 0
    }

    var body: some View {
        NavigationStack {
            ZStack {
                FOATheme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 20) {
                        livePreviewCard
                        gameInfoSection
                        faceoffSection
                        playerStatsDropdown
                        notesSection
                    }
                    .padding()
                }
            }
            .preferredColorScheme(.dark)
            .navigationTitle(existingGame == nil ? "Log Game" : "Edit Game")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(FOATheme.gold)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") { saveGame() }
                        .fontWeight(.semibold)
                        .foregroundStyle(FOATheme.gold)
                }
            }
            .onAppear {
                if let game = existingGame {
                    date = game.date
                    opponent = game.opponent
                    faceoffAttempts = game.faceoffAttempts > 0 ? "\(game.faceoffAttempts)" : ""
                    faceoffsWon = game.faceoffsWon > 0 ? "\(game.faceoffsWon)" : ""
                    goals = game.goals > 0 ? "\(game.goals)" : ""
                    assists = game.assists > 0 ? "\(game.assists)" : ""
                    groundBalls = game.groundBalls > 0 ? "\(game.groundBalls)" : ""
                    notes = game.notes
                    if (game.goals > 0 || game.assists > 0 || game.groundBalls > 0) {
                        isPlayerStatsExpanded = true
                    }
                } else if let sg = scheduleGame {
                    date = sg.date
                    opponent = sg.opponent
                }
            }
        }
    }

    private var livePreviewCard: some View {
        VStack(spacing: 10) {
            if (Int(faceoffAttempts) ?? 0) > 0 {
                Text(String(format: "%.0f%%", foPercentage))
                    .font(.system(size: 48, weight: .heavy, design: .rounded))
                    .foregroundStyle(foPercentageColor)
                    .contentTransition(.numericText())
                    .animation(.spring(duration: 0.3), value: faceoffAttempts)
                    .animation(.spring(duration: 0.3), value: faceoffsWon)

                Text("FO%")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)

                HStack(spacing: 24) {
                    Label("\(Int(faceoffsWon) ?? 0)W", systemImage: "checkmark.circle.fill")
                        .font(.subheadline.bold())
                        .foregroundStyle(.green)
                    Label("\(foLost)L", systemImage: "xmark.circle.fill")
                        .font(.subheadline.bold())
                        .foregroundStyle(.red)
                }

                if hasPlayerStats {
                    Divider()
                        .background(.white.opacity(0.1))
                        .padding(.top, 4)

                    HStack(spacing: 20) {
                        if (Int(goals) ?? 0) > 0 {
                            miniStat(value: "\(Int(goals) ?? 0)", label: "G")
                        }
                        if (Int(assists) ?? 0) > 0 {
                            miniStat(value: "\(Int(assists) ?? 0)", label: "A")
                        }
                        if (Int(groundBalls) ?? 0) > 0 {
                            miniStat(value: "\(Int(groundBalls) ?? 0)", label: "GB")
                        }
                    }
                    .padding(.top, 2)
                }
            } else {
                Image(systemName: "sportscourt.fill")
                    .font(.system(size: 32))
                    .foregroundStyle(FOATheme.gold.opacity(0.3))
                Text("Enter stats below")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .background(FOATheme.cardBackground)
        .clipShape(.rect(cornerRadius: 16))
    }

    private func miniStat(value: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(.subheadline, design: .rounded).bold())
                .foregroundStyle(.white)
            Text(label)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
        }
    }

    private var gameInfoSection: some View {
        VStack(spacing: 4) {
            sectionHeader("Game Info")
            VStack(spacing: 12) {
                DatePicker("Date", selection: $date, displayedComponents: .date)
                    .tint(FOATheme.gold)
                    .padding(14)
                    .background(FOATheme.cardBackground)
                    .clipShape(.rect(cornerRadius: 12))

                fieldRow(icon: "shield.fill", placeholder: "Opponent", text: $opponent)
            }
        }
    }

    private var faceoffSection: some View {
        VStack(spacing: 4) {
            sectionHeader("Faceoffs")
            VStack(spacing: 12) {
                numberFieldRow(icon: "arrow.triangle.2.circlepath", placeholder: "Faceoff Attempts", text: $faceoffAttempts)
                numberFieldRow(icon: "checkmark.circle", placeholder: "Faceoffs Won", text: $faceoffsWon)

                HStack(spacing: 12) {
                    inlineStatBox(label: "Lost", value: "\(foLost)", color: .red)
                    inlineStatBox(label: "FO%", value: (Int(faceoffAttempts) ?? 0) > 0 ? String(format: "%.1f", foPercentage) : "–", color: foPercentageColor)
                }
            }
        }
    }

    private var playerStatsDropdown: some View {
        VStack(spacing: 0) {
            Button {
                withAnimation(.spring(duration: 0.35)) {
                    isPlayerStatsExpanded.toggle()
                }
            } label: {
                HStack {
                    Image(systemName: "chart.bar.fill")
                        .foregroundStyle(FOATheme.gold)
                        .frame(width: 24)
                    Text("Player Stats & Schedule")
                        .font(.headline)
                        .foregroundStyle(.white)

                    if hasPlayerStats && !isPlayerStatsExpanded {
                        Text("(\(Int(goals) ?? 0)G, \(Int(assists) ?? 0)A, \(Int(groundBalls) ?? 0)GB)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .rotationEffect(.degrees(isPlayerStatsExpanded ? 90 : 0))
                }
                .padding(14)
                .background(FOATheme.cardBackground)
                .clipShape(.rect(cornerRadius: 12))
            }

            if isPlayerStatsExpanded {
                VStack(spacing: 12) {
                    numberFieldRow(icon: "scope", placeholder: "Goals", text: $goals)
                    numberFieldRow(icon: "arrow.turn.up.right", placeholder: "Assists", text: $assists)
                    numberFieldRow(icon: "hand.point.down.fill", placeholder: "Ground Balls", text: $groundBalls)
                }
                .padding(.top, 12)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    private var notesSection: some View {
        VStack(spacing: 4) {
            sectionHeader("Notes")
            TextEditor(text: $notes)
                .frame(minHeight: 80)
                .scrollContentBackground(.hidden)
                .padding(12)
                .background(FOATheme.cardBackground)
                .clipShape(.rect(cornerRadius: 12))
                .foregroundStyle(.white)
        }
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

    private func fieldRow(icon: String, placeholder: String, text: Binding<String>) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(FOATheme.gold)
                .frame(width: 24)
            TextField(placeholder, text: text)
                .foregroundStyle(.white)
        }
        .padding(14)
        .background(FOATheme.cardBackground)
        .clipShape(.rect(cornerRadius: 12))
    }

    private func numberFieldRow(icon: String, placeholder: String, text: Binding<String>) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(FOATheme.gold)
                .frame(width: 24)
            TextField(placeholder, text: text)
                .foregroundStyle(.white)
                .keyboardType(.numberPad)
        }
        .padding(14)
        .background(FOATheme.cardBackground)
        .clipShape(.rect(cornerRadius: 12))
    }

    private func inlineStatBox(label: String, value: String, color: Color) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(.title3, design: .rounded).bold())
                .foregroundStyle(color)
            Text(label)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(color.opacity(0.1))
        .clipShape(.rect(cornerRadius: 10))
    }

    private var foPercentageColor: Color {
        if foPercentage >= 60 { return .green }
        if foPercentage >= 50 { return FOATheme.gold }
        if foPercentage >= 40 { return .orange }
        return .red
    }

    private func saveGame() {
        let game = GameLog(
            id: existingGame?.id ?? UUID(),
            date: date,
            opponent: opponent.trimmingCharacters(in: .whitespaces),
            faceoffAttempts: Int(faceoffAttempts) ?? 0,
            faceoffsWon: Int(faceoffsWon) ?? 0,
            goals: Int(goals) ?? 0,
            assists: Int(assists) ?? 0,
            groundBalls: Int(groundBalls) ?? 0,
            notes: notes.trimmingCharacters(in: .whitespaces)
        )

        let isNewGame = existingGame == nil
        if isNewGame {
            viewModel.addGame(game, toSeasonAt: seasonIndex)
        } else {
            viewModel.updateGame(game, inSeasonAt: seasonIndex)
        }

        if isNewGame {
            let email = authService.currentUserEmail
            let userName = storageService.profile.fullName
            let state = storageService.profile.state
            let level = storageService.profile.playerLevel
            let highlights = storageService.profile.highlightLinks
            Task {
                await supabaseService.syncGameStats(
                    email: email,
                    userName: userName,
                    state: state,
                    playerLevel: level,
                    game: game,
                    highlightLinks: highlights
                )
            }

            if let sg = scheduleGame {
                scheduleViewModel?.linkGameLog(scheduleGameId: sg.id, gameLogId: game.id)
            }
        }

        dismiss()
    }
}
