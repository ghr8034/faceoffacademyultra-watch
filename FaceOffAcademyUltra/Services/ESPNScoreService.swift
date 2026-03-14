import SwiftUI

nonisolated struct ESPNScoreboardResponse: Codable, Sendable {
    let events: [ESPNEvent]?
}

nonisolated struct ESPNEvent: Codable, Sendable {
    let id: String
    let date: String?
    let shortName: String?
    let competitions: [ESPNCompetition]?
    let status: ESPNStatus?
}

nonisolated struct ESPNCompetition: Codable, Sendable {
    let competitors: [ESPNCompetitor]?
}

nonisolated struct ESPNCompetitor: Codable, Sendable {
    let homeAway: String?
    let winner: Bool?
    let score: String?
    let team: ESPNTeam?
    let curatedRank: ESPNCuratedRank?
    let records: [ESPNRecord]?
    let linescores: [ESPNLinescore]?
}

nonisolated struct ESPNLinescore: Codable, Sendable {
    let value: Double?
}

nonisolated struct ESPNTeam: Codable, Sendable {
    let id: String?
    let abbreviation: String?
    let displayName: String?
    let shortDisplayName: String?
    let color: String?
    let logo: String?
}

nonisolated struct ESPNCuratedRank: Codable, Sendable {
    let current: Int?
}

nonisolated struct ESPNRecord: Codable, Sendable {
    let type: String?
    let summary: String?
}

nonisolated struct ESPNStatus: Codable, Sendable {
    let clock: Double?
    let displayClock: String?
    let period: Int?
    let type: ESPNStatusType?
}

nonisolated struct ESPNStatusType: Codable, Sendable {
    let id: String?
    let name: String?
    let state: String?
    let completed: Bool?
    let description: String?
    let detail: String?
    let shortDetail: String?
}

nonisolated class ESPNScoreService: Sendable {
    private let baseURL = "https://site.api.espn.com/apis/site/v2/sports/lacrosse/mens-college-lacrosse/scoreboard"
    private let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        config.urlCache = nil
        config.timeoutIntervalForRequest = 15
        return URLSession(configuration: config)
    }()

    func fetchScoreboard(for date: Date? = nil) async throws -> [GameMatchup] {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd"
        formatter.timeZone = TimeZone(identifier: "America/New_York")
        let dateStr = formatter.string(from: date ?? Date())
        let cacheBust = Int(Date().timeIntervalSince1970)
        let urlString = "\(baseURL)?dates=\(dateStr)&limit=100&_cb=\(cacheBust)"

        guard let url = URL(string: urlString) else { throw URLError(.badURL) }

        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        request.setValue("no-cache, no-store", forHTTPHeaderField: "Cache-Control")
        request.setValue("no-cache", forHTTPHeaderField: "Pragma")

        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            throw URLError(.badServerResponse)
        }

        let decoded = try JSONDecoder().decode(ESPNScoreboardResponse.self, from: data)
        return (decoded.events ?? []).compactMap { parseEvent($0) }
    }

    private func parseEvent(_ event: ESPNEvent) -> GameMatchup? {
        guard let competition = event.competitions?.first,
              let competitors = competition.competitors,
              competitors.count >= 2 else { return nil }

        let home = competitors.first { $0.homeAway == "home" }
        let away = competitors.first { $0.homeAway == "away" }

        guard let home, let away else { return nil }

        let status = event.status
        let stateRaw = status?.type?.state ?? "pre"
        let gameState: String
        switch stateRaw {
        case "in": gameState = "live"
        case "post": gameState = "final"
        default: gameState = "pre"
        }

        let homeRank = (home.curatedRank?.current ?? 99) < 99 ? "\(home.curatedRank!.current!)" : ""
        let awayRank = (away.curatedRank?.current ?? 99) < 99 ? "\(away.curatedRank!.current!)" : ""

        let homeRecord = home.records?.first(where: { $0.type == "total" })?.summary ?? ""
        let awayRecord = away.records?.first(where: { $0.type == "total" })?.summary ?? ""

        let homeColor = colorFromHex(home.team?.color ?? "888888")
        let awayColor = colorFromHex(away.team?.color ?? "888888")

        let startTime = parseStartTime(event.date)
        let currentPeriod = formatPeriod(status?.period)
        let contestClock = status?.displayClock ?? ""

        let finalMessage: String
        if gameState == "final" {
            finalMessage = status?.type?.detail ?? "Final"
        } else {
            finalMessage = ""
        }

        let statusDetail = status?.type?.shortDetail ?? ""

        let displayStartTime: String
        if gameState == "pre" {
            displayStartTime = statusDetail.isEmpty ? startTime : statusDetail
        } else {
            displayStartTime = startTime
        }

        let homeLinescores = home.linescores?.compactMap { $0.value }.map { String(Int($0)) }
        let awayLinescores = away.linescores?.compactMap { $0.value }.map { String(Int($0)) }

        return GameMatchup(
            id: event.id,
            homeTeam: home.team?.shortDisplayName ?? home.team?.abbreviation ?? "???",
            awayTeam: away.team?.shortDisplayName ?? away.team?.abbreviation ?? "???",
            homeScore: home.score ?? "",
            awayScore: away.score ?? "",
            homeColor: homeColor,
            awayColor: awayColor,
            homeRecord: homeRecord,
            awayRecord: awayRecord,
            homeRank: homeRank,
            awayRank: awayRank,
            gameState: gameState,
            startTime: displayStartTime,
            currentPeriod: currentPeriod,
            contestClock: contestClock,
            finalMessage: finalMessage,
            homeConference: "",
            awayConference: "",
            homeFaceoffsWon: 0,
            awayFaceoffsWon: 0,
            totalFaceoffs: 0,
            homeLinescores: homeLinescores?.isEmpty == false ? homeLinescores : nil,
            awayLinescores: awayLinescores?.isEmpty == false ? awayLinescores : nil
        )
    }

    private func parseStartTime(_ dateString: String?) -> String {
        guard let dateString else { return "TBA" }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        var date = formatter.date(from: dateString)
        if date == nil {
            formatter.formatOptions = [.withInternetDateTime]
            date = formatter.date(from: dateString)
        }
        if date == nil {
            let df = DateFormatter()
            df.dateFormat = "yyyy-MM-dd'T'HH:mm'Z'"
            df.timeZone = TimeZone(identifier: "UTC")
            date = df.date(from: dateString)
        }
        guard let date else { return "TBA" }
        let display = DateFormatter()
        display.dateFormat = "h:mm a"
        display.timeZone = .current
        return display.string(from: date)
    }

    private func formatPeriod(_ period: Int?) -> String {
        guard let period, period > 0 else { return "" }
        switch period {
        case 1: return "Q1"
        case 2: return "Q2"
        case 3: return "Q3"
        case 4: return "Q4"
        default: return "OT\(period > 5 ? "\(period - 4)" : "")"
        }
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
