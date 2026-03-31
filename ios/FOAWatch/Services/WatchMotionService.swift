import CoreMotion
import Foundation

class WatchMotionService {
    private let motionManager = CMMotionManager()
    private let motionQueue = OperationQueue()

    // State
    private(set) var isInFaceoffStance: Bool = false
    private(set) var isStill: Bool = false
    private var isMonitoring: Bool = false

    // Whistle timing
    private var whistleTimestamp: TimeInterval? = nil
    private var bootTimeOffset: TimeInterval = 0
    private var onMovementDetected: ((Double, Double) -> Void)? = nil
    private var movementDetected: Bool = false

    // Rolling buffers
    private var recentAccelMagnitudes: [Double] = []
    private var movingAverageBuffer: [Double] = []
    private var peakAcceleration: Double = 0

    // Thresholds
    private let stanceZThreshold: Double = 0.5     // g - max |z| when bent over
    private let stanceXYThreshold: Double = 0.7     // g - min sqrt(x^2+y^2) when bent over
    private let stillnessThreshold: Double = 0.05   // g - max net accel for "still"
    private let stillnessWindowSize: Int = 10        // samples
    private let movementThreshold: Double = 0.3      // g - min net accel for "movement detected"
    private let movingAverageSize: Int = 3           // samples for smoothing
    private let timeoutMs: Double = 2000             // max wait for movement

    init() {
        motionQueue.name = "com.foa.motion"
        motionQueue.qualityOfService = .userInteractive
        motionQueue.maxConcurrentOperationCount = 1
    }

    func startMonitoring() {
        guard motionManager.isAccelerometerAvailable, !isMonitoring else { return }

        isMonitoring = true
        movementDetected = false
        whistleTimestamp = nil
        onMovementDetected = nil
        peakAcceleration = 0
        recentAccelMagnitudes = []
        movingAverageBuffer = []

        // Compute boot time offset for wall clock conversion
        bootTimeOffset = Date().timeIntervalSince1970 - ProcessInfo.processInfo.systemUptime

        motionManager.accelerometerUpdateInterval = 0.01 // 100Hz
        motionManager.startAccelerometerUpdates(to: motionQueue) { [weak self] data, _ in
            guard let self, let data else { return }
            self.processAccelerometerData(data)
        }
    }

    func stopMonitoring() {
        isMonitoring = false
        motionManager.stopAccelerometerUpdates()
        whistleTimestamp = nil
        onMovementDetected = nil
    }

    func onWhistle(whistleTimestamp: TimeInterval, completion: @escaping (Double, Double) -> Void) {
        motionQueue.addOperation { [weak self] in
            guard let self else { return }
            self.whistleTimestamp = whistleTimestamp
            self.movementDetected = false
            self.peakAcceleration = 0
            self.movingAverageBuffer = []
            self.onMovementDetected = completion

            // Timeout after 2 seconds
            DispatchQueue.global().asyncAfter(deadline: .now() + self.timeoutMs / 1000.0) { [weak self] in
                guard let self, !self.movementDetected, self.whistleTimestamp != nil else { return }
                self.motionQueue.addOperation {
                    if !self.movementDetected {
                        self.movementDetected = true
                        let callback = self.onMovementDetected
                        self.onMovementDetected = nil
                        self.whistleTimestamp = nil
                        DispatchQueue.main.async {
                            callback?(self.timeoutMs, self.peakAcceleration)
                        }
                    }
                }
            }
        }
    }

    private func processAccelerometerData(_ data: CMAccelerometerData) {
        let x = data.acceleration.x
        let y = data.acceleration.y
        let z = data.acceleration.z

        // Net acceleration (gravity removed)
        let totalMag = sqrt(x * x + y * y + z * z)
        let netAccel = abs(totalMag - 1.0)

        // Stance detection: bent over means Watch is rotated ~90 degrees
        // When upright: |z| ~ 1.0. When bent over: |z| < 0.5 and sqrt(x^2+y^2) > 0.7
        let xyMag = sqrt(x * x + y * y)
        isInFaceoffStance = abs(z) < stanceZThreshold && xyMag > stanceXYThreshold

        // Stillness detection: rolling window of recent samples
        recentAccelMagnitudes.append(netAccel)
        if recentAccelMagnitudes.count > stillnessWindowSize {
            recentAccelMagnitudes.removeFirst()
        }
        isStill = recentAccelMagnitudes.count >= stillnessWindowSize &&
                  recentAccelMagnitudes.allSatisfy { $0 < stillnessThreshold }

        // Movement detection (only active after whistle)
        guard whistleTimestamp != nil, !movementDetected else { return }

        // Track peak
        if netAccel > peakAcceleration {
            peakAcceleration = netAccel
        }

        // 3-sample moving average for noise filtering
        movingAverageBuffer.append(netAccel)
        if movingAverageBuffer.count > movingAverageSize {
            movingAverageBuffer.removeFirst()
        }

        guard movingAverageBuffer.count >= movingAverageSize else { return }

        let avgAccel = movingAverageBuffer.reduce(0, +) / Double(movingAverageBuffer.count)

        if avgAccel > movementThreshold {
            movementDetected = true

            // Convert accelerometer timestamp to wall clock
            let sampleWallClock = bootTimeOffset + data.timestamp
            let reactionTimeSec = sampleWallClock - whistleTimestamp!
            let reactionTimeMs = max(0, reactionTimeSec * 1000.0)

            let peak = peakAcceleration
            let callback = onMovementDetected
            onMovementDetected = nil
            whistleTimestamp = nil

            DispatchQueue.main.async {
                callback?(reactionTimeMs, peak)
            }
        }
    }
}
