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

    /// Division ID for laxshop API (1, 2, 3)
    var laxDivisionId: String {
        switch self {
        case .d1: return "1"
        case .d2: return "2"
        case .d3: return "3"
        }
    }
}

// MARK: - SSL Bypass for laxshop.com

private final class LaxSSLDelegate: NSObject, URLSessionDelegate, Sendable {
    nonisolated func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        if challenge.protectionSpace.host == "www.laxshop.com",
           let trust = challenge.protectionSpace.serverTrust {
            completionHandler(.useCredential, URLCredential(trust: trust))
        } else {
            completionHandler(.performDefaultHandling, nil)
        }
    }
}

// MARK: - GameDayService

nonisolated class GameDayService: Sendable {
    private let baseURL = "https://www.laxshop.com/shopify_stats.php"

    private static let sslDelegate = LaxSSLDelegate()
    private static let urlSession: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        return URLSession(configuration: config, delegate: sslDelegate, delegateQueue: nil)
    }()

    // Conference name lookup cache
    private static let conferenceCache = ConferenceCache()

    private func fetchWithRetry(from url: URL, retries: Int = 2) async throws -> Data {
        var lastError: Error?
        for attempt in 0...retries {
            do {
                if attempt > 0 {
                    try await Task.sleep(for: .milliseconds(300 * attempt))
                }
                let (data, response) = try await Self.urlSession.data(from: url)
                if let http = response as? HTTPURLResponse, http.statusCode == 429 || http.statusCode >= 500 {
                    lastError = URLError(.badServerResponse)
                    continue
                }
                return data
            } catch {
                lastError = error
            }
        }
        throw lastError ?? URLError(.unknown)
    }

    private func buildURL(action: String, params: [String: String] = [:]) -> URL {
        var components = URLComponents(string: baseURL)!
        var queryItems = [URLQueryItem(name: "action", value: action)]
        for (key, value) in params {
            queryItems.append(URLQueryItem(name: key, value: value))
        }
        components.queryItems = queryItems
        return components.url!
    }

    // MARK: - Team color/info cache (populated from getLastGames)

    private static let teamInfoCache = TeamInfoCache()

    // MARK: - Fetch Scores (main scoreboard)

    func fetchMatchups(for date: Date? = nil, division: NCAADivision = .d1, includeFaceoffs: Bool = false) async throws -> [GameMatchup] {
        // Load conference and team info caches in parallel
        async let confLoad: Void = Self.conferenceCache.loadIfNeeded(division: division, service: self)
        async let teamLoad: Void = Self.teamInfoCache.loadIfNeeded(division: division, service: self)
        _ = await (confLoad, teamLoad)

        let dateStr: String
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        if let date {
            dateStr = formatter.string(from: date)
        } else {
            dateStr = formatter.string(from: Date())
        }

        // Always use getScores for the specific date (most reliable for any date)
        let scoresGames = try await fetchScores(dateBegin: dateStr, division: division)

        if !scoresGames.isEmpty {
            return scoresGames.map { mapLaxGameToMatchup($0, division: division) }
                .sorted(by: sortMatchups)
        }

        // If getScores returned empty, try getLastGames (has recent games with full team info)
        let lastGames = try await fetchLastGames(division: division)
        let dateGames = lastGames.filter { $0.date == dateStr }

        return dateGames.map { mapLaxGameToMatchup($0, division: division) }
            .sorted(by: sortMatchups)
    }

    // MARK: - API Calls

    func fetchLastGames(division: NCAADivision) async throws -> [LaxGame] {
        let year = Calendar.current.component(.year, from: Date())
        let url = buildURL(action: "getLastGames", params: [
            "division": division.laxDivisionId,
            "year": String(year)
        ])
        let data = try await fetchWithRetry(from: url)
        return try JSONDecoder().decode([LaxGame].self, from: data)
    }

    func fetchScores(dateBegin: String, division: NCAADivision, conference: String? = nil) async throws -> [LaxGame] {
        var params = [
            "dateBegin": dateBegin,
            "division": division.laxDivisionId
        ]
        if let conference, conference != "all" {
            params["conference"] = conference
        }
        let url = buildURL(action: "getScores", params: params)
        let data = try await fetchWithRetry(from: url)
        let response = try JSONDecoder().decode(LaxScoresResponse.self, from: data)
        return response.games.gamesByDate.values.flatMap { $0 }
    }

    func fetchMatch(gameID: String) async throws -> LaxMatchResponse {
        let year = Calendar.current.component(.year, from: Date())
        let url = buildURL(action: "getMatch", params: [
            "game_id": gameID,
            "year": String(year)
        ])
        let data = try await fetchWithRetry(from: url)
        return try JSONDecoder().decode(LaxMatchResponse.self, from: data)
    }

    func fetchConferences(division: NCAADivision) async throws -> [LaxConference] {
        let url = buildURL(action: "getConferences", params: [
            "division": division.laxDivisionId
        ])
        let data = try await fetchWithRetry(from: url)
        let response = try JSONDecoder().decode(LaxConferencesResponse.self, from: data)
        return response.conferences
    }

    // MARK: - Faceoff Stats (from match detail)

    func fetchFaceoffStatsForMatchup(_ matchup: GameMatchup) async -> GameMatchup {
        guard matchup.gameState == "live" || matchup.gameState == "final" else { return matchup }

        guard let match = try? await fetchMatch(gameID: matchup.id) else { return matchup }

        // Aggregate team-level stats from player data
        let homeStats = aggregateTeamStats(from: match.players?.home_stats ?? [])
        let awayStats = aggregateTeamStats(from: match.players?.away_stats ?? [])

        let homeFOWon = Int(homeStats.faceoffsWon ?? "0") ?? 0
        let awayFOWon = Int(awayStats.faceoffsWon ?? "0") ?? 0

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
            homeFaceoffsWon: homeFOWon,
            awayFaceoffsWon: awayFOWon,
            totalFaceoffs: homeFOWon + awayFOWon,
            homeTeamStats: homeStats,
            awayTeamStats: awayStats
        )
    }

    func fetchFaceoffPlayers(gameID: String, teams: [Any]?) async -> [FaceoffPlayer] {
        guard let match = try? await fetchMatch(gameID: gameID) else { return [] }

        let homeTeamName = capitalize(match.game_data?.home_name ?? "Home")
        let awayTeamName = capitalize(match.game_data?.away_name ?? "Away")
        let homeColor = colorFromHex(match.teams?.home_team?.first?.main_color ?? "888888")
        let awayColor = colorFromHex(match.teams?.away_team?.first?.main_color ?? "888888")

        var players: [FaceoffPlayer] = []

        // Home team faceoff players
        for p in (match.players?.home_stats ?? []) {
            let foTaken = Int(p.faceoffs_taken ?? "0") ?? 0
            let foWon = Int(p.faceoffs_won ?? "0") ?? 0
            guard foTaken > 0 else { continue }

            players.append(FaceoffPlayer(
                id: "\(p.player_id ?? "0")-home",
                name: p.name ?? "Unknown",
                number: p.array_index?.value,
                teamName: homeTeamName,
                teamColor: homeColor,
                groundBalls: Int(p.ground_balls ?? "0") ?? 0,
                faceoffsWon: foWon,
                faceoffsLost: foTaken - foWon,
                position: "FO"
            ))
        }

        // Away team faceoff players
        for p in (match.players?.away_stats ?? []) {
            let foTaken = Int(p.faceoffs_taken ?? "0") ?? 0
            let foWon = Int(p.faceoffs_won ?? "0") ?? 0
            guard foTaken > 0 else { continue }

            players.append(FaceoffPlayer(
                id: "\(p.player_id ?? "0")-away",
                name: p.name ?? "Unknown",
                number: p.array_index?.value,
                teamName: awayTeamName,
                teamColor: awayColor,
                groundBalls: Int(p.ground_balls ?? "0") ?? 0,
                faceoffsWon: foWon,
                faceoffsLost: foTaken - foWon,
                position: "FO"
            ))
        }

        return players.sorted { lhs, rhs in
            let lTotal = lhs.faceoffsWon + lhs.faceoffsLost
            let rTotal = rhs.faceoffsWon + rhs.faceoffsLost
            if lTotal != rTotal { return lTotal > rTotal }
            return lhs.groundBalls > rhs.groundBalls
        }
    }

    // MARK: - Mapping Helpers

    private func mapLaxGameToMatchup(_ game: LaxGame, division: NCAADivision) -> GameMatchup {
        let homeTeamInfo = game.home_team?.first
        let awayTeamInfo = game.away_team?.first

        // Get colors from embedded team info, or fall back to cached team info
        let homeName = game.home_name ?? homeTeamInfo?.name ?? ""
        let awayName = game.away_name ?? awayTeamInfo?.name ?? ""
        let cachedHome = Self.teamInfoCache.info(for: homeName)
        let cachedAway = Self.teamInfoCache.info(for: awayName)

        let homeColorHex = homeTeamInfo?.main_color ?? cachedHome?.main_color ?? "888888"
        let awayColorHex = awayTeamInfo?.main_color ?? cachedAway?.main_color ?? "888888"
        let homeColor = colorFromHex(homeColorHex)
        let awayColor = colorFromHex(awayColorHex)

        let homeWins = game.home_wins ?? homeTeamInfo?.wins ?? ""
        let homeLosses = game.home_losses ?? homeTeamInfo?.losses ?? ""
        let awayWins = game.away_wins ?? awayTeamInfo?.wins ?? ""
        let awayLosses = game.away_losses ?? awayTeamInfo?.losses ?? ""

        let homeRecord = !homeWins.isEmpty ? "\(homeWins)-\(homeLosses)" : ""
        let awayRecord = !awayWins.isEmpty ? "\(awayWins)-\(awayLosses)" : ""

        let homeRank = game.home_rank ?? homeTeamInfo?.rank ?? ""
        let awayRank = game.away_rank ?? awayTeamInfo?.rank ?? ""

        // Map game_status to internal state
        let gameState: String
        switch (game.game_status ?? game.clock_status ?? "").uppercased() {
        case "FINAL": gameState = "final"
        case "LIVE": gameState = "live"
        default: gameState = "pre"
        }

        // Conference names from embedded team info, cached team info, or conference cache
        let homeConf = homeTeamInfo?.conference_name
            ?? cachedHome?.conference_name
            ?? Self.conferenceCache.name(for: game.home_conference_id ?? "", division: division)
        let awayConf = awayTeamInfo?.conference_name
            ?? cachedAway?.conference_name
            ?? Self.conferenceCache.name(for: game.away_conference_id ?? "", division: division)

        return GameMatchup(
            id: game.game_id,
            homeTeam: capitalize(game.home_name ?? homeTeamInfo?.name ?? "TBD"),
            awayTeam: capitalize(game.away_name ?? awayTeamInfo?.name ?? "TBD"),
            homeScore: game.home_goals ?? "",
            awayScore: game.away_goals ?? "",
            homeColor: homeColor,
            awayColor: awayColor,
            homeRecord: homeRecord,
            awayRecord: awayRecord,
            homeRank: (homeRank == "0" || homeRank.isEmpty) ? "" : homeRank,
            awayRank: (awayRank == "0" || awayRank.isEmpty) ? "" : awayRank,
            gameState: gameState,
            startTime: game.time ?? "TBA",
            currentPeriod: gameState == "live" ? (game.quarter ?? "") : "",
            contestClock: "",
            finalMessage: gameState == "final" ? (game.clock_status ?? "FINAL") : "",
            homeConference: homeConf.uppercased(),
            awayConference: awayConf.uppercased(),
            homeFaceoffsWon: 0,
            awayFaceoffsWon: 0,
            totalFaceoffs: 0,
            homeTeamStats: nil,
            awayTeamStats: nil
        )
    }

    private func aggregateTeamStats(from players: [LaxPlayerStat]) -> TeamLacrosseStats {
        var totalGoals = 0, totalAssists = 0, totalGB = 0, totalTO = 0, totalCT = 0
        var totalFOWon = 0, totalFOTaken = 0

        for p in players {
            totalGoals += Int(p.goals ?? "0") ?? 0
            totalAssists += Int(p.assists ?? "0") ?? 0
            totalGB += Int(p.ground_balls ?? "0") ?? 0
            totalTO += Int(p.turnovers ?? "0") ?? 0
            totalCT += Int(p.caused_turnovers ?? "0") ?? 0
            totalFOWon += Int(p.faceoffs_won ?? "0") ?? 0
            totalFOTaken += Int(p.faceoffs_taken ?? "0") ?? 0
        }

        return TeamLacrosseStats(
            faceoffsWon: String(totalFOWon),
            faceoffsLost: String(totalFOTaken - totalFOWon),
            groundBalls: String(totalGB),
            goals: String(totalGoals),
            assists: String(totalAssists),
            turnovers: String(totalTO),
            causedTurnovers: String(totalCT)
        )
    }

    private func sortMatchups(_ lhs: GameMatchup, _ rhs: GameMatchup) -> Bool {
        let order: [String: Int] = ["live": 0, "final": 1, "pre": 2]
        let lOrder = order[lhs.gameState] ?? 3
        let rOrder = order[rhs.gameState] ?? 3
        if lOrder != rOrder { return lOrder < rOrder }
        return lhs.startTime < rhs.startTime
    }

    private func capitalize(_ name: String) -> String {
        name.split(separator: " ").map { word in
            word.prefix(1).uppercased() + word.dropFirst().lowercased()
        }.joined(separator: " ")
    }

    private func colorFromHex(_ hex: String) -> Color {
        var hexSanitized = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        hexSanitized = hexSanitized.replacingOccurrences(of: "#", with: "")

        guard hexSanitized.count >= 6 else { return .gray }

        var rgb: UInt64 = 0
        Scanner(string: hexSanitized).scanHexInt64(&rgb)

        let r = Double((rgb & 0xFF0000) >> 16) / 255.0
        let g = Double((rgb & 0x00FF00) >> 8) / 255.0
        let b = Double(rgb & 0x0000FF) / 255.0

        return Color(red: r, green: g, blue: b)
    }
}

