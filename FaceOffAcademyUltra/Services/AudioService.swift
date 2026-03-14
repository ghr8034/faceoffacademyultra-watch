import AVFoundation

@Observable
@MainActor
class AudioService: NSObject {
    private var downPlayer: AVAudioPlayer?
    private var setPlayer: AVAudioPlayer?
    private var whistlePlayer: AVAudioPlayer?
    private var swizzlePlayer: AVAudioPlayer?
    private var silencePlayer: AVAudioPlayer?
    private var readyBeepPlayer: AVAudioPlayer?
    private var sessionCompletePlayer: AVAudioPlayer?
    private let synthesizer = AVSpeechSynthesizer()
    var lastPlayedSound: String = ""
    var audioPlaybackConfirmed: Bool = false
    private var sessionActivated: Bool = false
    private var isDrillActive: Bool = false
    private let drillVolume: Float = 3.515625

    override init() {
        super.init()
        activateSession()
        preloadPlayers()
        setupInterruptionHandling()
    }

    func setupAudioSession() {
        isDrillActive = true
        activateSession()
        preloadPlayers()
        startSilenceKeepAlive()
    }

    private func activateSession() {
        guard !sessionActivated else { return }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.allowBluetooth, .allowBluetoothA2DP, .allowAirPlay])
            try session.setActive(true, options: .notifyOthersOnDeactivation)
            try session.overrideOutputAudioPort(.none)
            sessionActivated = true
        } catch {
            print("[AudioService] Session error: \(error)")
        }
    }

    private func setupInterruptionHandling() {
        NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: AVAudioSession.sharedInstance(),
            queue: nil
        ) { [weak self] notification in
            Task { @MainActor [weak self] in
                self?.handleInterruption(notification)
            }
        }
    }

    private func handleInterruption(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let typeValue = userInfo[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: typeValue) else { return }

        switch type {
        case .began:
            break
        case .ended:
            let optionsValue = userInfo[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            let options = AVAudioSession.InterruptionOptions(rawValue: optionsValue)
            if options.contains(.shouldResume) || isDrillActive {
                sessionActivated = false
                activateSession()
                if isDrillActive {
                    startSilenceKeepAlive()
                }
            }
        @unknown default:
            break
        }
    }

    private func findAudioFile(named name: String, ext: String) -> URL? {
        if let url = Bundle.main.url(forResource: name, withExtension: ext) {
            return url
        }
        if let url = Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "Resources") {
            return url
        }
        return nil
    }

    private func preloadPlayers() {
        if downPlayer == nil, let url = findAudioFile(named: "down", ext: "m4a") {
            if let amplified = createAmplifiedPlayer(from: url) {
                downPlayer = amplified
            } else {
                downPlayer = try? AVAudioPlayer(contentsOf: url)
                downPlayer?.volume = 1.0
                downPlayer?.prepareToPlay()
            }
        }
        if setPlayer == nil, let url = findAudioFile(named: "set", ext: "m4a") {
            if let amplified = createAmplifiedPlayer(from: url) {
                setPlayer = amplified
            } else {
                setPlayer = try? AVAudioPlayer(contentsOf: url)
                setPlayer?.volume = 1.0
                setPlayer?.prepareToPlay()
            }
        }
        if whistlePlayer == nil, let url = findAudioFile(named: "whistle", ext: "m4a") {
            if let amplified = createAmplifiedPlayer(from: url) {
                whistlePlayer = amplified
            } else {
                whistlePlayer = try? AVAudioPlayer(contentsOf: url)
                whistlePlayer?.volume = 1.0
                whistlePlayer?.prepareToPlay()
            }
        }
        if swizzlePlayer == nil, let url = findAudioFile(named: "swizzle", ext: "m4a") {
            swizzlePlayer = try? AVAudioPlayer(contentsOf: url)
            swizzlePlayer?.volume = 1.0
            swizzlePlayer?.prepareToPlay()
        }
        if sessionCompletePlayer == nil, let url = findAudioFile(named: "session_complete", ext: "m4a") {
            sessionCompletePlayer = try? AVAudioPlayer(contentsOf: url)
            sessionCompletePlayer?.volume = 1.0
            sessionCompletePlayer?.prepareToPlay()
        }
    }

    private func startSilenceKeepAlive() {
        guard silencePlayer == nil else { return }
        let sampleRate: Double = 44100
        let samples = Int(sampleRate * 0.5)
        var silent = [Int16](repeating: 0, count: samples)
        silent[0] = 1
        let wavData = buildWAV(samples: silent, sampleRate: Int(sampleRate))
        do {
            let player = try AVAudioPlayer(data: wavData)
            player.numberOfLoops = -1
            player.volume = 0.01
            player.prepareToPlay()
            player.play()
            silencePlayer = player
        } catch {
            print("[AudioService] Silence keep-alive error: \(error)")
        }
    }

    private func stopSilenceKeepAlive() {
        silencePlayer?.stop()
        silencePlayer = nil
    }

    private func amplifyLoadedPlayers() {
        for player in [downPlayer, setPlayer, whistlePlayer] {
            guard let player else { continue }
            player.enableRate = true
            player.rate = 1.0
        }
    }

    private func amplifyBuffer(from url: URL, gain: Float) -> Data? {
        guard let file = try? AVAudioFile(forReading: url) else { return nil }
        let format = file.processingFormat
        let frameCount = AVAudioFrameCount(file.length)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else { return nil }
        try? file.read(into: buffer)
        guard let floatData = buffer.floatChannelData else { return nil }
        let channels = Int(format.channelCount)
        let frames = Int(buffer.frameLength)
        for ch in 0..<channels {
            for i in 0..<frames {
                floatData[ch][i] = max(-1.0, min(1.0, floatData[ch][i] * gain))
            }
        }
        let sampleRate = Int(format.sampleRate)
        let bitsPerSample: Int16 = 16
        let numChannels = Int16(channels)
        let totalSamples = frames * channels
        var samples = [Int16](repeating: 0, count: totalSamples)
        for i in 0..<frames {
            for ch in 0..<channels {
                let idx = i * channels + ch
                samples[idx] = Int16(max(-1.0, min(1.0, Double(floatData[ch][i]))) * Double(Int16.max))
            }
        }
        return buildWAVMultiChannel(samples: samples, sampleRate: sampleRate, channels: numChannels)
    }

    private func buildWAVMultiChannel(samples: [Int16], sampleRate: Int, channels: Int16) -> Data {
        let bitsPerSample: Int16 = 16
        let byteRate = Int32(sampleRate * Int(channels) * Int(bitsPerSample / 8))
        let blockAlign = Int16(channels * (bitsPerSample / 8))
        let dataSize = Int32(samples.count * Int(bitsPerSample / 8))
        let chunkSize = 36 + dataSize
        var data = Data()
        func append<T>(_ value: T) {
            var v = value
            data.append(Data(bytes: &v, count: MemoryLayout<T>.size))
        }
        data.append(contentsOf: [0x52, 0x49, 0x46, 0x46])
        append(chunkSize)
        data.append(contentsOf: [0x57, 0x41, 0x56, 0x45])
        data.append(contentsOf: [0x66, 0x6D, 0x74, 0x20])
        append(Int32(16))
        append(Int16(1))
        append(channels)
        append(Int32(sampleRate))
        append(byteRate)
        append(blockAlign)
        append(bitsPerSample)
        data.append(contentsOf: [0x64, 0x61, 0x74, 0x61])
        append(dataSize)
        for sample in samples {
            append(sample)
        }
        return data
    }

    private func createAmplifiedPlayer(from url: URL) -> AVAudioPlayer? {
        guard let amplifiedData = amplifyBuffer(from: url, gain: drillVolume) else { return nil }
        let player = try? AVAudioPlayer(data: amplifiedData)
        player?.volume = 1.0
        player?.prepareToPlay()
        return player
    }

    private func playPreloaded(_ player: AVAudioPlayer?, label: String) -> Bool {
        guard let player else { return false }
        player.currentTime = 0
        player.prepareToPlay()
        if player.play() {
            lastPlayedSound = "\(label) \u{1F50A}"
            audioPlaybackConfirmed = true
            return true
        }
        return false
    }

    func speakDown() {
        if playPreloaded(downPlayer, label: "DOWN") { return }
        if let url = findAudioFile(named: "down", ext: "m4a") {
            if let player = createAmplifiedPlayer(from: url) {
                downPlayer = player
                if player.play() {
                    lastPlayedSound = "DOWN \u{1F50A}"
                    audioPlaybackConfirmed = true
                    return
                }
            }
        }
        lastPlayedSound = "DOWN (TTS)"
        audioPlaybackConfirmed = true
        speakWord("Down")
    }

    func speakSet() {
        if playPreloaded(setPlayer, label: "SET") { return }
        if let url = findAudioFile(named: "set", ext: "m4a") {
            if let player = createAmplifiedPlayer(from: url) {
                setPlayer = player
                if player.play() {
                    lastPlayedSound = "SET \u{1F50A}"
                    audioPlaybackConfirmed = true
                    return
                }
            }
        }
        lastPlayedSound = "SET (TTS)"
        audioPlaybackConfirmed = true
        speakWord("Set")
    }

    private func speakWord(_ word: String) {
        synthesizer.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: word)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        utterance.rate = 0.45
        utterance.volume = 1.0
        utterance.pitchMultiplier = 0.9
        synthesizer.speak(utterance)
    }

    func playWhistle(duration: Double = 0.8) {
        if playPreloaded(whistlePlayer, label: "WHISTLE") { return }

        if let url = findAudioFile(named: "whistle", ext: "m4a") {
            if let player = createAmplifiedPlayer(from: url) {
                whistlePlayer = player
                if player.play() {
                    lastPlayedSound = "WHISTLE \u{1F50A}"
                    audioPlaybackConfirmed = true
                    return
                }
            }
        }

        let wavData = generateWhistleWAV(duration: duration)
        do {
            let player = try AVAudioPlayer(data: wavData)
            player.volume = 1.0
            player.prepareToPlay()
            player.play()
            whistlePlayer = player
            lastPlayedSound = "WHISTLE \u{1F50A}"
            audioPlaybackConfirmed = true
        } catch {
            print("[AudioService] Whistle playback failed: \(error)")
        }
    }

    func stopWhistle() {
        whistlePlayer?.stop()
        whistlePlayer = nil
    }

    func playReadyBeep() {
        if playPreloaded(readyBeepPlayer, label: "BEEP") { return }
        let wavData = generateReadyBeepWAV()
        do {
            let player = try AVAudioPlayer(data: wavData)
            player.volume = 0.875
            player.prepareToPlay()
            player.play()
            readyBeepPlayer = player
            lastPlayedSound = "BEEP \u{1F50A}"
            audioPlaybackConfirmed = true
        } catch {
            print("[AudioService] Ready beep error: \(error)")
        }
    }

    func playSwizzle() {
        if playPreloaded(swizzlePlayer, label: "SWIZZLE") { return }
        if let url = findAudioFile(named: "swizzle", ext: "m4a") {
            do {
                let player = try AVAudioPlayer(contentsOf: url)
                swizzlePlayer = player
                player.volume = 1.0
                player.prepareToPlay()
                if player.play() {
                    lastPlayedSound = "SWIZZLE \u{1F50A}"
                    audioPlaybackConfirmed = true
                    return
                }
            } catch {
                print("[AudioService] Swizzle play error: \(error)")
            }
        }
        lastPlayedSound = "SWIZZLE (TTS)"
        audioPlaybackConfirmed = true
        speakWord("Swizzle")
    }

    func playSessionComplete() {
        if playPreloaded(sessionCompletePlayer, label: "SESSION_COMPLETE") { return }
        if let url = findAudioFile(named: "session_complete", ext: "m4a") {
            do {
                let player = try AVAudioPlayer(contentsOf: url)
                sessionCompletePlayer = player
                player.volume = 1.0
                player.prepareToPlay()
                if player.play() {
                    lastPlayedSound = "SESSION_COMPLETE \u{1F50A}"
                    audioPlaybackConfirmed = true
                    return
                }
            } catch {
                print("[AudioService] Session complete play error: \(error)")
            }
        }
    }

    func stopAll() {
        isDrillActive = false
        downPlayer?.stop()
        setPlayer?.stop()
        swizzlePlayer?.stop()
        whistlePlayer?.stop()
        readyBeepPlayer?.stop()
        sessionCompletePlayer?.stop()
        synthesizer.stopSpeaking(at: .immediate)
        stopSilenceKeepAlive()
        downPlayer = nil
        setPlayer = nil
        swizzlePlayer = nil
        whistlePlayer = nil
        readyBeepPlayer = nil
        sessionCompletePlayer = nil
        lastPlayedSound = ""
        audioPlaybackConfirmed = false
    }

    private func generateReadyBeepWAV() -> Data {
        let sampleRate: Double = 44100
        let duration: Double = 0.15
        let totalSamples = Int(sampleRate * duration)
        var samples = [Int16](repeating: 0, count: totalSamples)
        let frequency: Double = 440.0

        for i in 0..<totalSamples {
            let t = Double(i) / sampleRate
            let progress = Double(i) / Double(totalSamples)

            let envelope: Double
            if progress < 0.05 {
                envelope = progress / 0.05
            } else if progress > 0.6 {
                let fade = (progress - 0.6) / 0.4
                envelope = 1.0 - fade * fade
            } else {
                envelope = 1.0
            }

            let sine = sin(2.0 * .pi * frequency * t)
            let harmonic = sine + 0.3 * sin(2.0 * .pi * frequency * 2.0 * t)
            let normalized = harmonic / 1.3
            let final = normalized * envelope * 0.6
            let clamped = max(-1.0, min(1.0, final))
            samples[i] = Int16(clamped * Double(Int16.max))
        }

        return buildWAV(samples: samples, sampleRate: Int(sampleRate))
    }

    private func generateWhistleWAV(duration: Double) -> Data {
        let sampleRate: Double = 44100
        let totalSamples = Int(sampleRate * duration)

        let fundamentals: [(freq: Double, amp: Double)] = [
            (2200, 1.0),
            (2640, 0.7),
            (3300, 0.45),
            (4400, 0.2)
        ]

        var phases = [Double](repeating: 0, count: fundamentals.count)
        var samples = [Int16](repeating: 0, count: totalSamples)
        var trillPhase: Double = 0

        for i in 0..<totalSamples {
            let t = Double(i) / sampleRate
            let progress = Double(i) / Double(totalSamples)

            let envelope: Double
            if progress < 0.005 {
                envelope = progress / 0.005
            } else if progress < 0.03 {
                let p = (progress - 0.005) / 0.025
                envelope = 1.0 - p * 0.1
            } else if progress > 0.85 {
                let fadeProgress = (progress - 0.85) / 0.15
                envelope = 0.9 * (1.0 - fadeProgress * fadeProgress * fadeProgress)
            } else {
                envelope = 0.9
            }

            let trillRate: Double = 22.0
            trillPhase += 2.0 * .pi * trillRate / sampleRate
            if trillPhase > 2.0 * .pi { trillPhase -= 2.0 * .pi }
            let trillMod = 0.7 + 0.3 * abs(sin(trillPhase))

            let freqWobble = sin(2.0 * .pi * 6.0 * t) * 25.0
                + sin(2.0 * .pi * 3.0 * t) * 10.0

            var mixed: Double = 0
            for j in 0..<fundamentals.count {
                let freq = fundamentals[j].freq + freqWobble * (1.0 + Double(j) * 0.15)
                let dt = 1.0 / sampleRate
                phases[j] += 2.0 * .pi * freq * dt
                if phases[j] > 2.0 * .pi { phases[j] -= 2.0 * .pi }

                let sine = sin(phases[j])
                let harmonic = sine + 0.25 * sin(phases[j] * 2.0) + 0.08 * sin(phases[j] * 3.0)
                mixed += harmonic * fundamentals[j].amp
            }

            let breathNoise = Double.random(in: -1.0...1.0)
            let filteredNoise = breathNoise * 0.06 * envelope

            let burstNoise: Double
            if progress < 0.015 {
                burstNoise = Double.random(in: -1.0...1.0) * 0.2 * (1.0 - progress / 0.015)
            } else {
                burstNoise = 0
            }

            let totalAmp = fundamentals.reduce(0.0) { $0 + $1.amp }
            let normalized = mixed / totalAmp
            let final = (normalized * trillMod + filteredNoise + burstNoise) * envelope * 0.8
            let clamped = max(-1.0, min(1.0, final))
            samples[i] = Int16(clamped * Double(Int16.max))
        }

        return buildWAV(samples: samples, sampleRate: Int(sampleRate))
    }

    private func buildWAV(samples: [Int16], sampleRate: Int) -> Data {
        let numChannels: Int16 = 1
        let bitsPerSample: Int16 = 16
        let byteRate = Int32(sampleRate * Int(numChannels) * Int(bitsPerSample / 8))
        let blockAlign = Int16(numChannels * (bitsPerSample / 8))
        let dataSize = Int32(samples.count * Int(bitsPerSample / 8))
        let chunkSize = 36 + dataSize

        var data = Data()

        func append<T>(_ value: T) {
            var v = value
            data.append(Data(bytes: &v, count: MemoryLayout<T>.size))
        }

        data.append(contentsOf: [0x52, 0x49, 0x46, 0x46])
        append(chunkSize)
        data.append(contentsOf: [0x57, 0x41, 0x56, 0x45])
        data.append(contentsOf: [0x66, 0x6D, 0x74, 0x20])
        append(Int32(16))
        append(Int16(1))
        append(numChannels)
        append(Int32(sampleRate))
        append(byteRate)
        append(blockAlign)
        append(bitsPerSample)
        data.append(contentsOf: [0x64, 0x61, 0x74, 0x61])
        append(dataSize)

        for sample in samples {
            append(sample)
        }

        return data
    }
}
