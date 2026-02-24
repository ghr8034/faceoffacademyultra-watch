import SwiftUI

struct StatsShareCardView: View {
    let season: Season
    let playerName: String
    var photos: [UIImage] = []

    var body: some View {
        VStack(spacing: 0) {
            headerSection
            if !photos.isEmpty {
                photoStrip
            }
            statsGrid
            footerSection
        }
        .frame(width: 390)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.06, green: 0.06, blue: 0.08),
                    Color(red: 0.10, green: 0.10, blue: 0.12),
                    Color(red: 0.06, green: 0.06, blue: 0.08)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .clipShape(.rect(cornerRadius: 24))
        .overlay(
            RoundedRectangle(cornerRadius: 24)
                .strokeBorder(
                    LinearGradient(
                        colors: [FOATheme.gold.opacity(0.6), FOATheme.gold.opacity(0.1), FOATheme.gold.opacity(0.3)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.5
                )
        )
    }

    private var headerSection: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: "figure.lacrosse")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(FOATheme.gold)

                VStack(alignment: .leading, spacing: 2) {
                    Text("FACEOFF ACADEMY")
                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                        .tracking(2)
                        .foregroundStyle(FOATheme.gold)
                    Text("ULTRA")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .tracking(3)
                        .foregroundStyle(FOATheme.gold.opacity(0.6))
                }

                Spacer()

