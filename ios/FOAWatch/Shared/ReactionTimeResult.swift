import Foundation

nonisolated struct ReactionTimeResult: Codable, Identifiable, Sendable {
    let id: UUID
    let repNumber: Int
    let reactionTimeMs: Double
    let wasInStance: Bool
    let wasStillAtWhistle: Bool
    let peakAcceleration: Double
    let timestamp: Date

    init(
        id: UUID = UUID(),
        repNumber: Int,
        reactionTimeMs: Double,
        wasInStance: Bool = true,
        wasStillAtWhistle: Bool = true,
        peakAcceleration: Double = 0,
        timestamp: Date = Date()
    ) {
        self.id = id
        self.repNumber = repNumber
        self.reactionTimeMs = reactionTimeMs
        self.wasInStance = wasInStance
        self.wasStillAtWhistle = wasStillAtWhistle
        self.peakAcceleration = peakAcceleration
        self.timestamp = timestamp
    }

    var reactionTimeFormatted: String {
        String(format: "%.0fms", reactionTimeMs)
    }
}
