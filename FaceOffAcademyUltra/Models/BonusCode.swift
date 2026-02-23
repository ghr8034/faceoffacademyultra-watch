import Foundation

nonisolated struct BonusCode: Codable, Identifiable, Sendable {
    let id: UUID
    let code: String
    let description: String
    let discount: Int
    let isActive: Bool
    let createdAt: Date?
    let expiresAt: Date?
    let targetEmail: String?

    nonisolated enum CodingKeys: String, CodingKey {
        case id
        case code
        case description
        case discount
        case isActive = "is_active"
        case createdAt = "created_at"
        case expiresAt = "expires_at"
        case targetEmail = "target_email"
    }
}
