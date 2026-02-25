import Foundation

nonisolated enum DrillPhase: Sendable, Equatable {
    case idle
    case countdown(Int)
    case down
    case set
    case whistle
    case swizzle
    case playTime
    case repComplete
    case sessionComplete
}
