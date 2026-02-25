import Foundation

nonisolated struct HandSpeedReading: Identifiable, Sendable {
    let id = UUID()
    let speed: Double
    let timestamp: Date
}

nonisolated struct HandSpeedSession: Identifiable, Sendable {
    let id = UUID()
    let readings: [HandSpeedReading]
    let peakSpeed: Double
    let averageSpeed: Double
    let date: Date
}
