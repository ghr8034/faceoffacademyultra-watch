import Foundation
import Supabase
import CryptoKit

@Observable
@MainActor
class SupabaseService {
    var leaderboard: [LeaderboardEntry] = []
    var bonusCodes: [BonusCode] = []
    var isLoading: Bool = false
    var errorMessage: String?

    @discardableResult
    func syncSession(_ session: DrillSession, email: String, userName: String, state: String, playerLevel: String = "", highlightLinks: [String] = ["", "", ""]) async -> Bool {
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
            await upsertLeaderboard(email: email, userName: userName, state: state, playerLevel: playerLevel, session: session, highlightLinks: highlightLinks)
            return true
        } catch {
            errorMessage = "Sync failed: \(error.localizedDescription)"
            return false
        }
    }

    private func upsertLeaderboard(email: String, userName: String, state: String, playerLevel: String = "", session: DrillSession, highlightLinks: [String] = ["", "", ""]) async {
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
                    playerLevel: playerLevel,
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
                    playerLevel: playerLevel,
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

    func syncGameStats(email: String, userName: String, state: String, playerLevel: String = "", game: GameLog, highlightLinks: [String] = ["", "", ""]) async {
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
                    playerLevel: playerLevel,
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
                    playerLevel: playerLevel,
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

    var playerProfiles: [ProfilePayload] = []

    @discardableResult
    func syncPlayerProfile(email: String, profile: UserProfile) async -> Bool {
        let name = [profile.firstName, profile.lastName]
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        let profileId = deterministicUUID(from: email)
        let links = profile.highlightLinks + Array(repeating: "", count: max(0, 3 - profile.highlightLinks.count))
        let payload = ProfileUpsertPayload(
            id: profileId.uuidString,
            name: name,
            email: email,
            state: profile.state,
            phone: profile.cellPhone,
            position: profile.position,
            playerLevel: profile.playerLevel,
            pushConsent: false,
            highSchool: profile.highSchool,
            clubTeam: profile.clubTeam,
            graduationYear: profile.graduationYear,
            foaCoach: profile.foaCoach,
            contactEmail: profile.contactEmail,
            highlightLink1: links[0],
            highlightLink2: links[1],
            highlightLink3: links[2]
        )
        do {
            try await supabase
                .from("profiles")
                .upsert(payload, onConflict: "id")
                .execute()
            return true
        } catch {
            errorMessage = "Profile sync failed: \(error.localizedDescription)"
            return false
        }
    }

    private func deterministicUUID(from email: String) -> UUID {
        let namespace = UUID(uuidString: "6ba7b810-9dad-11d1-80b4-00c04fd430c8")!
        var namespaceBytes = withUnsafeBytes(of: namespace.uuid) { Array($0) }
        let emailBytes = Array(email.lowercased().utf8)
        namespaceBytes.append(contentsOf: emailBytes)
        let hash = Array(SHA256.hash(data: namespaceBytes))
        var uuidBytes = Array(hash.prefix(16))
        uuidBytes[6] = (uuidBytes[6] & 0x0F) | 0x50
        uuidBytes[8] = (uuidBytes[8] & 0x3F) | 0x80
        let uuid = UUID(uuid: (
            uuidBytes[0], uuidBytes[1], uuidBytes[2], uuidBytes[3],
            uuidBytes[4], uuidBytes[5], uuidBytes[6], uuidBytes[7],
            uuidBytes[8], uuidBytes[9], uuidBytes[10], uuidBytes[11],
            uuidBytes[12], uuidBytes[13], uuidBytes[14], uuidBytes[15]
        ))
        return uuid
    }

    func fetchPlayerProfiles() async {
        isLoading = true
        defer { isLoading = false }
        do {
            playerProfiles = try await supabase
                .from("profiles")
                .select()
                .order("created_at", ascending: false)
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
    let playerLevel: String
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
        case playerLevel = "player_level"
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
    let playerLevel: String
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
        case playerLevel = "player_level"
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

nonisolated struct ProfilePayload: Codable, Identifiable, Sendable {
    let id: String
    let name: String
    let email: String?
    let state: String?
    let phone: String?
    let position: String?
    let playerLevel: String?
    let pushConsent: Bool?
    let createdAt: String?
    let highSchool: String?
    let clubTeam: String?
    let graduationYear: String?
    let foaCoach: String?
    let contactEmail: String?
    let highlightLink1: String?
    let highlightLink2: String?
    let highlightLink3: String?

    nonisolated enum CodingKeys: String, CodingKey {
        case id
        case name
        case email
        case state
        case phone
        case position
        case playerLevel = "player_level"
        case pushConsent = "push_consent"
        case createdAt = "created_at"
        case highSchool = "high_school"
        case clubTeam = "club_team"
        case graduationYear = "graduation_year"
        case foaCoach = "foa_coach"
        case contactEmail = "contact_email"
        case highlightLink1 = "highlight_link_1"
        case highlightLink2 = "highlight_link_2"
        case highlightLink3 = "highlight_link_3"
    }
}

nonisolated struct ProfileUpsertPayload: Encodable, Sendable {
    let id: String
    let name: String
    let email: String
    let state: String
    let phone: String
    let position: String
    let playerLevel: String
    let pushConsent: Bool
    let highSchool: String
    let clubTeam: String
    let graduationYear: String
    let foaCoach: String
    let contactEmail: String
    let highlightLink1: String
    let highlightLink2: String
    let highlightLink3: String

    nonisolated enum CodingKeys: String, CodingKey {
        case id
        case name
        case email
        case state
        case phone
        case position
        case playerLevel = "player_level"
        case pushConsent = "push_consent"
        case highSchool = "high_school"
        case clubTeam = "club_team"
        case graduationYear = "graduation_year"
        case foaCoach = "foa_coach"
        case contactEmail = "contact_email"
        case highlightLink1 = "highlight_link_1"
        case highlightLink2 = "highlight_link_2"
        case highlightLink3 = "highlight_link_3"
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
