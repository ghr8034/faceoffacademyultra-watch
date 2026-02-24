import Foundation

nonisolated struct TechniqueReminder: Codable, Identifiable, Sendable, Hashable {
    let id: UUID
    var technique: FaceoffTechnique
    var reminderTime: Date
    var isEnabled: Bool
    var daysOfWeek: Set<Int>

    init(id: UUID = UUID(), technique: FaceoffTechnique = .clamp, reminderTime: Date = Calendar.current.date(from: DateComponents(hour: 8, minute: 0)) ?? Date(), isEnabled: Bool = true, daysOfWeek: Set<Int> = Set(1...7)) {
        self.id = id
        self.technique = technique
        self.reminderTime = reminderTime
        self.isEnabled = isEnabled
        self.daysOfWeek = daysOfWeek
    }
}

nonisolated enum FaceoffTechnique: String, Codable, CaseIterable, Sendable {
    case clamp = "Clamp"
    case plunger = "Plunger"
    case rake = "Rake"
    case pushPull = "Push/Pull"
    case quickHands = "Chops"
    case wristStrength = "Wrist Strength"
    case bodyPosition = "Stance Optimization"
    case counterMoves = "Counter Moves"
    case exitSpeed = "Exit Speed"
    case gripWork = "Grip Work"
    case wallBall = "Wall Ball"

    var icon: String {
        switch self {
        case .clamp: return "hand.raised.fill"
        case .plunger: return "arrow.down.circle.fill"
        case .rake: return "arrow.left.and.right"
        case .pushPull: return "arrow.up.arrow.down"
        case .quickHands: return "bolt.fill"
        case .wristStrength: return "dumbbell.fill"
        case .bodyPosition: return "figure.stand"
        case .counterMoves: return "arrow.triangle.2.circlepath"
        case .exitSpeed: return "hare.fill"
        case .gripWork: return "hand.point.up.fill"
        case .wallBall: return "figure.lacrosse"
        }
    }

    var tip: String {
        switch self {
        case .clamp: return "Focus on snapping wrists over the ball"
        case .plunger: return "Drive straight down through the ball"
        case .rake: return "Quick pull back motion off the whistle"
        case .pushPull: return "Read your opponent and react"
        case .quickHands: return "First move wins — speed is everything"
        case .wristStrength: return "Strong wrists control the X"
        case .bodyPosition: return "Low center of gravity, wide base"
        case .counterMoves: return "Always have a Plan B ready"
        case .exitSpeed: return "Win it clean and get out fast"
        case .gripWork: return "Choke up or slide back — own your grip"
        case .wallBall: return "Reps on the wall build muscle memory"
        }
    }
}
