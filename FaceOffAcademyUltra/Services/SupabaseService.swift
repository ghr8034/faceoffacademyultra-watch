import Foundation
import Supabase

@Observable
@MainActor
class SupabaseService {
    var leaderboard: [LeaderboardEntry] = []
    var bonusCodes: [BonusCode] = []
    var isLoading: Bool = false
    var errorMessage: String?

    @discardableResult
    func syncSession(_ session: DrillSession, email: String, userName: String, state: String, highlightLinks: [String] = ["", "", ""]) async -> Bool {
        do {
            let payload = SessionPayload(
                userEmail: email,
                userName: userName,
                state: state,
                reps: session.completedReps,
                durationSeconds: session.durationSeconds,
                completedAt: session.date
            )
            try await supabase
                .from("drill_sessions")
                .insert(payload)
                .execute()
            await upsertLeaderboard(email: email, userName: userName, state: state, session: session, highlightLinks: highlightLinks)
            return true
        } catch {
            errorMessage = "Sync failed: \(error.localizedDescription)"
            return false
        }
    }

    private func upsertLeaderboard(email: String, userName: String, state: String, session: DrillSession, highlightLinks: [String] = ["", "", ""]) async {
        do {
            let existing: [LeaderboardEntry] = try await supabase
                .from("leaderboard")
                .select()
                .eq("user_email", value: email)
                .execute()
                .value

            if let entry = existing.first {
                let links = highlightLinks + Array(repeating: "", count: max(0, 3 - highlightLinks.count))
                let updated = LeaderboardUpdate(
                    userName: userName,
                    state: state,
                    totalReps: entry.totalReps + session.completedReps,
                    totalMinutes: entry.totalMinutes + (session.durationSeconds / 60.0),
                    totalSessions: entry.totalSessions + 1,
                    lastActive: ISO8601DateFormatter().string(from: Date()),
                    foWins: entry.foWins,
                    foAttempts: entry.foAttempts,
                    groundBalls: entry.groundBalls,
                    goals: entry.goals,
                    assists: entry.assists,
                    highlightLink1: links[0],
                    highlightLink2: links[1],
                    highlightLink3: links[2]
                )
                try await supabase
                    .from("leaderboard")
                    .update(updated)
                    .eq("user_email", value: email)
                    .execute()
            } else {
                let linksNew = highlightLinks + Array(repeating: "", count: max(0, 3 - highlightLinks.count))
                let newEntry = LeaderboardInsert(
                    userEmail: email,
                    userName: userName,
                    state: state,
                    totalReps: session.completedReps,
                    totalMinutes: session.durationSeconds / 60.0,
                    totalSessions: 1,
                    lastActive: ISO8601DateFormatter().string(from: Date()),
                    foWins: 0,
                    foAttempts: 0,
                    groundBalls: 0,
                    goals: 0,
                    assists: 0,
                    highlightLink1: linksNew[0],
                    highlightLink2: linksNew[1],
                    highlightLink3: linksNew[2]
                )
                try await supabase
                    .from("leaderboard")
                    .insert(newEntry)
                    .execute()
            }
        } catch {
            errorMessage = "Leaderboard update failed: \(error.localizedDescription)"
        }
    }

    func syncGameStats(email: String, userName: String, state: String, game: GameLog, highlightLinks: [String] = ["", "", ""]) async {
        do {
            let existing: [LeaderboardEntry] = try await supabase
                .from("leaderboard")
                .select()
                .eq("user_email", value: email)
                .execute()
                .value

            if let entry = existing.first {
                let links = highlightLinks + Array(repeating: "", count: max(0, 3 - highlightLinks.count))
                let updated = LeaderboardUpdate(
                    userName: userName,
                    state: state,
                    totalReps: entry.totalReps,
                    totalMinutes: entry.totalMinutes,
                    totalSessions: entry.totalSessions,
                    lastActive: ISO8601DateFormatter().string(from: Date()),
                    foWins: entry.foWins + game.faceoffsWon,
                    foAttempts: entry.foAttempts + game.faceoffAttempts,
                    groundBalls: entry.groundBalls + game.groundBalls,
                    goals: entry.goals + game.goals,
                    assists: entry.assists + game.assists,
                    highlightLink1: links[0],
                    highlightLink2: links[1],
                    highlightLink3: links[2]
                )
                try await supabase
                    .from("leaderboard")
                    .update(updated)
                    .eq("user_email", value: email)
                    .execute()
            } else {
                let linksNew = highlightLinks + Array(repeating: "", count: max(0, 3 - highlightLinks.count))
                let newEntry = LeaderboardInsert(
                    userEmail: email,
                    userName: userName,
                    state: state,
                    totalReps: 0,
                    totalMinutes: 0,
                    totalSessions: 0,
                    lastActive: ISO8601DateFormatter().string(from: Date()),
                    foWins: game.faceoffsWon,
                    foAttempts: game.faceoffAttempts,
                    groundBalls: game.groundBalls,
                    goals: game.goals,
                    assists: game.assists,
                    highlightLink1: linksNew[0],
                    highlightLink2: linksNew[1],
                    highlightLink3: linksNew[2]
                )
                try await supabase
                    .from("leaderboard")
                    .insert(newEntry)
                    .execute()
            }
        } catch {
            errorMessage = "Game stats sync failed: \(error.localizedDescription)"
        }
    }

