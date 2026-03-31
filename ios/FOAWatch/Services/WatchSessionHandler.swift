import WatchConnectivity
import Foundation

class WatchSessionHandler: NSObject, WCSessionDelegate {
    private let viewModel: WatchDrillViewModel

    init(viewModel: WatchDrillViewModel) {
        self.viewModel = viewModel
        super.init()
    }

    func activate() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    // MARK: - WCSessionDelegate

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {}

    #if os(iOS)
    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }
    #endif

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        guard let command = message[WatchMessageKey.command] as? String else { return }

        DispatchQueue.main.async { [weak self] in
            guard let self else { return }

            switch command {
            case WatchCommand.phaseChange:
                let phase = message[WatchMessageKey.phase] as? String ?? "idle"
                let rep = message[WatchMessageKey.repNumber] as? Int ?? 0
                let total = message[WatchMessageKey.totalReps] as? Int ?? 0
                self.viewModel.onPhaseChange(phase: phase, rep: rep, total: total)

            case WatchCommand.whistle:
                let timestamp = message[WatchMessageKey.whistleTimestamp] as? TimeInterval ?? Date().timeIntervalSince1970
                let rep = message[WatchMessageKey.repNumber] as? Int ?? 0
                let sessionId = message[WatchMessageKey.sessionId] as? String ?? ""
                self.viewModel.onWhistle(timestamp: timestamp, rep: rep, sessionId: sessionId)

            case WatchCommand.stopDrill:
                self.viewModel.onStopDrill()

            default:
                break
            }
        }
    }
}
