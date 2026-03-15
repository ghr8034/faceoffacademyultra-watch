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
    let gameId: String?
    let awayLinescores: [String]?
    let homeLinescores: [String]?
    let startTime: String?
    let espnGameId: String?
    let statusDetail: String?
}

nonisolated struct BackendBoxscoreResponse: Codable, Sendable {
    let contestId: String
    let faceoffs: BackendFaceoffData
    let scrapedAt: String
}

nonisolated struct BackendCombinedFaceoffResponse: Codable, Sendable {
    let gameId: String
    let contestId: String?
    let espnGameId: String?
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
        let configURL = Config.EXPO_PUBLIC_RORK_API_BASE_URL
        if !configURL.isEmpty {
            return configURL + "/api/scores"
        }
        if let url = ProcessInfo.processInfo.environment["EXPO_PUBLIC_RORK_API_BASE_URL"], !url.isEmpty {
            return url + "/api/scores"
        }
        return ""
    }()
    private let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.requestCachePolicy = .reloadRevalidatingCacheData
        config.timeoutIntervalForRequest = 15
        let cache = URLCache(memoryCapacity: 2 * 1024 * 1024, diskCapacity: 0)
        config.urlCache = cache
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

        guard let finalURL = URL(string: urlString) else { return [] }

        var request = URLRequest(url: finalURL)
        request.timeoutInterval = 15
        request.cachePolicy = .reloadRevalidatingCacheData

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            return []
        }

        let decoded = try JSONDecoder().decode(BackendScoreboardResponse.self, from: data)
        return decoded.games.map { game in
            let gameIdentifier = !game.contestId.isEmpty ? game.contestId : (game.gameId ?? "\(game.awayTeam)-\(game.homeTeam)")
            let detail = game.statusDetail ?? ""
            let displayStartTime: String
            if game.gameState == "pre" {
                if !detail.isEmpty {
                    displayStartTime = detail
                } else if let st = game.startTime, !st.isEmpty {
                    displayStartTime = Self.formatISO8601StartTime(st)
                } else {
                    displayStartTime = "TBA"
                }
            } else {
                displayStartTime = ""
            }

            let currentPeriod: String
            let contestClock: String
            if game.gameState == "live" && !detail.isEmpty {
                let parts = detail.components(separatedBy: " - ")
                currentPeriod = parts.first ?? ""
                contestClock = parts.count > 1 ? parts[1] : ""
            } else {
                currentPeriod = ""
                contestClock = ""
            }

            let finalMessage: String
            if game.gameState == "final" {
                finalMessage = !detail.isEmpty ? detail : "FINAL"
            } else {
                finalMessage = ""
            }

            return GameMatchup(
                id: "ncaa-stats-\(gameIdentifier)",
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
                startTime: displayStartTime,
                currentPeriod: currentPeriod,
                contestClock: contestClock,
                finalMessage: finalMessage,
                homeConference: "",
                awayConference: "",
                homeFaceoffsWon: 0,
                awayFaceoffsWon: 0,
                totalFaceoffs: 0,
                ncaaGameID: game.gameId,
                ncaaHomeIsESPNHome: nil,
                backendContestId: game.contestId.isEmpty ? nil : game.contestId,
                homeLinescores: (game.homeLinescores ?? []).isEmpty ? nil : game.homeLinescores,
                awayLinescores: (game.awayLinescores ?? []).isEmpty ? nil : game.awayLinescores,
                espnGameId: (game.espnGameId ?? "").isEmpty ? nil : game.espnGameId
            )
        }
    }

    func fetchFaceoffStats(contestId: String, homeTeam: String = "", awayTeam: String = "") async -> (homeFOWon: Int, awayFOWon: Int, total: Int) {
        guard isAvailable, !contestId.isEmpty else { return (0, 0, 0) }

        let urlString = "\(baseURL)/boxscore/\(contestId)"
        guard let url = URL(string: urlString) else { return (0, 0, 0) }

        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        request.cachePolicy = .reloadRevalidatingCacheData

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

    func fetchCombinedFaceoffStats(gameId: String, contestId: String?, espnGameId: String? = nil) async -> (homeFOWon: Int, awayFOWon: Int, total: Int) {
        guard isAvailable, !gameId.isEmpty else { return (0, 0, 0) }

        var urlString = "\(baseURL)/faceoff-stats/\(gameId)"
        var queryParams: [String] = []
        if let contestId, !contestId.isEmpty {
            queryParams.append("contestId=\(contestId)")
        }
        if let espnGameId, !espnGameId.isEmpty {
            queryParams.append("espnGameId=\(espnGameId)")
        }
        if !queryParams.isEmpty {
            urlString += "?" + queryParams.joined(separator: "&")
        }

        guard let url = URL(string: urlString) else { return (0, 0, 0) }

        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        request.cachePolicy = .reloadRevalidatingCacheData

        guard let (data, response) = try? await session.data(for: request),
              let http = response as? HTTPURLResponse, http.statusCode == 200,
              let decoded = try? JSONDecoder().decode(BackendCombinedFaceoffResponse.self, from: data) else {
            return (0, 0, 0)
        }

        guard decoded.hasFaceoffData else { return (0, 0, 0) }
        return (decoded.faceoffs.homeFOWon, decoded.faceoffs.awayFOWon, decoded.faceoffs.total)
    }

    private static func formatISO8601StartTime(_ dateString: String) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        var date = formatter.date(from: dateString)
        if date == nil {
            formatter.formatOptions = [.withInternetDateTime]
            date = formatter.date(from: dateString)
        }
        guard let date else { return "TBA" }
        let display = DateFormatter()
        display.dateFormat = "h:mm a"
        display.timeZone = .current
        return display.string(from: date)
    }

    func fetchFaceoffPlayers(contestId: String) async -> [FaceoffPlayer] {
        guard isAvailable, !contestId.isEmpty else { return [] }

        let urlString = "\(baseURL)/boxscore/\(contestId)"
        guard let url = URL(string: urlString) else { return [] }

        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        request.cachePolicy = .reloadRevalidatingCacheData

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
