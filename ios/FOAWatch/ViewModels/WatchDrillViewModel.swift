import SwiftUI
import WatchConnectivity

@Observable
class WatchDrillViewModel {
    var currentPhase: String = "idle"
    var repNumber: Int = 0
    var totalReps: Int = 0
    var reactionTimeMs: Double? = nil
    var isInStance: Bool = false
    var isStill: Bool = false
    var sessionResults: [ReactionTimeResult] = []
    var isDrillActive: Bool = false

    let motionService = WatchMotionService()

    var phaseDisplayText: String {
        switch currentPhase {
        case "down": return "DOWN"
        case "set": return "SET"
        case "whistle": return "GO!"
        case "swizzle": return "SWIZZLE!"
        case "playTime": return "PLAY"
        case "repComplete": return "REP \(repNumber)"
        default: return "READY"
        }
    }

    var phaseColor: Color {
        switch currentPhase {
        case "down": return Color(red: 1.0, green: 0.6, blue: 0.0)
        case "set": return Color(red: 1.0, green: 0.84, blue: 0.0)
        case "whistle": return Color(red: 0.0, green: 1.0, blue: 0.4)
        case "swizzle": return Color(red: 0.0, green: 1.0, blue: 0.4)
        case "playTime": return Color(red: 0.0, green: 0.8, blue: 1.0)
        case "repComplete": return Color(red: 0.96, green: 0.72, blue: 0.19)
        default: return .white
        }
    }

    func onPhaseChange(phase: String, rep: Int, total: Int) {
        currentPhase = phase
        repNumber = rep
        totalReps = total
        isDrillActive = true

        if phase == "down" {
            reactionTimeMs = nil
            motionService.startMonitoring()
        }

        if phase == "set" || phase == "down" {
            isInStance = motionService.isInFaceoffStance
            isStill = motionService.isStill
        }
    }

    func onWhistle(timestamp: TimeInterval, rep: Int, sessionId: String) {
        let wasInStance = motionService.isInFaceoffStance
        let wasStill = motionService.isStill

        motionService.onWhistle(whistleTimestamp: timestamp) { [weak self] reactionMs, peakAccel in
            guard let self else { return }
            self.reactionTimeMs = wasInStance ? reactionMs : nil

            let result = ReactionTimeResult(
                repNumber: rep,
                reactionTimeMs: reactionMs,
                wasInStance: wasInStance,
                wasStillAtWhistle: wasStill,
                peakAcceleration: peakAccel
            )
            self.sessionResults.append(result)

            // Send result back to iPhone
            self.sendResultToPhone(result: result)
        }
    }

    func onStopDrill() {
        isDrillActive = false
        currentPhase = "idle"
        motionService.stopMonitoring()
    }

    func resetForNewSession() {
        sessionResults = []
        reactionTimeMs = nil
        currentPhase = "idle"
    }

    private func sendResultToPhone(result: ReactionTimeResult) {
        guard WCSession.default.isReachable else { return }
        let message: [String: Any] = [
            WatchMessageKey.command: WatchCommand.reactionResult,
            WatchMessageKey.repNumber: result.repNumber,
            WatchMessageKey.reactionTimeMs: result.reactionTimeMs,
            WatchMessageKey.wasInStance: result.wasInStance,
            WatchMessageKey.wasStill: result.wasStillAtWhistle,
            WatchMessageKey.peakAcceleration: result.peakAcceleration
        ]
        WCSession.default.sendMessage(message, replyHandler: nil, errorHandler: nil)
    }

    var averageMs: Double? {
        let valid = sessionResults.filter(\.wasInStance)
        guard !valid.isEmpty else { return nil }
        return valid.map(\.reactionTimeMs).reduce(0, +) / Double(valid.count)
    }

    var bestMs: Double? {
        sessionResults.filter(\.wasInStance).map(\.reactionTimeMs).min()
    }
}
