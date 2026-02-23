import Foundation

nonisolated struct DrillSettings: Codable, Sendable {
    var numberOfReps: Int = 10
    var minDownToSetTime: Double = 1.0
    var maxDownToSetTime: Double = 3.0
    var minSetToWhistleTime: Double = 1.0
    var maxSetToWhistleTime: Double = 5.0
    var swizzleMode: Bool = false
    var playTimeAfterWhistle: Double = 2.0

    var randomDownToSetTime: Double {
        Double.random(in: minDownToSetTime...maxDownToSetTime)
    }

    var randomSetToWhistleTime: Double {
        if swizzleMode { return 0.5 }
        return Double.random(in: minSetToWhistleTime...maxSetToWhistleTime)
    }
}
