import SwiftUI
import PhotosUI

struct PlayerStatsView: View {
    @State private var viewModel = PlayerStatsViewModel()
    @State private var showAddGame: Bool = false
    @State private var showAddSeason: Bool = false
    @State private var editingGame: GameLog? = nil
    @State private var newSeasonYear: Int = Calendar.current.component(.year, from: Date())
    @State private var showSharePreview: Bool = false
    @State private var shareGameCard: (game: GameLog, number: Int)? = nil
    @State private var playerName: String = UserDefaults.standard.string(forKey: "playerShareName") ?? ""
    @State private var showNamePrompt: Bool = false
    @State private var pendingShareAction: ShareAction? = nil
    @Environment(\.dismiss) private var dismiss

    private enum ShareAction {
        case season
        case game(GameLog, Int)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                FOATheme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 20) {
                        seasonPicker
                        if let season = viewModel.currentSeason {
                            seasonSummaryCard(season)
                            gameLogSection(season)
                        }
                    }
                    .padding()
                }
            }
            .preferredColorScheme(.dark)
            .navigationTitle("Player Stats")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(FOATheme.gold)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 16) {
                        if viewModel.currentSeason != nil {
                            Button {
                                initiateShare(.season)
                            } label: {
                                Image(systemName: "square.and.arrow.up")
                                    .fontWeight(.semibold)
                                    .foregroundStyle(FOATheme.gold)
                            }
                        }
                        Menu {
                            Button { showAddGame = true } label: {
                                Label("Log Game", systemImage: "plus.circle")
                            }
                            Button { showAddSeason = true } label: {
                                Label("Add Season", systemImage: "calendar.badge.plus")
                            }
                        } label: {
                            Image(systemName: "plus")
                                .fontWeight(.semibold)
                                .foregroundStyle(FOATheme.gold)
                        }
                    }
                }
            }
            .sheet(isPresented: $showAddGame) {
                if !viewModel.seasons.isEmpty {
                    GameLogEntryView(viewModel: viewModel, seasonIndex: viewModel.selectedSeasonIndex)
                }
            }
            .sheet(item: $editingGame) { game in
                GameLogEntryView(viewModel: viewModel, seasonIndex: viewModel.selectedSeasonIndex, existingGame: game)
            }
            .alert("Add Season", isPresented: $showAddSeason) {
                TextField("Year", value: $newSeasonYear, format: .number)
                    .keyboardType(.numberPad)
                Button("Add") {
                    viewModel.addSeason(year: newSeasonYear)
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Enter the season year")
            }
            .alert("Your Name", isPresented: $showNamePrompt) {
                TextField("Player Name", text: $playerName)
                Button("Share") {
                    UserDefaults.standard.set(playerName, forKey: "playerShareName")
                    if let action = pendingShareAction {
                        executeShare(action)
                    }
                    pendingShareAction = nil
                }
                Button("Cancel", role: .cancel) { pendingShareAction = nil }
            } message: {
                Text("Enter your name for the stats card")
            }
            .sheet(isPresented: $showSharePreview) {
                if let season = viewModel.currentSeason {
                    SeasonSharePreviewSheet(season: season, playerName: playerName)
                }
            }
            .sheet(item: Binding(
                get: { shareGameCard.map { ShareableGame(game: $0.game, number: $0.number) } },
                set: { if $0 == nil { shareGameCard = nil } }
            )) { item in
                GameSharePreviewSheet(
                    game: item.game,
                    gameNumber: item.number,
                    seasonYear: viewModel.currentSeason?.year ?? 2025,
                    playerName: playerName
                )
            }
        }
    }

    private func initiateShare(_ action: ShareAction) {
        if playerName.isEmpty {
            pendingShareAction = action
            showNamePrompt = true
        } else {
            executeShare(action)
        }
    }

    private func executeShare(_ action: ShareAction) {
        switch action {
        case .season:
            showSharePreview = true
        case .game(let game, let number):
            shareGameCard = (game, number)
        }
    }

    private var seasonPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(Array(viewModel.seasons.enumerated()), id: \.element.id) { index, season in
                    Button {
                        withAnimation(.spring(duration: 0.3)) {
                            viewModel.selectedSeasonIndex = index
                        }
                    } label: {
                        VStack(spacing: 4) {
                            Text(verbatim: "\(season.year)")
                                .font(.system(.headline, design: .rounded))
                                .monospacedDigit()
                            Text("\(season.games.count) games")
                                .font(.caption2)
                        }
                        .foregroundStyle(viewModel.selectedSeasonIndex == index ? .black : .white)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 12)
                        .background(viewModel.selectedSeasonIndex == index ? FOATheme.gold : FOATheme.cardBackground)
                        .clipShape(.rect(cornerRadius: 12))
                    }
                }
            }
        }
        .contentMargins(.horizontal, 0)
    }

    private func seasonSummaryCard(_ season: Season) -> some View {
        VStack(spacing: 16) {
            HStack {
                Text(verbatim: "\(season.year) Season")
                    .font(.title3.bold())
                    .foregroundStyle(.white)
                Spacer()
                if season.totalFaceoffAttempts > 0 {
                    Text(String(format: "%.1f%% FO", season.faceoffPercentage))
                        .font(.system(.title3, design: .rounded).bold())
                        .foregroundStyle(foPercentageColor(season.faceoffPercentage))
                }
            }

            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible()),
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: 12) {
                summaryStatCell(value: "\(season.totalFaceoffsWon)", label: "FO Won", color: .green)
                summaryStatCell(value: "\(season.totalFaceoffsLost)", label: "FO Lost", color: .red)
                summaryStatCell(value: "\(season.totalGoals)", label: "Goals", color: FOATheme.gold)
                summaryStatCell(value: "\(season.totalAssists)", label: "Assists", color: .cyan)
            }

            HStack(spacing: 0) {
                miniStat(value: "\(season.totalFaceoffAttempts)", label: "FO ATT")
                Divider().frame(height: 28).background(.white.opacity(0.1))
                miniStat(value: "\(season.totalGroundBalls)", label: "GB")
                Divider().frame(height: 28).background(.white.opacity(0.1))
                miniStat(value: "\(season.totalPoints)", label: "PTS")
                Divider().frame(height: 28).background(.white.opacity(0.1))
                miniStat(value: "\(season.games.count)", label: "GP")
            }
            .padding(.vertical, 8)
            .background(FOATheme.background.opacity(0.5))
            .clipShape(.rect(cornerRadius: 8))
        }
        .padding(16)
        .background(FOATheme.cardBackground)
        .clipShape(.rect(cornerRadius: 16))
    }

    private func summaryStatCell(value: String, label: String, color: Color) -> some View {
        VStack(spacing: 6) {
            Text(value)
                .font(.system(.title2, design: .rounded).bold())
                .foregroundStyle(color)
            Text(label)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(color.opacity(0.1))
        .clipShape(.rect(cornerRadius: 10))
    }

    private func miniStat(value: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.subheadline.bold().monospacedDigit())
                .foregroundStyle(.white)
            Text(label)
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(.white.opacity(0.4))
        }
        .frame(maxWidth: .infinity)
    }

    private func gameLogSection(_ season: Season) -> some View {
        VStack(spacing: 12) {
            HStack {
                Text("Game Log")
                    .font(.headline)
                    .foregroundStyle(.white)
                Spacer()
                if !season.games.isEmpty {
                    Text("\(season.games.count) games")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if season.games.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "sportscourt")
                        .font(.system(size: 40))
                        .foregroundStyle(FOATheme.gold.opacity(0.4))
                    Text("No Games Logged")
                        .font(.headline)
                        .foregroundStyle(.white.opacity(0.6))
                    Text("Tap + to log your first game")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Button {
                        showAddGame = true
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "plus.circle.fill")
                            Text("Log Game")
                        }
                        .font(.subheadline.bold())
                        .foregroundStyle(.black)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 12)
                        .background(FOATheme.gold)
                        .clipShape(.capsule)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 40)
                .background(FOATheme.cardBackground)
                .clipShape(.rect(cornerRadius: 16))
            } else {
                ForEach(Array(season.games.enumerated()), id: \.element.id) { gameIndex, game in
                    gameRow(game, gameNumber: season.games.count - gameIndex)
                        .contextMenu {
                            Button {
                                initiateShare(.game(game, season.games.count - gameIndex))
                            } label: {
                                Label("Share Stats", systemImage: "square.and.arrow.up")
                            }
                            Button { editingGame = game } label: {
                                Label("Edit", systemImage: "pencil")
                            }
                            Button(role: .destructive) {
                                if let idx = season.games.firstIndex(where: { $0.id == game.id }) {
                                    viewModel.deleteGame(at: IndexSet(integer: idx), inSeasonAt: viewModel.selectedSeasonIndex)
                                }
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                }
            }
        }
    }

    private func gameRow(_ game: GameLog, gameNumber: Int) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text("Game \(gameNumber)")
                            .font(.subheadline.bold())
                            .foregroundStyle(.white)
                        if !game.opponent.isEmpty {
                            Text("vs \(game.opponent)")
                                .font(.subheadline)
                                .foregroundStyle(.white.opacity(0.7))
                        }
                    }
                    Text(game.date.formatted(.dateTime.month(.abbreviated).day().year()))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if game.faceoffAttempts > 0 {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(String(format: "%.0f%%", game.faceoffPercentage))
                            .font(.system(.title3, design: .rounded).bold())
                            .foregroundStyle(foPercentageColor(game.faceoffPercentage))
                        Text("FO%")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Divider()
                .background(.white.opacity(0.08))
                .padding(.vertical, 10)

            HStack(spacing: 0) {
                gameStatPill(value: "\(game.faceoffsWon)/\(game.faceoffAttempts)", label: "FO")
                gameStatPill(value: "\(game.goals)", label: "G")
                gameStatPill(value: "\(game.assists)", label: "A")
                gameStatPill(value: "\(game.groundBalls)", label: "GB")
                gameStatPill(value: "\(game.points)", label: "PTS")
            }

            if !game.notes.isEmpty {
                HStack {
                    Text(game.notes)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.5))
                        .lineLimit(2)
                    Spacer()
                }
                .padding(.top, 8)
            }
        }
        .padding(14)
        .background(FOATheme.cardBackground)
        .clipShape(.rect(cornerRadius: 14))
    }

    private func gameStatPill(value: String, label: String) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.system(.subheadline, design: .rounded).bold())
                .foregroundStyle(.white)
                .monospacedDigit()
            Text(label)
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(.white.opacity(0.35))
        }
        .frame(maxWidth: .infinity)
    }

    private func foPercentageColor(_ pct: Double) -> Color {
        if pct >= 60 { return .green }
        if pct >= 50 { return FOATheme.gold }
        if pct >= 40 { return .orange }
        return .red
    }
}

