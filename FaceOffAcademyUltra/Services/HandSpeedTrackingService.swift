import Foundation
import ARKit
import Vision
import simd

@Observable
final class HandSpeedTrackingService: NSObject {
    var currentSpeed: Double = 0
    var peakSpeed: Double = 0
    var isTracking: Bool = false
    var hasLiDAR: Bool = false
    var readings: [HandSpeedReading] = []
    var activeSession: ARSession?

    private var arSession: ARSession?
    private let handPoseRequest = VNDetectHumanHandPoseRequest()
    private var previousPosition: simd_float3?
    private var previousTimestamp: TimeInterval?
    private var speedBuffer: [Double] = []
    private let bufferSize = 5

    override init() {
        handPoseRequest.maximumHandCount = 2
        super.init()
        checkLiDARSupport()
    }

    private func checkLiDARSupport() {
        hasLiDAR = ARWorldTrackingConfiguration.supportsFrameSemantics(.smoothedSceneDepth)
            || ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth)
    }

    func startTracking() {
        let session = ARSession()
        session.delegate = self
        arSession = session

        let config = ARWorldTrackingConfiguration()

        if ARWorldTrackingConfiguration.supportsFrameSemantics(.smoothedSceneDepth) {
            config.frameSemantics.insert(.smoothedSceneDepth)
            hasLiDAR = true
        } else if ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth) {
            config.frameSemantics.insert(.sceneDepth)
            hasLiDAR = true
        } else {
            hasLiDAR = false
        }

        session.run(config)
        activeSession = session
        isTracking = true
        currentSpeed = 0
        peakSpeed = 0
        readings = []
        previousPosition = nil
        previousTimestamp = nil
        speedBuffer = []
    }

    func stopTracking() {
        arSession?.pause()
        arSession = nil
        activeSession = nil
        isTracking = false
    }

    func resetSession() {
        peakSpeed = 0
        currentSpeed = 0
        readings = []
        speedBuffer = []
        previousPosition = nil
        previousTimestamp = nil
    }

    private func processFrame(_ frame: ARFrame) {
        let pixelBuffer = frame.capturedImage

        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .right)
        do {
            try handler.perform([handPoseRequest])
        } catch {
            return
        }

        guard let observation = handPoseRequest.results?.first else { return }

        guard let wrist = try? observation.recognizedPoint(.wrist),
              wrist.confidence > 0.5 else { return }

        let middleMCP = try? observation.recognizedPoint(.middleMCP)
        let trackingPoint = (middleMCP?.confidence ?? 0) > 0.5 ? middleMCP! : wrist

        let worldPos: simd_float3?

        if let depthData = frame.smoothedSceneDepth ?? frame.sceneDepth {
            worldPos = worldPosition(from: trackingPoint, frame: frame, depthMap: depthData.depthMap)
        } else {
            worldPos = estimatedPosition(from: trackingPoint, frame: frame, estimatedDepth: 0.8)
        }

        guard let currentPos = worldPos else { return }

        if let prevPos = previousPosition, let prevTime = previousTimestamp {
            let distance = simd_distance(prevPos, currentPos)
            let timeDelta = frame.timestamp - prevTime
            guard timeDelta > 0 else { return }

            let metersPerSecond = Double(distance) / timeDelta
            let mph = metersPerSecond * 2.23694

            if mph < 150 {
                speedBuffer.append(mph)
                if speedBuffer.count > bufferSize {
                    speedBuffer.removeFirst()
                }
                let smoothedSpeed = speedBuffer.reduce(0, +) / Double(speedBuffer.count)

                Task { @MainActor in
                    self.currentSpeed = smoothedSpeed
                    if smoothedSpeed > self.peakSpeed {
                        self.peakSpeed = smoothedSpeed
                    }
                    if smoothedSpeed > 2.0 {
                        self.readings.append(HandSpeedReading(speed: smoothedSpeed, timestamp: Date()))
                    }
                }
            }
        }

        previousPosition = currentPos
        previousTimestamp = frame.timestamp
    }

    private func worldPosition(from point: VNRecognizedPoint, frame: ARFrame, depthMap: CVPixelBuffer) -> simd_float3? {
        let depthWidth = CVPixelBufferGetWidth(depthMap)
        let depthHeight = CVPixelBufferGetHeight(depthMap)

        let depthX = Int(point.location.x * CGFloat(depthWidth))
        let depthY = Int((1.0 - point.location.y) * CGFloat(depthHeight))
        let clampedX = min(max(depthX, 0), depthWidth - 1)
        let clampedY = min(max(depthY, 0), depthHeight - 1)

        CVPixelBufferLockBaseAddress(depthMap, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(depthMap, .readOnly) }

        guard let baseAddress = CVPixelBufferGetBaseAddress(depthMap) else { return nil }
        let bytesPerRow = CVPixelBufferGetBytesPerRow(depthMap)
        let depthPointer = baseAddress.advanced(by: clampedY * bytesPerRow).assumingMemoryBound(to: Float32.self)
        let depth = depthPointer[clampedX]

        guard depth > 0.1, depth < 5.0 else { return nil }

        let intrinsics = frame.camera.intrinsics
        let imageRes = frame.camera.imageResolution

        let pixelX = Float(point.location.x) * Float(imageRes.width)
        let pixelY = Float(1.0 - point.location.y) * Float(imageRes.height)

        let fx = intrinsics[0][0]
        let fy = intrinsics[1][1]
        let cx = intrinsics[2][0]
        let cy = intrinsics[2][1]

        let xCam = (pixelX - cx) / fx * depth
        let yCam = (pixelY - cy) / fy * depth
        let cameraPoint = simd_float4(xCam, yCam, depth, 1.0)

        let worldTransform = frame.camera.viewMatrix(for: .portrait).inverse
        let worldPoint = worldTransform * cameraPoint

        return simd_float3(worldPoint.x, worldPoint.y, worldPoint.z)
    }

    private func estimatedPosition(from point: VNRecognizedPoint, frame: ARFrame, estimatedDepth: Float) -> simd_float3? {
        let intrinsics = frame.camera.intrinsics
        let imageRes = frame.camera.imageResolution

        let pixelX = Float(point.location.x) * Float(imageRes.width)
        let pixelY = Float(1.0 - point.location.y) * Float(imageRes.height)

        let fx = intrinsics[0][0]
        let fy = intrinsics[1][1]
        let cx = intrinsics[2][0]
        let cy = intrinsics[2][1]

        let xCam = (pixelX - cx) / fx * estimatedDepth
        let yCam = (pixelY - cy) / fy * estimatedDepth
        let cameraPoint = simd_float4(xCam, yCam, estimatedDepth, 1.0)

        let worldTransform = frame.camera.viewMatrix(for: .portrait).inverse
        let worldPoint = worldTransform * cameraPoint

        return simd_float3(worldPoint.x, worldPoint.y, worldPoint.z)
    }
}

extension HandSpeedTrackingService: @preconcurrency ARSessionDelegate {
    nonisolated func session(_ session: ARSession, didUpdate frame: ARFrame) {
        Task { @MainActor in
            self.processFrame(frame)
        }
    }
}
