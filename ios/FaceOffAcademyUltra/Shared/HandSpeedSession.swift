import Foundation

nonisolated struct HandSpeedSession: Codable, Identifiable, Sendable {
    let id: UUID
    let date: Date
    let results: [ReactionTimeResult]

    init(id: UUID = UUID(), date: Date = Date(), results: [ReactionTimeResult] = []) {
        self.id = id
        self.date = date
        self.results = results
    }

    var validResults: [ReactionTimeResult] {
        results.filter { $0.wasInStance }
    }

    var averageMs: Double? {
        let valid = validResults
        guard !valid.isEmpty else { return nil }
        return valid.map(\.reactionTimeMs).reduce(0, +) / Double(valid.count)
    }

    var bestMs: Double? {
        validResults.map(\.reactionTimeMs).min()
    }

    var worstMs: Double? {
        validResults.map(\.reactionTimeMs).max()
    }

    var stillnessRate: Double {
        let valid = validResults
        guard !valid.isEmpty else { return 0 }
        let stillCount = valid.filter(\.wasStillAtWhistle).count
        return Double(stillCount) / Double(valid.count)
    }
}