private struct ShareableGame: Identifiable {
    let id = UUID()
    let game: GameLog
    let number: Int
}

private struct SeasonSharePreviewSheet: View {
    let season: Season
    let playerName: String
    @State private var selectedItems: [PhotosPickerItem] = []
    @State private var selectedPhotos: [UIImage] = []
    @State private var shareError: ShareError? = nil
    @State private var isRendering: Bool = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    StatsShareCardView(season: season, playerName: playerName, photos: selectedPhotos)
                        .padding(.horizontal, 12)

                    photoPickerSection

                    VStack(spacing: 12) {
                        if StatsShareService.canShareToInstagramStories {
                            Button {
                                do {
                                    let image = try StatsShareService.renderSeasonCard(season: season, playerName: playerName, photos: selectedPhotos)
                                    try StatsShareService.shareToInstagramStories(image: image)
                                } catch let error as ShareError {
                                    shareError = error
                                } catch {
                                    shareError = .renderFailed
                                }
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: "camera.fill")
                                    Text("Share to Instagram Stories")
                                }
                                .font(.subheadline.bold())
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(
                                    LinearGradient(
                                        colors: [.purple, .pink, .orange],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .clipShape(.rect(cornerRadius: 14))
                            }
                        }

                        Button {
                            do {
                                let image = try StatsShareService.renderSeasonCard(season: season, playerName: playerName, photos: selectedPhotos)
                                try StatsShareService.shareImage(image)
                            } catch let error as ShareError {
                                shareError = error
                            } catch {
                                shareError = .renderFailed
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "square.and.arrow.up")
                                Text("Share")
                            }
                            .font(.subheadline.bold())
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(FOATheme.gold)
                            .clipShape(.rect(cornerRadius: 14))
                        }
                    }
                    .padding(.horizontal, 24)
                }
                .padding(.vertical, 16)
            }
            .background(FOATheme.background)
            .preferredColorScheme(.dark)
            .navigationTitle("Share Season Stats")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(FOATheme.gold)
                }
            }
            .alert(item: $shareError) { error in
                Alert(
                    title: Text("Share Error"),
                    message: Text(error.errorDescription ?? "Something went wrong."),
                    dismissButton: .default(Text("OK"))
                )
            }
            .onChange(of: selectedItems) { _, newItems in
                Task {
                    let result = await StatsShareService.loadPhotos(from: newItems)
                    selectedPhotos = result.images
                    if result.hadErrors {
                        shareError = .photoLoadFailed
                    }
                }
            }
        }
    }

    private var photoPickerSection: some View {
        VStack(spacing: 12) {
            HStack {
                Text("ADD PHOTOS")
                    .font(.system(size: 11, weight: .heavy))
                    .tracking(1)
                    .foregroundStyle(.white.opacity(0.5))
                Spacer()
                Text("\(selectedPhotos.count)/5")
                    .font(.caption.bold())
                    .foregroundStyle(FOATheme.gold)
            }

            if !selectedPhotos.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Array(selectedPhotos.enumerated()), id: \.offset) { index, photo in
                            ZStack(alignment: .topTrailing) {
                                Color.clear
                                    .frame(width: 72, height: 72)
                                    .overlay {
                                        Image(uiImage: photo)
                                            .resizable()
                                            .aspectRatio(contentMode: .fill)
                                            .allowsHitTesting(false)
                                    }
                                    .clipShape(.rect(cornerRadius: 10))

                                Button {
                                    withAnimation(.spring(duration: 0.25)) {
                                        selectedPhotos.remove(at: index)
                                        selectedItems.remove(at: index)
                                    }
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.system(size: 18))
                                        .symbolRenderingMode(.palette)
                                        .foregroundStyle(.white, .black.opacity(0.6))
                                }
                                .offset(x: 4, y: -4)
                            }
                        }
                    }
                }
                .contentMargins(.horizontal, 0)
            }

            PhotosPicker(
                selection: $selectedItems,
                maxSelectionCount: 5,
                matching: .images,
                photoLibrary: .shared()
            ) {
                HStack(spacing: 8) {
                    Image(systemName: "photo.on.rectangle.angled")
                    Text(selectedPhotos.isEmpty ? "Choose Photos" : "Change Photos")
                }
                .font(.subheadline.bold())
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(Color.white.opacity(0.1))
                .clipShape(.rect(cornerRadius: 12))
            }
        }
        .padding(.horizontal, 24)
    }
}