    func fetchLeaderboard() async {
        isLoading = true
        defer { isLoading = false }
        do {
            leaderboard = try await supabase
                .from("leaderboard")
                .select()
                .order("total_reps", ascending: false)
                .limit(100)
                .execute()
                .value
        } catch {
            errorMessage = "Failed to load leaderboard: \(error.localizedDescription)"
        }
    }

    func fetchBonusCodes() async {
        do {
            bonusCodes = try await supabase
                .from("bonus_codes")
                .select()
                .order("created_at", ascending: false)
                .execute()
                .value
        } catch {
            errorMessage = "Failed to load bonus codes: \(error.localizedDescription)"
        }
    }

    func createBonusCode(code: String, description: String, discount: Int, targetEmail: String?, expiresAt: Date?) async -> Bool {
        do {
            let newCode = BonusCodeInsert(
                code: code.uppercased(),
                description: description,
                discount: discount,
                isActive: true,
                expiresAt: expiresAt.map { ISO8601DateFormatter().string(from: $0) },
                targetEmail: targetEmail
            )
            try await supabase
                .from("bonus_codes")
                .insert(newCode)
                .execute()
            await fetchBonusCodes()
            return true
        } catch {
            errorMessage = "Failed to create bonus code: \(error.localizedDescription)"
            return false
        }
    }

    func toggleBonusCode(id: UUID, isActive: Bool) async {
        do {
            try await supabase
                .from("bonus_codes")
                .update(["is_active": isActive])
                .eq("id", value: id.uuidString)
                .execute()
            await fetchBonusCodes()
        } catch {
            errorMessage = "Failed to update bonus code: \(error.localizedDescription)"
        }
    }

    func deleteBonusCode(id: UUID) async {
        do {
            try await supabase
                .from("bonus_codes")
                .delete()
                .eq("id", value: id.uuidString)
                .execute()
            await fetchBonusCodes()
        } catch {
            errorMessage = "Failed to delete bonus code: \(error.localizedDescription)"
        }
    }

    var playerProfiles: [PlayerProfilePayload] = []

    @discardableResult
    func syncPlayerProfile(email: String, profile: UserProfile) async -> Bool {
        let links = profile.highlightLinks + Array(repeating: "", count: max(0, 3 - profile.highlightLinks.count))
        let payload = PlayerProfilePayload(
            id: nil,
            userEmail: email,
            firstName: profile.firstName,
            lastName: profile.lastName,
            cellPhone: profile.cellPhone,
            contactEmail: profile.contactEmail,
            state: profile.state,
            highSchool: profile.highSchool,
            clubTeam: profile.clubTeam,
            graduationYear: profile.graduationYear,
            position: profile.position,
            foaCoach: profile.foaCoach,
            highlightLink1: links[0],
            highlightLink2: links[1],
            highlightLink3: links[2],
            totalReps: profile.totalReps,
            totalPracticeMinutes: profile.totalPracticeMinutes,
            updatedAt: ISO8601DateFormatter().string(from: Date())
        )
        do {
            try await supabase
                .from("player_profiles")
                .upsert(payload, onConflict: "user_email")
                .execute()
            return true
        } catch {
            errorMessage = "Profile sync failed: \(error.localizedDescription)"
            return false
        }
    }

    func fetchPlayerProfiles() async {
        isLoading = true
        defer { isLoading = false }
        do {
            playerProfiles = try await supabase
                .from("player_profiles")
                .select()
                .order("updated_at", ascending: false)
                .execute()
                .value
        } catch {
            errorMessage = "Failed to load player profiles: \(error.localizedDescription)"
        }
    }
}

nonisolated struct SessionPayload: Encodable, Sendable {
    let userEmail: String
    let userName: String
    let state: String
    let reps: Int
    let durationSeconds: Double
    let completedAt: Date

    nonisolated enum CodingKeys: String, CodingKey {
        case userEmail = "user_email"
        case userName = "user_name"
        case state
        case reps
        case durationSeconds = "duration_seconds"
        case completedAt = "completed_at"
    }
}

