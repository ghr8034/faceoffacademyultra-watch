import SwiftUI

@Observable
@MainActor
class DrillViewModel {
    var settings: DrillSettings = DrillSettings()
    var phase: DrillPhase = .idle
    var currentRep: Int = 0
    var isRunning: Bool = false
    var countdownValue: Int = 3
    var elapsedTime: Double = 0
    var lastReactionTimeMs: Double? = nil
    var handSpeedSession: HandSpeedSession?

    private var drillTask: Task<Void, Never>?
    private var timerTask: Task<Void, Never>?
    private let audioService: AudioService
    private let storageService: StorageService
    private let supabaseService: SupabaseService
    private let authService: AuthService
    private let watchService: WatchConnectivityService?
    private var startTime: Date?
    private var sessionId: UUID = UUID()

    init(audioService: AudioService, storageService: StorageService, supabaseService: SupabaseService, authService: AuthService, watchService: WatchConnectivityService? = nil) {
        self.audioService = audioService
        self.storageService = storageService
        self.supabaseService = supabaseService
        self.authService = authService
        self.watchService = watchService
        self.settings = storageService.savedSettings
    }

    func startDrill() {
        guard !isRunning else { return }
        audioService.setupAudioSession()
        isRunning = true
        currentRep = 0
        elapsedTime = 0
        startTime = Date()
        lastReactionTimeMs = nil
        sessionId = UUID()

        if settings.handSpeedTrackingEnabled {
            watchService?.resetSession()
        }

        startElapsedTimer()

        drillTask = Task {
            await runCountdown()
            guard !Task.isCancelled else { return }
            for rep in 1...settings.numberOfReps {
                guard !Task.isCancelled else { break }
                currentRep = rep
                await runRep(isLastRep: rep == settings.numberOfReps)
            }
            if !Task.isCancelled {
                phase = .sessionComplete
                saveDrillSession()
            }
            isRunning = false
        }
    }

    func stopDrill() {
        drillTask?.cancel()
        timerTask?.cancel()
        audioService.stopAll()
        watchService?.sendStopDrill()
        phase = .idle
        isRunning = false

        if currentRep > 0 {
            saveDrillSession()
        }
    }

    private func startElapsedTimer() {
        timerTask = Task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                if let start = startTime {
                    elapsedTime = Date().timeIntervalSince(start)
                }
            }
        }
    }

    private func runCountdown() async {
        for i in (1...3).reversed() {
            guard !Task.isCancelled else { return }
            countdownValue = i
            phase = .countdown(i)
            try? await Task.sleep(for: .seconds(1))
        }
    }

    private func runRep(isLastRep: Bool) async {
        guard !Task.isCancelled else { return }
        phase = .down
        lastReactionTimeMs = nil
        audioService.speakDown()
        watchService?.sendPhaseChange(phase: "down", repNumber: currentRep, totalReps: settings.numberOfReps)

        let downToSetDelay = settings.randomDownToSetTime
        try? await Task.sleep(for: .milliseconds(Int(downToSetDelay * 1000)))
        guard !Task.isCancelled else { return }

        if settings.swizzleMode {
            phase = .swizzle
            audioService.playSwizzle()
            watchService?.sendPhaseChange(phase: "swizzle", repNumber: currentRep, totalReps: settings.numberOfReps)
            if settings.handSpeedTrackingEnabled {
                watchService?.sendWhistle(timestamp: Date(), repNumber: currentRep, sessionId: sessionId)
            }

            try? await Task.sleep(for: .milliseconds(1500))
            guard !Task.isCancelled else { return }

            phase = .playTime
            watchService?.sendPhaseChange(phase: "playTime", repNumber: currentRep, totalReps: settings.numberOfReps)
            updateLastReactionTime()
            try? await Task.sleep(for: .milliseconds(Int(settings.playTimeAfterWhistle * 1000)))
            guard !Task.isCancelled else { return }
        } else {
            phase = .set
            audioService.speakSet()
            watchService?.sendPhaseChange(phase: "set", repNumber: currentRep, totalReps: settings.numberOfReps)

            let setToWhistleDelay = settings.randomSetToWhistleTime
            try? await Task.sleep(for: .milliseconds(Int(setToWhistleDelay * 1000)))
            guard !Task.isCancelled else { return }

            phase = .whistle
            audioService.playWhistle(duration: 0.6)
            watchService?.sendPhaseChange(phase: "whistle", repNumber: currentRep, totalReps: settings.numberOfReps)
            if settings.handSpeedTrackingEnabled {
                watchService?.sendWhistle(timestamp: Date(), repNumber: currentRep, sessionId: sessionId)
            }

            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }

            phase = .playTime
            watchService?.sendPhaseChange(phase: "playTime", repNumber: currentRep, totalReps: settings.numberOfReps)
            updateLastReactionTime()
            try? await Task.sleep(for: .milliseconds(Int(settings.playTimeAfterWhistle * 1000)))
            guard !Task.isCancelled else { return }
        }

        phase = .repComplete
        watchService?.sendPhaseChange(phase: "repComplete", repNumber: currentRep, totalReps: settings.numberOfReps)
        if isLastRep {
            audioService.playRotate()
        }
        try? await Task.sleep(for: .milliseconds(1200))
    }

    private func updateLastReactionTime() {
        if let latest = watchService?.currentSessionResults.last, latest.repNumber == currentRep {
            lastReactionTimeMs = latest.wasInStance ? latest.reactionTimeMs : nil
        }
    }

    private func saveDrillSession() {
        let duration = elapsedTime
        let drillSession = DrillSession(
            totalReps: settings.numberOfReps,
            completedReps: currentRep,
            durationSeconds: duration
        )
        storageService.saveSession(drillSession)

        if let results = watchService?.currentSessionResults, !results.isEmpty {
            let hsSession = HandSpeedSession(id: sessionId, results: results)
            handSpeedSession = hsSession
            storageService.saveHandSpeedSession(hsSession)
        }

        Task {
            await supabaseService.syncSession(
                drillSession,
                email: authService.currentUserEmail,
                userName: storageService.profile.fullName,
                state: storageService.profile.state
            )

            if let results = watchService?.currentSessionResults, !results.isEmpty {
                await supabaseService.syncHandSpeedResults(
                    results,
                    email: authService.currentUserEmail
                )
            }
        }
    }

    var formattedElapsedTime: String {
        let minutes = Int(elapsedTime) / 60
        let seconds = Int(elapsedTime) % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }

    var phaseDisplayText: String {
        switch phase {
        case .idle: return "READY"
        case .countdown(let n): return "\(n)"
        case .down: return "DOWN"
        case .set: return "SET"
        case .whistle: return "GO!"
        case .swizzle: return "SWIZZLE!"
        case .playTime: return "PLAY"
        case .repComplete: return "REP \(currentRep)"
        case .sessionComplete: return "COMPLETE"
        }
    }

    var phaseColor: Color {
        switch phase {
        case .idle: return .white
        case .countdown: return Color(red: 0.96, green: 0.72, blue: 0.19)
        case .down: return Color(red: 1.0, green: 0.6, blue: 0.0)
        case .set: return Color(red: 1.0, green: 0.84, blue: 0.0)
        case .whistle: return Color(red: 0.0, green: 1.0, blue: 0.4)
        case .swizzle: return Color(red: 0.0, green: 1.0, blue: 0.4)
        case .playTime: return Color(red: 0.0, green: 0.8, blue: 1.0)
        case .repComplete: return Color(red: 0.96, green: 0.72, blue: 0.19)
        case .sessionComplete: return Color(red: 0.0, green: 1.0, blue: 0.4)
        }
    }
}
