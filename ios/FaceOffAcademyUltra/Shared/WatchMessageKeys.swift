import Foundation

enum WatchMessageKey {
    static let command = "command"
    static let phase = "phase"
    static let whistleTimestamp = "whistleTimestamp"
    static let repNumber = "repNumber"
    static let totalReps = "totalReps"
    static let sessionId = "sessionId"
    static let reactionTimeMs = "reactionTimeMs"
    static let wasInStance = "wasInStance"
    static let wasStill = "wasStill"
    static let peakAcceleration = "peakAcceleration"
}

enum WatchCommand {
    static let phaseChange = "phaseChange"
    static let whistle = "whistle"
    static let stopDrill = "stopDrill"
    static let reactionResult = "reactionResult"
}
