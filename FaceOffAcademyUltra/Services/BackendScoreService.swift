import SwiftUI

nonisolated struct BackendScoreboardResponse: Codable, Sendable {
    let division: String
    let date: String
    let games: [BackendScrapedGame]
    let scrapedAt: String
}

nonisolated struct BackendScrapedGame: Codable, Sendable {
    let awayTeam: String
    let homeTeam: String
    let awayScore: String
    let homeScore: String
    let awayRecord: String
    let homeRecord: String
    let gameState: String
    let contestId: String
    let awayLinescores: [String]
    let homeLinescores: [String]
}

nonisolated struct BackendBoxscoreResponse: Codable, Sendable {
    let contestId: String
    let faceoffs: BackendFaceoffData
    let scrapedAt: String
}

nonisolated struct BackendCombinedFaceoffResponse: Codable, Sendable {
    let gameId: String
    let contestId: String?
    let hasFaceoffData: Bool
    let faceoffs: BackendCombinedFaceoffResult
    let fetchedAt: String
}

nonisolated struct BackendCombinedFaceoffResult: Codable, Sendable {
    let source: String
    let homeFOWon: Int
    let awayFOWon: Int
    let total: Int
}

nonisolated struct BackendFaceoffData: Codable, Sendable {
    let teams: [BackendFaceoffTeam]
    let players: [BackendFaceoffPlayer]
}

nonisolated struct BackendFaceoffTeam: Codable, Sendable {
    let teamName: String
    let faceoffsWon: Int
    let faceoffsLost: Int
}

nonisolated struct BackendFaceoffPlayer: Codable, Sendable {
    let name: String
    let team: String
    let faceoffsWon: Int
    let faceoffsLost: Int
    let groundBalls: Int
}

