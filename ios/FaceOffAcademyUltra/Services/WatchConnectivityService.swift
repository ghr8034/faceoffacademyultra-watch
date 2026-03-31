import Foundation
import WatchConnectivity

@Observable
@MainActor
class WatchConnectivityService: NSObject, @preconcurrency WCSessionDelegate {
    var isWatchReachable: Bool = false
    var isPaired: Bool = false
    var isWatchAppInstalled: Bool = false
    var currentSessionResults: [ReactionTimeResult] = []

    private var session: WCSession?

    override init() {
        super.init()
    }

    func activate() {
        guard WCSession.isSupported() else { return }
        let wcSession = WCSession.default
        wcSession.delegate = self
        wcSession.activate()
        session = wcSession
    }

    func resetSession() {
        currentSessionResults = []
    }

    func sendPhaseChange(phase: String, repNumber: Int, totalReps: Int) {
        guard let session, session.isReachable else { return }
        let message: [String: Any] = [
            WatchMessageKey.command: WatchCommand.phaseChange,
            WatchMessageKey.phase: phase,
            WatchMessageKey.repNumber: repNumber,
            WatchMessageKey.totalReps: totalReps
        ]
        session.sendMessage(message, replyHandler: nil, errorHandler: nil)
    }

    func sendWhistle(timestamp: Date, repNumber: Int, sessionId: UUID) {
        guard let session, session.isReachable else { return }
        let message: [String: Any] = [
            WatchMessageKey.command: WatchCommand.whistle,
            WatchMessageKey.whistleTimestamp: timestamp.timeIntervalSince1970,
            WatchMessageKey.repNumber: repNumber,
            WatchMessageKey.sessionId: sessionId.uuidString
        ]
        session.sendMessage(message, replyHandler: nil, errorHandler: nil)
    }

    func sendStopDrill() {
        guard let session, session.isReachable else { return }
        let message: [String: Any] = [
            WatchMessageKey.command: WatchCommand.stopDrill
        ]
        session.sendMessage(message, replyHandler: nil, errorHandler: nil)
    }

    // MARK: - WCSessionDelegate

    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        Task { @MainActor in
            self.isPaired = session.isPaired
            self.isWatchAppInstalled = session.isWatchAppInstalled
            self.isWatchReachable = session.isReachable
        }
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}

    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        Task { @MainActor in
            self.isWatchReachable = session.isReachable
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        guard let command = message[WatchMessageKey.command] as? String,
              command == WatchCommand.reactionResult else { return }

        let repNumber = message[WatchMessageKey.repNumber] as? Int ?? 0
        let reactionTimeMs = message[WatchMessageKey.reactionTimeMs] as? Double ?? 0
        let wasInStance = message[WatchMessageKey.wasInStance] as? Bool ?? true
        let wasStill = message[WatchMessageKey.wasStill] as? Bool ?? true
        let peakAccel = message[WatchMessageKey.peakAcceleration] as? Double ?? 0

        let result = ReactionTimeResult(
            repNumber: repNumber,
            reactionTimeMs: reactionTimeMs,
            wasInStance: wasInStance,
            wasStillAtWhistle: wasStill,
            peakAcceleration: peakAccel
        )

        Task { @MainActor in
            self.currentSessionResults.append(result)
        }
    }
}
