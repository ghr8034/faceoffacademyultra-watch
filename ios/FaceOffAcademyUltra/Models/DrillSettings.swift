import Foundation

nonisolated struct DrillSettings: Codable, Sendable {
    var numberOfReps: Int = 10
    var minDownToSetTime: Double = 1.0
    var maxDownToSetTime: Double = 3.0
    var minSetToWhistleTime: Double = 1.0
    var maxSetToWhistleTime: Double = 5.0
    var swizzleMode: Bool = false
    var playTimeAfterWhistle: Double = 2.0
    var handSpeedTrackingEnabled: Bool = true

    var randomDownToSetTime: Double {
        let lo = min(minDownToSetTime, maxDownToSetTime)
        let hi = max(minDownToSetTime, maxDownToSetTime)
        return Double.random(in: lo...hi)
    }

    var randomSetToWhistleTime: Double {
        let lo = min(minSetToWhistleTime, maxSetToWhistleTime)
        let hi = max(minSetToWhistleTime, maxSetToWhistleTime)
        return Double.random(in: lo...hi)
    }
}