// MARK: - Conference Cache

private final class ConferenceCache: Sendable {
    private let lock = NSLock()
    private var _cache: [String: [String: String]] = [:] // division -> (id -> name)

    func loadIfNeeded(division: NCAADivision, service: GameDayService) async {
        let key = division.laxDivisionId
        lock.lock()
        let needsLoad = _cache[key] == nil
        lock.unlock()

        guard needsLoad else { return }

        if let conferences = try? await service.fetchConferences(division: division) {
            var lookup: [String: String] = [:]
            for conf in conferences {
                lookup[conf.value] = conf.label
            }
            lock.lock()
            _cache[key] = lookup
            lock.unlock()
        }
    }

    func name(for id: String, division: NCAADivision) -> String {
        lock.lock()
        defer { lock.unlock() }
        return _cache[division.laxDivisionId]?[id] ?? ""
    }
}

// MARK: - Team Info Cache (colors, conference names from getLastGames)

private final class TeamInfoCache: Sendable {
    private let lock = NSLock()
    private var _cache: [String: [String: LaxTeamInfo]] = [:] // division -> (team_name -> info)

    func loadIfNeeded(division: NCAADivision, service: GameDayService) async {
        let key = division.laxDivisionId
        lock.lock()
        let needsLoad = _cache[key] == nil
        lock.unlock()

        guard needsLoad else { return }

        if let games = try? await service.fetchLastGames(division: division) {
            var lookup: [String: LaxTeamInfo] = [:]
            for game in games {
                if let homeInfo = game.home_team?.first {
                    lookup[homeInfo.name.lowercased()] = homeInfo
                }
                if let awayInfo = game.away_team?.first {
                    lookup[awayInfo.name.lowercased()] = awayInfo
                }
            }
            lock.lock()
            _cache[key] = lookup
            lock.unlock()
        }
    }

    func info(for teamName: String) -> LaxTeamInfo? {
        lock.lock()
        defer { lock.unlock() }
        let key = teamName.lowercased()
        for divisionCache in _cache.values {
            if let info = divisionCache[key] {
                return info
            }
        }
        return nil
    }
}
