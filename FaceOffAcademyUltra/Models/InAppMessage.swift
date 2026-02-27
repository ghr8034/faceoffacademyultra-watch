import Foundation

nonisolated struct InAppMessage: Codable, Identifiable, Sendable {
    let id: String
    let title: String
    let body: String
    let targetStates: [String]
    let messageType: String
    let actionUrl: String?
    let isActive: Bool
    let expiresAt: String?
    let createdAt: String?

    nonisolated enum CodingKeys: String, CodingKey {
        case id
        case title
        case body
        case targetStates = "target_states"
        case messageType = "message_type"
        case actionUrl = "action_url"
        case isActive = "is_active"
        case expiresAt = "expires_at"
        case createdAt = "created_at"
    }
}

nonisolated struct InAppMessageInsert: Encodable, Sendable {
    let title: String
    let body: String
    let targetStates: [String]
    let messageType: String
    let actionUrl: String?
    let isActive: Bool
    let expiresAt: String?

    nonisolated enum CodingKeys: String, CodingKey {
        case title
        case body
        case targetStates = "target_states"
        case messageType = "message_type"
        case actionUrl = "action_url"
        case isActive = "is_active"
        case expiresAt = "expires_at"
    }
}
