import SwiftUI

nonisolated enum NCAADivision: String, CaseIterable, Sendable {
    case d1 = "d1"
    case d2 = "d2"
    case d3 = "d3"

    var displayName: String {
        switch self {
        case .d1: return "D1"
        case .d2: return "D2"
        case .d3: return "D3"
        }
    }

    var fullName: String {
        switch self {
        case .d1: return "NCAA D1 Men's Lacrosse"
        case .d2: return "NCAA D2 Men's Lacrosse"
        case .d3: return "NCAA D3 Men's Lacrosse"
        }
    }
}

nonisolated class GameDayService: Sendable {
    private let baseURL = "https://ncaa-api.henrygd.me"

    private func fetchWithRetry(from url: URL, retries: Int = 2) async throws -> Data {
        var lastError: Error?
        for attempt in 0...retries {
            do {
                if attempt > 0 {
                    try await Task.sleep(for: .milliseconds(500 * attempt))
                }
                var request = URLRequest(url: url)
                request.timeoutInterval = 20
                request.cachePolicy = .reloadIgnoringLocalCacheData
                let (data, response) = try await URLSession.shared.data(for: request)
                if let http = response as? HTTPURLResponse, http.statusCode == 429 || http.statusCode >= 500 {
                    lastError = URLError(.badServerResponse)
                    continue
                }
                if let http = response as? HTTPURLResponse,
                   let contentType = http.value(forHTTPHeaderField: "Content-Type"),
                   contentType.contains("text/html") {
                    lastError = URLError(.badServerResponse)
                    continue
                }
                if data.isEmpty {
                    lastError = URLError(.zeroByteResource)
                    continue
                }
                return data
            } catch {
                lastError = error
            }
        }
        throw lastError ?? URLError(.unknown)
    }

    func fetchScoreboard(for date: Date? = nil, division: NCAADivision = .d1) async throws -> [ScoreboardGame] {
        let datePath: String
        if let date {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(identifier: "America/New_York") ?? .current
            let year = calendar.component(.year, from: date)
            let month = calendar.component(.month, from: date)
            let day = calendar.component(.day, from: date)
            datePath = "/\(year)/\(String(format: "%02d", month))/\(String(format: "%02d", day))"
        } else {
            let now = Date()
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(identifier: "America/New_York") ?? .current
            let year = calendar.component(.year, from: now)
            let month = calendar.component(.month, from: now)
            let day = calendar.component(.day, from: now)
            datePath = "/\(year)/\(String(format: "%02d", month))/\(String(format: "%02d", day))"
        }
        let url = URL(string: "\(baseURL)/scoreboard/lacrosse-men/\(division.rawValue)\(datePath)")!
        let data = try await fetchWithRetry(from: url)
        let response = try JSONDecoder().decode(ScoreboardResponse.self, from: data)
        return response.games.map(\.game)
    }

    func fetchGameDetail(gameID: String) async throws -> ContestDetail? {
        let url = URL(string: "\(baseURL)/game/\(gameID)")!
        let data = try await fetchWithRetry(from: url)
        let response = try JSONDecoder().decode(GameDetailResponse.self, from: data)
        return response.contests.first
    }

    func fetchBoxscore(gameID: String) async throws -> BoxscoreResponse {
        let url = URL(string: "\(baseURL)/game/\(gameID)/boxscore")!
        let data = try await fetchWithRetry(from: url)
        return try JSONDecoder().decode(BoxscoreResponse.self, from: data)
    }

    func fetchPlayByPlay(gameID: String) async throws -> PlayByPlayResponse {
        let url = URL(string: "\(baseURL)/game/\(gameID)/play-by-play")!
        let data = try await fetchWithRetry(from: url)
        return try JSONDecoder().decode(PlayByPlayResponse.self, from: data)
    }

    func fetchTeamStats(gameID: String) async throws -> TeamStatsResponse {
        let url = URL(string: "\(baseURL)/game/\(gameID)/team-stats")!
        let data = try await fetchWithRetry(from: url)
        return try JSONDecoder().decode(TeamStatsResponse.self, from: data)
    }

    struct FaceoffTally: Sendable {
        var playerWins: [String: Int] = [:]
        var playerLosses: [String: Int] = [:]
        var teamWins: [String: Int] = [:]
        var totalFaceoffs: Int = 0
    }

    func parseFaceoffStats(gameID: String, teamNameMap: [String: String]) async -> FaceoffTally {
        guard let pbp = try? await fetchPlayByPlay(gameID: gameID) else { return FaceoffTally() }

        var tally = FaceoffTally()
        let teamLookup = buildTeamLookup(from: pbp.teams ?? [], teamNameMap: teamNameMap)

        for period in (pbp.periods ?? []) {
            for stat in (period.playbyplayStats ?? []) {
                let statTeamId = stat.teamId?.value.map { String($0) }
                for play in (stat.plays ?? []) {
                    guard let text = play.playText?.lowercased(), text.hasPrefix("faceoff") else { continue }
                    parseFaceoffPlay(text: text, tally: &tally, teamLookup: teamLookup, statTeamId: statTeamId)
                }
            }
        }
        return tally
    }

    private func buildTeamLookup(from teams: [PlayByPlayTeam], teamNameMap: [String: String]) -> [String: String] {
        var lookup: [String: String] = [:]
        for team in teams {
            lookup[team.name6Char.lowercased()] = team.teamId
            lookup[team.nameShort.lowercased()] = team.teamId
            let seoKey = team.nameShort.lowercased().replacingOccurrences(of: " ", with: "")
            lookup[seoKey] = team.teamId
        }
        for (key, val) in teamNameMap {
            lookup[key.lowercased()] = val
        }
        return lookup
    }

    private func parseFaceoffPlay(text: String, tally: inout FaceoffTally, teamLookup: [String: String], statTeamId: String?) {
        guard let wonRange = text.range(of: "won by ") else { return }
        let afterWon = String(text[wonRange.upperBound...])
        let winnerRaw: String
        if let commaIdx = afterWon.firstIndex(of: ",") {
            winnerRaw = String(afterWon[..<commaIdx]).trimmingCharacters(in: .whitespaces)
        } else if let parenIdx = afterWon.firstIndex(of: "(") {
            winnerRaw = String(afterWon[..<parenIdx]).trimmingCharacters(in: .whitespaces)
        } else {
            winnerRaw = afterWon.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        guard let vsRange = text.range(of: " vs ") else { return }
        let foPrefix = text[text.index(text.startIndex, offsetBy: 8)..<vsRange.lowerBound]
        let player1Raw = String(foPrefix).trimmingCharacters(in: .whitespaces)
        let afterVs = text[vsRange.upperBound...]
        let player2Raw: String
        if let wonIdx = afterVs.range(of: " won by ") {
            player2Raw = String(afterVs[..<wonIdx.lowerBound]).trimmingCharacters(in: .whitespaces)
        } else {
            return
        }

        let p1Key = normalizeName(player1Raw)
        let p2Key = normalizeName(player2Raw)
        let winnerKey = winnerRaw.lowercased()

        var winnerTeamId: String?
        if let statTeamId {
            winnerTeamId = statTeamId
        } else {
            for (key, tid) in teamLookup {
                if winnerKey.contains(key) || key.contains(winnerKey) {
                    winnerTeamId = tid
                    break
                }
            }
        }

        tally.totalFaceoffs += 1

        if let tid = winnerTeamId {
            tally.teamWins[tid, default: 0] += 1
        }

        if !p1Key.isEmpty && !p2Key.isEmpty {
            let p1IsWinner = isPlayerOnWinningTeam(playerName: player1Raw, winnerKey: winnerKey, teamLookup: teamLookup, allText: text)
            if p1IsWinner {
                tally.playerWins[p1Key, default: 0] += 1
                tally.playerLosses[p2Key, default: 0] += 1
            } else {
                tally.playerWins[p2Key, default: 0] += 1
                tally.playerLosses[p1Key, default: 0] += 1
            }
        }
    }

    private func isPlayerOnWinningTeam(playerName: String, winnerKey: String, teamLookup: [String: String], allText: String) -> Bool {
        let afterWon = allText.lowercased().split(separator: "won by ").last ?? ""
        let pickup = allText.lowercased().split(separator: "ground ball pickup by ").last ?? ""
        let nameTokens = playerName.lowercased().split(separator: " ").map(String.init)

        if nameTokens.count >= 2 {
            let last = nameTokens[0].trimmingCharacters(in: CharacterSet.punctuationCharacters)
            if String(afterWon).contains(last) || String(pickup).contains(last) {
                return true
            }
        }
        return false
    }

    private func normalizeName(_ raw: String) -> String {
        let parts = raw.trimmingCharacters(in: .whitespaces)
            .split(separator: " ")
            .map { $0.trimmingCharacters(in: CharacterSet.punctuationCharacters).lowercased() }
        if parts.count >= 2 {
            return "\(parts.last ?? "") \(parts.first ?? "")"
        }
        return parts.joined(separator: " ")
    }

    func fetchMatchups(for date: Date? = nil, division: NCAADivision = .d1, includeFaceoffs: Bool = false) async throws -> [GameMatchup] {
        let games = try await fetchScoreboard(for: date, division: division)

        let maxConcurrent = 6
        var matchups: [GameMatchup] = []

        for batchStart in stride(from: 0, to: games.count, by: maxConcurrent) {
            let batchEnd = min(batchStart + maxConcurrent, games.count)
            let batch = Array(games[batchStart..<batchEnd])

            let batchResults = await withTaskGroup(of: GameMatchup?.self) { group in
                for game in batch {
                    group.addTask {
                        await self.buildMatchup(from: game, includeFaceoffs: includeFaceoffs)
                    }
                }
                var results: [GameMatchup] = []
                for await matchup in group {
                    if let matchup { results.append(matchup) }
                }
                return results
            }
            matchups.append(contentsOf: batchResults)
        }

        return matchups.sorted { lhs, rhs in
            let order: [String: Int] = ["live": 0, "final": 1, "pre": 2]
            let lOrder = order[lhs.gameState] ?? 3
            let rOrder = order[rhs.gameState] ?? 3
            if lOrder != rOrder { return lOrder < rOrder }
            return lhs.startTime < rhs.startTime
        }
    }

    func fetchFaceoffStatsForMatchup(_ matchup: GameMatchup) async -> GameMatchup {
        guard matchup.gameState == "live" || matchup.gameState == "final" else { return matchup }

        let foStats = await fetchTeamFaceoffStatsFromAPI(gameID: matchup.id)
        return GameMatchup(
            id: matchup.id,
            homeTeam: matchup.homeTeam,
            awayTeam: matchup.awayTeam,
            homeScore: matchup.homeScore,
            awayScore: matchup.awayScore,
            homeColor: matchup.homeColor,
            awayColor: matchup.awayColor,
            homeRecord: matchup.homeRecord,
            awayRecord: matchup.awayRecord,
            homeRank: matchup.homeRank,
            awayRank: matchup.awayRank,
            gameState: matchup.gameState,
            startTime: matchup.startTime,
            currentPeriod: matchup.currentPeriod,
            contestClock: matchup.contestClock,
            finalMessage: matchup.finalMessage,
            homeConference: matchup.homeConference,
            awayConference: matchup.awayConference,
            homeFaceoffsWon: foStats.homeFOWon,
            awayFaceoffsWon: foStats.awayFOWon,
            totalFaceoffs: foStats.total,
            ncaaGameID: matchup.ncaaGameID
        )
    }

    func fetchTeamFaceoffStatsFromAPI(gameID: String) async -> (homeFOWon: Int, awayFOWon: Int, total: Int) {
        guard let teamStats = try? await fetchTeamStats(gameID: gameID) else {
            return await fetchFaceoffCountsFromPBP(gameID: gameID)
        }

        let teams = teamStats.teams ?? []
        let boxscores = teamStats.teamBoxscore ?? []

        var homeTeamId: Int?
        var awayTeamId: Int?
        for team in teams {
            if team.isHome {
                homeTeamId = Int(team.teamId)
            } else {
                awayTeamId = Int(team.teamId)
            }
        }

        var homeFOWon = 0
        var awayFOWon = 0
        for bs in boxscores {
            let won = Int(bs.teamStats?.faceoffsWon ?? "0") ?? 0
            if bs.teamId == homeTeamId {
                homeFOWon = won
            } else if bs.teamId == awayTeamId {
                awayFOWon = won
            }
        }

        if homeFOWon + awayFOWon == 0 {
            return await fetchFaceoffCountsFromPBP(gameID: gameID)
        }

        return (homeFOWon, awayFOWon, homeFOWon + awayFOWon)
    }

    func fetchFaceoffCountsFromPBP(gameID: String) async -> (homeFOWon: Int, awayFOWon: Int, total: Int) {
        guard let detail = try? await fetchGameDetail(gameID: gameID) else { return (0, 0, 0) }
        let teams = detail.teams ?? []
        guard teams.count >= 2 else { return (0, 0, 0) }

        var teamNameMap: [String: String] = [:]
        var homeTeamId: String?
        var awayTeamId: String?
        for team in teams {
            let tid = team.teamId
            if team.isHome {
                homeTeamId = tid
            } else {
                awayTeamId = tid
            }
            if let short = team.nameShort {
                teamNameMap[short.lowercased()] = tid
            }
            if let char6 = team.name6Char {
                teamNameMap[char6.lowercased()] = tid
            }
        }

        let tally = await parseFaceoffStats(gameID: gameID, teamNameMap: teamNameMap)
        guard tally.totalFaceoffs > 0 else { return (0, 0, 0) }

        let homeFO = homeTeamId.flatMap { tally.teamWins[$0] } ?? 0
        let awayFO = awayTeamId.flatMap { tally.teamWins[$0] } ?? 0

        return (homeFO, awayFO, tally.totalFaceoffs)
    }

    private func buildMatchup(from game: ScoreboardGame, includeFaceoffs: Bool = false) async -> GameMatchup? {
        var homeColor = Color.gray
        var awayColor = Color.gray
        var homeRecord = ""
        var awayRecord = ""
        var homeTeamId: String?
        var awayTeamId: String?

        var detailGameState = game.gameState
        var detailHomeScore = game.home.score
        var detailAwayScore = game.away.score
        var detailPeriod = game.currentPeriod
        var detailClock = game.contestClock
        var detailFinalMsg = game.finalMessage
        var detailStartTime = game.startTime

        if let detail = try? await fetchGameDetail(gameID: game.gameID) {
            for team in (detail.teams ?? []) {
                let color = colorFromHex(team.color ?? "#888888")
                let record = team.record ?? ""
                if team.isHome {
                    homeColor = color
                    homeRecord = record
                    homeTeamId = team.teamId
                    if let score = team.score {
                        detailHomeScore = "\(score)"
                    }
                } else {
                    awayColor = color
                    awayRecord = record
                    awayTeamId = team.teamId
                    if let score = team.score {
                        detailAwayScore = "\(score)"
                    }
                }
            }

            let normalizedState = detail.normalizedGameState
            let statePriority = ["live": 0, "final": 1, "pre": 2]
            let detailPri = statePriority[normalizedState] ?? 3
            let scoreboardPri = statePriority[game.gameState] ?? 3
            if detailPri < scoreboardPri {
                detailGameState = normalizedState
            }

            if let dp = detail.currentPeriod, !dp.isEmpty {
                detailPeriod = dp
            }
            if let dc = detail.clock, !dc.isEmpty {
                detailClock = dc
            }
            if let fm = detail.finalMessage, !fm.isEmpty {
                detailFinalMsg = fm
            }
            if let st = detail.startTime, !st.isEmpty, detailStartTime == "TBA" {
                detailStartTime = st
            }
        }

        var homeFOWon = 0
        var awayFOWon = 0
        var totalFO = 0

        if includeFaceoffs && (detailGameState == "live" || detailGameState == "final") {
            let foStats = await fetchTeamFaceoffStatsFromAPI(gameID: game.gameID)
            homeFOWon = foStats.homeFOWon
            awayFOWon = foStats.awayFOWon
            totalFO = foStats.total
        }

        return GameMatchup(
            id: game.gameID,
            homeTeam: game.home.names.short,
            awayTeam: game.away.names.short,
            homeScore: detailHomeScore,
            awayScore: detailAwayScore,
            homeColor: homeColor,
            awayColor: awayColor,
            homeRecord: homeRecord,
            awayRecord: awayRecord,
            homeRank: game.home.rank,
            awayRank: game.away.rank,
            gameState: detailGameState,
            startTime: detailStartTime,
            currentPeriod: detailPeriod,
            contestClock: detailClock,
            finalMessage: detailFinalMsg,
            homeConference: game.home.conferences.first?.conferenceSeo.replacingOccurrences(of: "-", with: " ").uppercased() ?? "",
            awayConference: game.away.conferences.first?.conferenceSeo.replacingOccurrences(of: "-", with: " ").uppercased() ?? "",
            homeFaceoffsWon: homeFOWon,
            awayFaceoffsWon: awayFOWon,
            totalFaceoffs: totalFO,
            ncaaGameID: game.gameID
        )
    }

    func fetchFaceoffPlayers(gameID: String, teams: [BoxscoreTeamInfo]?) async -> [FaceoffPlayer] {
        guard let boxscore = try? await fetchBoxscore(gameID: gameID),
              let teamBoxscores = boxscore.teamBoxscore else { return [] }

        let teamInfoMap: [Int: BoxscoreTeamInfo] = {
            var map: [Int: BoxscoreTeamInfo] = [:]
            for t in (teams ?? boxscore.teams ?? []) {
                if let tid = Int(t.teamId) {
                    map[tid] = t
                }
            }
            return map
        }()

        var teamNameMap: [String: String] = [:]
        for (tid, info) in teamInfoMap {
            teamNameMap[info.nameShort.lowercased()] = String(tid)
            let seoKey = info.nameShort.lowercased().replacingOccurrences(of: " ", with: "")
            teamNameMap[seoKey] = String(tid)
        }

        let tally = await parseFaceoffStats(gameID: gameID, teamNameMap: teamNameMap)
        let hasPBPData = tally.totalFaceoffs > 0

        var teamFOStats: (homeFOWon: Int, awayFOWon: Int, total: Int) = (0, 0, 0)
        if !hasPBPData {
            teamFOStats = await fetchTeamFaceoffStatsFromAPI(gameID: gameID)
        }

        var players: [FaceoffPlayer] = []
        for teamStats in teamBoxscores {
            let teamInfo = teamInfoMap[teamStats.teamId]
            let teamName = teamInfo?.nameShort ?? "Unknown"
            let teamColor = colorFromHex(teamInfo?.color ?? "#888888")

            for p in (teamStats.playerStats ?? []) {
                let posLower = p.position.lowercased()
                let isFO = posLower.contains("fo") || posLower == "f" || posLower == "fogo"
                let gb = Int(p.groundBalls) ?? 0

                if hasPBPData {
                    let nameKey = normalizeName("\(p.lastName), \(p.firstName)")
                    let altKey = "\(p.lastName) \(p.firstName)".lowercased()
                    let foWon = tally.playerWins[nameKey] ?? tally.playerWins[altKey] ?? 0
                    let foLost = tally.playerLosses[nameKey] ?? tally.playerLosses[altKey] ?? 0
                    let hasFOActivity = foWon > 0 || foLost > 0
                    let isMidWithHighGB = posLower == "m" && gb >= 5

                    if isFO || isMidWithHighGB || hasFOActivity || (p.position.isEmpty && gb >= 5) {
                        players.append(FaceoffPlayer(
                            id: "\(teamStats.teamId)-\(p.number)",
                            name: formatName(first: p.firstName, last: p.lastName),
                            number: p.number,
                            teamName: teamName,
                            teamColor: teamColor,
                            groundBalls: gb,
                            faceoffsWon: foWon,
                            faceoffsLost: foLost,
                            position: p.position.uppercased()
                        ))
                    }
                } else if isFO || (posLower == "m" && gb >= 3) || (p.position.isEmpty && gb >= 5) {
                    players.append(FaceoffPlayer(
                        id: "\(teamStats.teamId)-\(p.number)",
                        name: formatName(first: p.firstName, last: p.lastName),
                        number: p.number,
                        teamName: teamName,
                        teamColor: teamColor,
                        groundBalls: gb,
                        faceoffsWon: 0,
                        faceoffsLost: 0,
                        position: p.position.uppercased()
                    ))
                }
            }
        }

        return players.sorted { lhs, rhs in
            let lTotal = lhs.faceoffsWon + lhs.faceoffsLost
            let rTotal = rhs.faceoffsWon + rhs.faceoffsLost
            if lTotal != rTotal { return lTotal > rTotal }
            return lhs.groundBalls > rhs.groundBalls
        }
    }

    private func formatName(first: String, last: String) -> String {
        let f = first.prefix(1).uppercased() + first.dropFirst().lowercased()
        let l = last.prefix(1).uppercased() + last.dropFirst().lowercased()
        return "\(f) \(l)"
    }

    private func colorFromHex(_ hex: String) -> Color {
        var hexSanitized = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        hexSanitized = hexSanitized.replacingOccurrences(of: "#", with: "")

        var rgb: UInt64 = 0
        Scanner(string: hexSanitized).scanHexInt64(&rgb)

        let r = Double((rgb & 0xFF0000) >> 16) / 255.0
        let g = Double((rgb & 0x00FF00) >> 8) / 255.0
        let b = Double(rgb & 0x0000FF) / 255.0

        return Color(red: r, green: g, blue: b)
    }
}