private struct GameSharePreviewSheet: View {
    let game: GameLog
    let gameNumber: Int
    let seasonYear: Int
    let playerName: String
    @State private var selectedItems: [PhotosPickerItem] = []
    @State private var selectedPhotos: [UIImage] = []
    @State private var shareError: ShareError? = nil
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    GameShareCardView(game: game, gameNumber: gameNumber, seasonYear: seasonYear, playerName: playerName, photos: selectedPhotos)
                        .padding(.horizontal, 12)

                    gamePhotoPickerSection

                    VStack(spacing: 12) {
                        if StatsShareService.canShareToInstagramStories {
                            Button {
                                do {
                                    let image = try StatsShareService.renderGameCard(game: game, gameNumber: gameNumber, seasonYear: seasonYear, playerName: playerName, photos: selectedPhotos)
                                    try StatsShareService.shareToInstagramStories(image: image)
                                } catch let error as ShareError {
                                    shareError = error
                                } catch {
                                    shareError = .renderFailed
                                }
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: "camera.fill")
                                    Text("Share to Instagram Stories")
                                }
                                .font(.subheadline.bold())
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(
                                    LinearGradient(
                                        colors: [.purple, .pink, .orange],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .clipShape(.rect(cornerRadius: 14))
                            }
                        }

                        Button {
                            do {
                                let image = try StatsShareService.renderGameCard(game: game, gameNumber: gameNumber, seasonYear: seasonYear, playerName: playerName, photos: selectedPhotos)
                                try StatsShareService.shareImage(image)
                            } catch let error as ShareError {
                                shareError = error
                            } catch {
                                shareError = .renderFailed
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "square.and.arrow.up")
                                Text("Share")
                            }
                            .font(.subheadline.bold())
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(FOATheme.gold)
                            .clipShape(.rect(cornerRadius: 14))
                        }
                    }
                    .padding(.horizontal, 24)
                }
                .padding(.vertical, 16)
            }
            .background(FOATheme.background)
            .preferredColorScheme(.dark)
            .navigationTitle("Share Game Stats")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(FOATheme.gold)
                }
            }
            .alert(item: $shareError) { error in
                Alert(
                    title: Text("Share Error"),
                    message: Text(error.errorDescription ?? "Something went wrong."),
                    dismissButton: .default(Text("OK"))
                )
            }
            .onChange(of: selectedItems) { _, newItems in
                Task {
                    let result = await StatsShareService.loadPhotos(from: newItems)
                    selectedPhotos = result.images
                    if result.hadErrors {
                        shareError = .photoLoadFailed
                    }
                }
            }
        }
    }

    private var gamePhotoPickerSection: some View {
        VStack(spacing: 12) {
            HStack {
                Text("ADD PHOTOS")
                    .font(.system(size: 11, weight: .heavy))
                    .tracking(1)
                    .foregroundStyle(.white.opacity(0.5))
                Spacer()
                Text("\(selectedPhotos.count)/5")
                    .font(.caption.bold())
                    .foregroundStyle(FOATheme.gold)
            }

            if !selectedPhotos.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Array(selectedPhotos.enumerated()), id: \.offset) { index, photo in
                            ZStack(alignment: .topTrailing) {
                                Color.clear
                                    .frame(width: 72, height: 72)
                                    .overlay {
                                        Image(uiImage: photo)
                                            .resizable()
                                            .aspectRatio(contentMode: .fill)
                                            .allowsHitTesting(false)
                                    }
                                    .clipShape(.rect(cornerRadius: 10))

                                Button {
                                    withAnimation(.spring(duration: 0.25)) {
                                        selectedPhotos.remove(at: index)
                                        selectedItems.remove(at: index)
                                    }
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.system(size: 18))
                                        .symbolRenderingMode(.palette)
                                        .foregroundStyle(.white, .black.opacity(0.6))
                                }
                                .offset(x: 4, y: -4)
                            }
                        }
                    }
                }
                .contentMargins(.horizontal, 0)
            }

            PhotosPicker(
                selection: $selectedItems,
                maxSelectionCount: 5,
                matching: .images,
                photoLibrary: .shared()
            ) {
                HStack(spacing: 8) {
                    Image(systemName: "photo.on.rectangle.angled")
                    Text(selectedPhotos.isEmpty ? "Choose Photos" : "Change Photos")
                }
                .font(.subheadline.bold())
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(Color.white.opacity(0.1))
                .clipShape(.rect(cornerRadius: 12))
            }
        }
        .padding(.horizontal, 24)
    }
}
