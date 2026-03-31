import Foundation
import Supabase

@Observable
@MainActor
class SupabaseService {
    var leaderboard: [LeaderboardEntry] = []
    var bonusCodes: [BonusCode] = []
    var isLoading: Bool = false
    var errorMessage: String?

    func syncSession(_ session: DrillSession, email: String, userName: String, state: String) async {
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
            await upsertLeaderboard(email: email, userName: userName, state: state, session: session)
        } catch {
            errorMessage = "Sync failed: \(error.localizedDescription)"
        }
    }

    private func upsertLeaderboard(email: String, userName: String, state: String, session: DrillSession) async {
        do {
            let existing: [LeaderboardEntry] = try await supabase
                .from("leaderboard")
                .select()
                .eq("user_email", value: email)
                .execute()
                .value

            if let entry = existing.first {
                let updated = LeaderboardUpdate(
                    userName: userName,
                    state: state,
                    totalReps: entry.totalReps + session.completedReps,
                    totalMinutes: entry.totalMinutes + (session.durationSeconds / 60.0),
                    totalSessions: entry.totalSessions + 1,
                    lastActive: ISO8601DateFormatter().string(from: Date())
                )
                try await supabase
                    .from("leaderboard")
                    .update(updated)
                    .eq("user_email", value: email)
                    .execute()
            } else {
                let newEntry = LeaderboardInsert(
                    userEmail: email,
                    userName: userName,
                    state: state,
                    totalReps: session.completedReps,
                    totalMinutes: session.durationSeconds / 60.0,
                    totalSessions: 1,
                    lastActive: ISO8601DateFormatter().string(from: Date())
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

    func syncPlayerProfile(email: String, profile: UserProfile) async {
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
            errorMessage = nil
        } catch {
            errorMessage = "Profile sync failed: \(error.localizedDescription)"
        }
    }

    func syncHandSpeedResults(_ results: [ReactionTimeResult], email: String) async {
        let payloads = results.map { result in
            HandSpeedPayload(
                userEmail: email,
                repNumber: result.repNumber,
                reactionTimeMs: result.reactionTimeMs,
                wasInStance: result.wasInStance,
                wasStillAtWhistle: result.wasStillAtWhistle,
                peakAcceleration: result.peakAcceleration
            )
        }
        do {
            try await supabase
                .from("hand_speed_results")
                .insert(payloads)
                .execute()

            // Update leaderboard with best/avg reaction time
            let validResults = results.filter(\.wasInStance)
            if !validResults.isEmpty {
                let best = validResults.map(\.reactionTimeMs).min() ?? 0
                let avg = validResults.map(\.reactionTimeMs).reduce(0, +) / Double(validResults.count)
                let reactionUpdate = LeaderboardReactionUpdate(
                    bestReactionTimeMs: best,
                    avgReactionTimeMs: avg
                )
                try await supabase
                    .from("leaderboard")
                    .update(reactionUpdate)
                    .eq("user_email", value: email)
                    .execute()
            }
        } catch {
            errorMessage = "Hand speed sync failed: \(error.localizedDescription)"
        }
    }

    func deleteUserData(email: String) async -> Bool {
        do {
            try await supabase
                .from("player_profiles")
                .delete()
                .eq("user_email", value: email)
                .execute()

            try await supabase
                .from("leaderboard")
                .delete()
                .eq("user_email", value: email)
                .execute()

            try await supabase
                .from("drill_sessions")
                .delete()
                .eq("user_email", value: email)
                .execute()

            try await supabase
                .from("hand_speed_results")
                .delete()
                .eq("user_email", value: email)
                .execute()

            return true
        } catch {
            errorMessage = "Failed to delete user data: \(error.localizedDescription)"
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

    nonisolated enum CodingKeys: String, CodingKey {
        case userName = "user_name"
        case state
        case totalReps = "total_reps"
        case totalMinutes = "total_minutes"
        case totalSessions = "total_sessions"
        case lastActive = "last_active"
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

    nonisolated enum CodingKeys: String, CodingKey {
        case userEmail = "user_email"
        case userName = "user_name"
        case state
        case totalReps = "total_reps"
        case totalMinutes = "total_minutes"
        case totalSessions = "total_sessions"
        case lastActive = "last_active"
    }
}

nonisolated struct PlayerProfilePayload: Codable, Identifiable, Sendable {
    var id: UUID?
    let userEmail: String
    let firstName: String
    let lastName: String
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

    var name: String {
        [firstName, lastName].filter { !$0.isEmpty }.joined(separator: " ")
    }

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

nonisolated struct LeaderboardReactionUpdate: Encodable, Sendable {
    let bestReactionTimeMs: Double
    let avgReactionTimeMs: Double

    nonisolated enum CodingKeys: String, CodingKey {
        case bestReactionTimeMs = "best_reaction_time_ms"
        case avgReactionTimeMs = "avg_reaction_time_ms"
    }
}

nonisolated struct HandSpeedPayload: Encodable, Sendable {
    let userEmail: String
    let repNumber: Int
    let reactionTimeMs: Double
    let wasInStance: Bool
    let wasStillAtWhistle: Bool
    let peakAcceleration: Double

    nonisolated enum CodingKeys: String, CodingKey {
        case userEmail = "user_email"
        case repNumber = "rep_number"
        case reactionTimeMs = "reaction_time_ms"
        case wasInStance = "was_in_stance"
        case wasStillAtWhistle = "was_still_at_whistle"
        case peakAcceleration = "peak_acceleration"
    }
}
