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

    private var drillTask: Task<Void, Never>?
    private var timerTask: Task<Void, Never>?
    private let audioService: AudioService
    private let storageService: StorageService
    private let supabaseService: SupabaseService
    private let authService: AuthService
    private var startTime: Date?

    init(audioService: AudioService, storageService: StorageService, supabaseService: SupabaseService, authService: AuthService) {
        self.audioService = audioService
        self.storageService = storageService
        self.supabaseService = supabaseService
        self.authService = authService
        self.settings = storageService.savedSettings
    }

    func startDrill() {
        guard !isRunning else { return }
        audioService.setupAudioSession()
        isRunning = true
        currentRep = 0
        elapsedTime = 0
        startTime = Date()

        startElapsedTimer()

        drillTask = Task {
            await runCountdown()
            guard !Task.isCancelled else { return }
            for rep in 1...settings.numberOfReps {
                guard !Task.isCancelled else { break }
                currentRep = rep
                await runRep()
            }
            if !Task.isCancelled {
                phase = .sessionComplete
                audioService.playSessionComplete()
                saveDrillSession()
            }
            timerTask?.cancel()
            isRunning = false
        }
    }

    func stopDrill() {
        drillTask?.cancel()
        timerTask?.cancel()
        audioService.stopAll()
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

    private func runRep() async {
        guard !Task.isCancelled else { return }
        phase = .down
        audioService.speakDown()

        let downToSetDelay = settings.randomDownToSetTime
        try? await Task.sleep(for: .milliseconds(Int(downToSetDelay * 1000)))
        guard !Task.isCancelled else { return }

        if settings.swizzleMode {
            phase = .swizzle
            audioService.playSwizzle()

            try? await Task.sleep(for: .milliseconds(1500))
            guard !Task.isCancelled else { return }

            phase = .playTime
            try? await Task.sleep(for: .milliseconds(Int(settings.playTimeAfterWhistle * 1000)))
            guard !Task.isCancelled else { return }
        } else {
            phase = .set
            audioService.speakSet()

            let setToWhistleDelay = settings.randomSetToWhistleTime
            try? await Task.sleep(for: .milliseconds(Int(setToWhistleDelay * 1000)))
            guard !Task.isCancelled else { return }

            phase = .whistle
            audioService.playWhistle(duration: 0.6)

            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }

            phase = .playTime
            try? await Task.sleep(for: .milliseconds(Int(settings.playTimeAfterWhistle * 1000)))
            guard !Task.isCancelled else { return }
        }

        phase = .repComplete
        try? await Task.sleep(for: .milliseconds(300))
        guard !Task.isCancelled else { return }
        if currentRep < settings.numberOfReps {
            audioService.playReadyBeep()
            try? await Task.sleep(for: .milliseconds(1000))
            guard !Task.isCancelled else { return }
        } else {
            try? await Task.sleep(for: .milliseconds(400))
        }
    }

    private func saveDrillSession() {
        let duration = elapsedTime
        let session = DrillSession(
            totalReps: settings.numberOfReps,
            completedReps: currentRep,
            durationSeconds: duration
        )
        storageService.saveSession(session)

        let highlights = storageService.profile.highlightLinks
        Task {
            await supabaseService.syncSession(
                session,
                email: authService.currentUserEmail,
                userName: storageService.profile.fullName,
                state: storageService.profile.state,
                playerLevel: storageService.profile.playerLevel,
                highlightLinks: highlights
            )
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