nonisolated class BackendScoreService: Sendable {
    private let baseURL: String = {
        if let url = ProcessInfo.processInfo.environment["EXPO_PUBLIC_RORK_API_BASE_URL"], !url.isEmpty {
            return url + "/api/scores"
        }
        if let url = Bundle.main.object(forInfoDictionaryKey: "API_BASE_URL") as? String, !url.isEmpty {
            return url + "/api/scores"
        }
        return ""
    }()
    private let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        config.urlCache = nil
        config.timeoutIntervalForRequest = 15
        return URLSession(configuration: config)
    }()

    var isAvailable: Bool {
        !baseURL.isEmpty
    }

    func fetchScoreboard(for date: Date? = nil, division: NCAADivision = .d1) async throws -> [GameMatchup] {
        guard isAvailable else { return [] }

        var urlString = "\(baseURL)/scoreboard/\(division.rawValue)"
        if let date {
            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy-MM-dd"
            formatter.timeZone = TimeZone(identifier: "America/New_York")
            urlString += "?date=\(formatter.string(from: date))"
        }

        let cacheBust = Int(Date().timeIntervalSince1970)
        let separator = urlString.contains("?") ? "&" : "?"
        guard let finalURL = URL(string: "\(urlString)\(separator)_cb=\(cacheBust)") else { return [] }

        var request = URLRequest(url: finalURL)
        request.timeoutInterval = 15
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        request.setValue("no-cache, no-store", forHTTPHeaderField: "Cache-Control")

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            return []
        }

        let decoded = try JSONDecoder().decode(BackendScoreboardResponse.self, from: data)
        return decoded.games.map { game in
            GameMatchup(
                id: "ncaa-stats-\(game.contestId.isEmpty ? "\(game.awayTeam)-\(game.homeTeam)" : game.contestId)",
                homeTeam: game.homeTeam,
                awayTeam: game.awayTeam,
                homeScore: game.homeScore,
                awayScore: game.awayScore,
                homeColor: .gray,
                awayColor: .gray,
                homeRecord: game.homeRecord,
                awayRecord: game.awayRecord,
                homeRank: "",
                awayRank: "",
                gameState: game.gameState,
                startTime: "",
                currentPeriod: "",
                contestClock: "",
                finalMessage: game.gameState == "final" ? "FINAL" : "",
                homeConference: "",
                awayConference: "",
                homeFaceoffsWon: 0,
                awayFaceoffsWon: 0,
                totalFaceoffs: 0,
                ncaaGameID: nil,
                ncaaHomeIsESPNHome: nil,
                backendContestId: game.contestId.isEmpty ? nil : game.contestId,
                homeLinescores: game.homeLinescores.isEmpty ? nil : game.homeLinescores,
                awayLinescores: game.awayLinescores.isEmpty ? nil : game.awayLinescores
            )
        }
    }

    func fetchFaceoffStats(contestId: String, homeTeam: String = "", awayTeam: String = "") async -> (homeFOWon: Int, awayFOWon: Int, total: Int) {
        guard isAvailable, !contestId.isEmpty else { return (0, 0, 0) }

        let urlString = "\(baseURL)/boxscore/\(contestId)"
        let cacheBust = Int(Date().timeIntervalSince1970)
        guard let url = URL(string: "\(urlString)?_cb=\(cacheBust)") else { return (0, 0, 0) }

        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        request.setValue("no-cache, no-store", forHTTPHeaderField: "Cache-Control")

        guard let (data, response) = try? await session.data(for: request),
              let http = response as? HTTPURLResponse, http.statusCode == 200,
              let decoded = try? JSONDecoder().decode(BackendBoxscoreResponse.self, from: data) else {
            return (0, 0, 0)
        }

        let teams = decoded.faceoffs.teams
        guard teams.count >= 2 else { return (0, 0, 0) }

        if !homeTeam.isEmpty {
            let homeNorm = normalizeForMatch(homeTeam)
            let awayNorm = normalizeForMatch(awayTeam)
            var homeFO = 0
            var awayFO = 0
            for team in teams {
                let tn = normalizeForMatch(team.teamName)
                if fuzzyMatch(tn, homeNorm) {
                    homeFO = team.faceoffsWon
                } else if fuzzyMatch(tn, awayNorm) {
                    awayFO = team.faceoffsWon
                }
            }
            if homeFO + awayFO > 0 {
                return (homeFO, awayFO, homeFO + awayFO)
            }
        }

        let total = teams.reduce(0) { $0 + $1.faceoffsWon }
        let team0 = teams[0]
        let team1 = teams[1]
        return (team1.faceoffsWon, team0.faceoffsWon, total)
    }

    private func normalizeForMatch(_ name: String) -> String {
        name.lowercased()
            .replacingOccurrences(of: "'", with: "")
            .replacingOccurrences(of: "\u{2019}", with: "")
            .replacingOccurrences(of: "-", with: " ")
            .trimmingCharacters(in: .whitespaces)
    }

    private func fuzzyMatch(_ a: String, _ b: String) -> Bool {
        if a == b { return true }
        if a.contains(b) || b.contains(a) { return true }
        let aTokens = Set(a.split(separator: " ").map(String.init).filter { $0.count > 2 })
        let bTokens = Set(b.split(separator: " ").map(String.init).filter { $0.count > 2 })
        let shared = aTokens.intersection(bTokens)
        return shared.contains { $0.count >= 3 }
    }

    func fetchCombinedFaceoffStats(gameId: String, contestId: String?) async -> (homeFOWon: Int, awayFOWon: Int, total: Int) {
        guard isAvailable, !gameId.isEmpty else { return (0, 0, 0) }

        let cacheBust = Int(Date().timeIntervalSince1970)
        var urlString = "\(baseURL)/faceoff-stats/\(gameId)"
        if let contestId, !contestId.isEmpty {
            urlString += "?contestId=\(contestId)&_cb=\(cacheBust)"
        } else {
            urlString += "?_cb=\(cacheBust)"
        }

        guard let url = URL(string: urlString) else { return (0, 0, 0) }

        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        request.setValue("no-cache, no-store", forHTTPHeaderField: "Cache-Control")

        guard let (data, response) = try? await session.data(for: request),
              let http = response as? HTTPURLResponse, http.statusCode == 200,
              let decoded = try? JSONDecoder().decode(BackendCombinedFaceoffResponse.self, from: data) else {
            return (0, 0, 0)
        }

        guard decoded.hasFaceoffData else { return (0, 0, 0) }
        return (decoded.faceoffs.homeFOWon, decoded.faceoffs.awayFOWon, decoded.faceoffs.total)
    }

    func fetchFaceoffPlayers(contestId: String) async -> [FaceoffPlayer] {
        guard isAvailable, !contestId.isEmpty else { return [] }

        let cacheBust = Int(Date().timeIntervalSince1970)
        let urlString = "\(baseURL)/boxscore/\(contestId)?_cb=\(cacheBust)"
        guard let url = URL(string: urlString) else { return [] }

        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        request.setValue("no-cache, no-store", forHTTPHeaderField: "Cache-Control")

        guard let (data, response) = try? await session.data(for: request),
              let http = response as? HTTPURLResponse, http.statusCode == 200,
              let decoded = try? JSONDecoder().decode(BackendBoxscoreResponse.self, from: data) else {
            return []
        }

        return decoded.faceoffs.players.enumerated().map { index, p in
            FaceoffPlayer(
                id: "backend-\(contestId)-\(index)",
                name: p.name,
                number: 0,
                teamName: p.team,
                teamColor: .gray,
                groundBalls: p.groundBalls,
                faceoffsWon: p.faceoffsWon,
                faceoffsLost: p.faceoffsLost,
                position: "FO"
            )
        }.sorted { ($0.faceoffsWon + $0.faceoffsLost) > ($1.faceoffsWon + $1.faceoffsLost) }
    }
}
