import Foundation

nonisolated enum PlayerLevel: String, Codable, CaseIterable, Sendable {
    case youth = "Youth"
    case highSchool = "High School"
    case college = "College"
}

nonisolated struct UserProfile: Codable, Sendable {
    var firstName: String = ""
    var lastName: String = ""

    var fullName: String {
        [firstName, lastName].filter { !$0.isEmpty }.joined(separator: " ")
    }
    var email: String = ""
    var cellPhone: String = ""
    var state: String = ""
    var highSchool: String = ""
    var clubTeam: String = ""
    var graduationYear: String = ""
    var position: String = "FOGO"
    var playerLevel: String = ""
    var totalReps: Int = 0
    var totalPracticeMinutes: Double = 0
    var foaCoach: String = ""
    var contactEmail: String = ""
    var highlightLinks: [String] = ["", "", ""]
    var photoData: Data? = nil
}
