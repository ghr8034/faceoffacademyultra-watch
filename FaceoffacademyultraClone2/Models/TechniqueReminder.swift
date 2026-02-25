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
    case rake = "Bottom Rail"
    case pushPull = "Thump Punch"
    case wristStrength = "R.E.P.S Band Work"
    case bodyPosition = "Stance Optimization"
    case counterMoves = "Counter Moves"
    case exitSpeed = "Exit Variations"
    case wallBall = "Wall Ball"
    case handSpeed = "Hand Speed Progression"

    var icon: String {
        switch self {
        case .clamp: return "hand.raised.fill"
        case .plunger: return "arrow.down.circle.fill"
        case .rake: return "arrow.left.and.right"
        case .pushPull: return "hand.thumbsup.fill"
        case .wristStrength: return "dumbbell.fill"
        case .bodyPosition: return "figure.stand"
        case .counterMoves: return "arrow.triangle.2.circlepath"
        case .exitSpeed: return "hare.fill"
        case .wallBall: return "figure.lacrosse"
        case .handSpeed: return "bolt.fill"
        }
    }

    var tip: String {
        switch self {
        case .clamp: return "Focus on getting ball stop to the ball"
        case .plunger: return "Get in and out with half the ball"
        case .rake: return "Rakes variations & RVC"
        case .pushPull: return "True up angles to the ball"
        case .wristStrength: return "R.E.P.S Band work- optimized power & precision"
        case .bodyPosition: return "Balanced feet"
        case .counterMoves: return "Failing to prepare is preparing to fail"
        case .exitSpeed: return "Become UNcounterable"
        case .wallBall: return "Don't be a fogo, sharpen the stick!"
        case .handSpeed: return "FOA hand speed work out"
        }
    }
}
