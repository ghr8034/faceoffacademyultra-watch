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