                Text(verbatim: "\(season.year)")
                    .font(.system(size: 32, weight: .black, design: .rounded))
                    .foregroundStyle(.white.opacity(0.15))
            }

            if !playerName.isEmpty {
                Text(playerName.uppercased())
                    .font(.system(size: 22, weight: .heavy, design: .rounded))
                    .tracking(1)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if season.totalFaceoffAttempts > 0 {
                HStack(spacing: 12) {
                    Text(String(format: "%.1f%%", season.faceoffPercentage))
                        .font(.system(size: 48, weight: .black, design: .rounded))
                        .foregroundStyle(foPercentageGradient(season.faceoffPercentage))

                    VStack(alignment: .leading, spacing: 2) {
                        Text("FACEOFF")
                            .font(.system(size: 11, weight: .heavy))
                            .foregroundStyle(.white.opacity(0.5))
                        Text("WIN RATE")
                            .font(.system(size: 11, weight: .heavy))
                            .foregroundStyle(.white.opacity(0.5))
                    }

                    Spacer()
                }
                .padding(.top, 4)
            }
        }
        .padding(24)
        .padding(.top, 4)
    }

    private var photoStrip: some View {
        HStack(spacing: 3) {
            ForEach(Array(photos.enumerated()), id: \.offset) { _, photo in
                Color.clear
                    .frame(maxWidth: .infinity)
                    .frame(height: photos.count == 1 ? 200.0 : 140.0)
                    .overlay {
                        Image(uiImage: photo)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .allowsHitTesting(false)
                    }
                    .clipShape(.rect(cornerRadius: 8))
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 12)
    }

    private var statsGrid: some View {
        VStack(spacing: 1) {
            HStack(spacing: 1) {
                statCell(value: "\(season.totalFaceoffsWon)", label: "FO WON", color: .green)
                statCell(value: "\(season.totalFaceoffsLost)", label: "FO LOST", color: .red)
                statCell(value: "\(season.totalFaceoffAttempts)", label: "FO ATT", color: .white)
            }

            HStack(spacing: 1) {
                statCell(value: "\(season.totalGoals)", label: "GOALS", color: FOATheme.gold)
                statCell(value: "\(season.totalAssists)", label: "ASSISTS", color: .cyan)
                statCell(value: "\(season.totalPoints)", label: "POINTS", color: .purple)
            }

            HStack(spacing: 1) {
                statCell(value: "\(season.totalGroundBalls)", label: "GROUND BALLS", color: .orange)
                statCell(value: "\(season.games.count)", label: "GAMES PLAYED", color: .white)
            }
        }
        .padding(.horizontal, 24)
    }

    private func statCell(value: String, label: String, color: Color) -> some View {
        VStack(spacing: 6) {
            Text(value)
                .font(.system(size: 28, weight: .black, design: .rounded))
                .foregroundStyle(color)
            Text(label)
                .font(.system(size: 9, weight: .bold))
                .tracking(0.5)
                .foregroundStyle(.white.opacity(0.4))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(Color.white.opacity(0.04))
        .clipShape(.rect(cornerRadius: 12))
    }

    private var footerSection: some View {
        HStack {
            Text("\(season.year) SEASON STATS")
                .font(.system(size: 10, weight: .bold))
                .tracking(1)
                .foregroundStyle(.white.opacity(0.3))
            Spacer()
            Text("FOA ULTRA")
                .font(.system(size: 10, weight: .heavy, design: .rounded))
                .tracking(1)
                .foregroundStyle(FOATheme.gold.opacity(0.4))
        }
        .padding(24)
    }

    private func foPercentageGradient(_ pct: Double) -> LinearGradient {
        let color: Color = if pct >= 60 { .green } else if pct >= 50 { FOATheme.gold } else if pct >= 40 { .orange } else { .red }
        return LinearGradient(colors: [color, color.opacity(0.7)], startPoint: .top, endPoint: .bottom)
    }
}

struct GameShareCardView: View {
    let game: GameLog
    let gameNumber: Int
    let seasonYear: Int
    let playerName: String
    var photos: [UIImage] = []

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 8) {
                HStack(spacing: 10) {
                    Image(systemName: "figure.lacrosse")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(FOATheme.gold)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("FACEOFF ACADEMY")
                            .font(.system(size: 10, weight: .heavy, design: .rounded))
                            .tracking(2)
                            .foregroundStyle(FOATheme.gold)
                        Text("ULTRA")
                            .font(.system(size: 8, weight: .bold, design: .rounded))
                            .tracking(3)
                            .foregroundStyle(FOATheme.gold.opacity(0.6))
                    }

                    Spacer()
                }

                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    if !playerName.isEmpty {
                        Text(playerName.uppercased())
                            .font(.system(size: 18, weight: .heavy, design: .rounded))
                            .foregroundStyle(.white)
                    }
                    Spacer()
                    Text("GAME \(gameNumber)")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.4))
                }

                if !game.opponent.isEmpty {
                    HStack {
                        Text("vs \(game.opponent.uppercased())")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(FOATheme.gold)
                        Spacer()
                        Text(game.date.formatted(.dateTime.month(.abbreviated).day().year()))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.white.opacity(0.4))
                    }
                }

                if game.faceoffAttempts > 0 {
                    Text(String(format: "%.0f%%", game.faceoffPercentage))
                        .font(.system(size: 56, weight: .black, design: .rounded))
                        .foregroundStyle(gamePercentageColor(game.faceoffPercentage))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 4)

                    Text("FACEOFF WIN RATE")
                        .font(.system(size: 10, weight: .heavy))
                        .tracking(1)
                        .foregroundStyle(.white.opacity(0.4))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(24)
            .padding(.top, 4)

            if !photos.isEmpty {
                HStack(spacing: 3) {
                    ForEach(Array(photos.enumerated()), id: \.offset) { _, photo in
                        Color.clear
                            .frame(maxWidth: .infinity)
                            .frame(height: photos.count == 1 ? 200.0 : 140.0)
                            .overlay {
                                Image(uiImage: photo)
                                    .resizable()
                                    .aspectRatio(contentMode: .fill)
                                    .allowsHitTesting(false)
                            }
                            .clipShape(.rect(cornerRadius: 8))
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 8)
            }

            HStack(spacing: 1) {
                gameStatBlock(value: "\(game.faceoffsWon)/\(game.faceoffAttempts)", label: "FO")
                gameStatBlock(value: "\(game.goals)", label: "G")
                gameStatBlock(value: "\(game.assists)", label: "A")
                gameStatBlock(value: "\(game.groundBalls)", label: "GB")
                gameStatBlock(value: "\(game.points)", label: "PTS")
            }
            .padding(.horizontal, 24)

            HStack {
                Text("\(seasonYear) SEASON")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(1)
                    .foregroundStyle(.white.opacity(0.3))
                Spacer()
                Text("FOA ULTRA")
                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                    .tracking(1)
                    .foregroundStyle(FOATheme.gold.opacity(0.4))
            }
            .padding(24)
        }
        .frame(width: 390)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.06, green: 0.06, blue: 0.08),
                    Color(red: 0.10, green: 0.10, blue: 0.12),
                    Color(red: 0.06, green: 0.06, blue: 0.08)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .clipShape(.rect(cornerRadius: 24))
        .overlay(
            RoundedRectangle(cornerRadius: 24)
                .strokeBorder(
                    LinearGradient(
                        colors: [FOATheme.gold.opacity(0.6), FOATheme.gold.opacity(0.1), FOATheme.gold.opacity(0.3)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.5
                )
        )
    }

    private func gameStatBlock(value: String, label: String) -> some View {
        VStack(spacing: 6) {
            Text(value)
                .font(.system(size: 22, weight: .black, design: .rounded))
                .foregroundStyle(.white)
            Text(label)
                .font(.system(size: 9, weight: .bold))
                .tracking(0.5)
                .foregroundStyle(.white.opacity(0.4))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(Color.white.opacity(0.04))
        .clipShape(.rect(cornerRadius: 12))
    }

    private func gamePercentageColor(_ pct: Double) -> Color {
        if pct >= 60 { return .green }
        if pct >= 50 { return FOATheme.gold }
        if pct >= 40 { return .orange }
        return .red
    }
}