nonisolated struct LeaderboardUpdate: Encodable, Sendable {
    let userName: String
    let state: String
    let totalReps: Int
    let totalMinutes: Double
    let totalSessions: Int
    let lastActive: String
    let foWins: Int
    let foAttempts: Int
    let groundBalls: Int
    let goals: Int
    let assists: Int
    let highlightLink1: String
    let highlightLink2: String
    let highlightLink3: String

    nonisolated enum CodingKeys: String, CodingKey {
        case userName = "user_name"
        case state
        case totalReps = "total_reps"
        case totalMinutes = "total_minutes"
        case totalSessions = "total_sessions"
        case lastActive = "last_active"
        case foWins = "fo_wins"
        case foAttempts = "fo_attempts"
        case groundBalls = "ground_balls"
        case goals
        case assists
        case highlightLink1 = "highlight_link_1"
        case highlightLink2 = "highlight_link_2"
        case highlightLink3 = "highlight_link_3"
    }
}

nonisolated struct LeaderboardInsert: Encodable, Sendable {
    let userEmail: String
    let userName: String
    let state: String
    let totalReps: Int
    let totalMinutes: Double
    let totalSessions: Int
    let lastActive: String
    let foWins: Int
    let foAttempts: Int
    let groundBalls: Int
    let goals: Int
    let assists: Int
    let highlightLink1: String
    let highlightLink2: String
    let highlightLink3: String

    nonisolated enum CodingKeys: String, CodingKey {
        case userEmail = "user_email"
        case userName = "user_name"
        case state
        case totalReps = "total_reps"
        case totalMinutes = "total_minutes"
        case totalSessions = "total_sessions"
        case lastActive = "last_active"
        case foWins = "fo_wins"
        case foAttempts = "fo_attempts"
        case groundBalls = "ground_balls"
        case goals
        case assists
        case highlightLink1 = "highlight_link_1"
        case highlightLink2 = "highlight_link_2"
        case highlightLink3 = "highlight_link_3"
    }
}

nonisolated struct PlayerProfilePayload: Codable, Identifiable, Sendable {
    var id: UUID?
    let userEmail: String
    let firstName: String
    let lastName: String

    var fullName: String {
        [firstName, lastName].filter { !$0.isEmpty }.joined(separator: " ")
    }
    let cellPhone: String
    let contactEmail: String
    let state: String
    let highSchool: String
    let clubTeam: String
    let graduationYear: String
    let position: String
    let foaCoach: String
    let highlightLink1: String
    let highlightLink2: String
    let highlightLink3: String
    let totalReps: Int
    let totalPracticeMinutes: Double
    let updatedAt: String

    nonisolated enum CodingKeys: String, CodingKey {
        case id
        case userEmail = "user_email"
        case firstName = "first_name"
        case lastName = "last_name"
        case cellPhone = "cell_phone"
        case contactEmail = "contact_email"
        case state
        case highSchool = "high_school"
        case clubTeam = "club_team"
        case graduationYear = "graduation_year"
        case position
        case foaCoach = "foa_coach"
        case highlightLink1 = "highlight_link_1"
        case highlightLink2 = "highlight_link_2"
        case highlightLink3 = "highlight_link_3"
        case totalReps = "total_reps"
        case totalPracticeMinutes = "total_practice_minutes"
        case updatedAt = "updated_at"
    }

    nonisolated func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        if let id { try container.encode(id, forKey: .id) }
        try container.encode(userEmail, forKey: .userEmail)
        try container.encode(firstName, forKey: .firstName)
        try container.encode(lastName, forKey: .lastName)
        try container.encode(cellPhone, forKey: .cellPhone)
        try container.encode(contactEmail, forKey: .contactEmail)
        try container.encode(state, forKey: .state)
        try container.encode(highSchool, forKey: .highSchool)
        try container.encode(clubTeam, forKey: .clubTeam)
        try container.encode(graduationYear, forKey: .graduationYear)
        try container.encode(position, forKey: .position)
        try container.encode(foaCoach, forKey: .foaCoach)
        try container.encode(highlightLink1, forKey: .highlightLink1)
        try container.encode(highlightLink2, forKey: .highlightLink2)
        try container.encode(highlightLink3, forKey: .highlightLink3)
        try container.encode(totalReps, forKey: .totalReps)
        try container.encode(totalPracticeMinutes, forKey: .totalPracticeMinutes)
        try container.encode(updatedAt, forKey: .updatedAt)
    }
}

nonisolated struct BonusCodeInsert: Encodable, Sendable {
    let code: String
    let description: String
    let discount: Int
    let isActive: Bool
    let expiresAt: String?
    let targetEmail: String?

    nonisolated enum CodingKeys: String, CodingKey {
        case code
        case description
        case discount
        case isActive = "is_active"
        case expiresAt = "expires_at"
        case targetEmail = "target_email"
    }
}
