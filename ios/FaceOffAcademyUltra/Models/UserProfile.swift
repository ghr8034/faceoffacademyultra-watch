import Foundation

nonisolated struct UserProfile: Codable, Sendable {
    var name: String = ""
    var email: String = ""
    var cellPhone: String = ""
    var state: String = ""
    var highSchool: String = ""
    var clubTeam: String = ""
    var graduationYear: String = ""
    var position: String = "FOGO"
    var totalReps: Int = 0
    var totalPracticeMinutes: Double = 0
    var foaCoach: String = ""
    var contactEmail: String = ""
    var highlightLinks: [String] = ["", "", ""]
    var photoData: Data? = nil

    var isProfileComplete: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty &&
        !cellPhone.trimmingCharacters(in: .whitespaces).isEmpty &&
        !state.trimmingCharacters(in: .whitespaces).isEmpty &&
        !highSchool.trimmingCharacters(in: .whitespaces).isEmpty &&
        !graduationYear.isEmpty &&
        !contactEmail.trimmingCharacters(in: .whitespaces).isEmpty
    }
}
