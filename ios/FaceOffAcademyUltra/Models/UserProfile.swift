import Foundation

nonisolated struct UserProfile: Codable, Sendable {
    var firstName: String = ""
    var lastName: String = ""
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

    var fullName: String {
        [firstName, lastName].filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }.joined(separator: " ")
    }

    var isProfileComplete: Bool {
        !firstName.trimmingCharacters(in: .whitespaces).isEmpty &&
        !lastName.trimmingCharacters(in: .whitespaces).isEmpty &&
        !cellPhone.trimmingCharacters(in: .whitespaces).isEmpty &&
        !state.trimmingCharacters(in: .whitespaces).isEmpty &&
        !highSchool.trimmingCharacters(in: .whitespaces).isEmpty &&
        !graduationYear.isEmpty &&
        !contactEmail.trimmingCharacters(in: .whitespaces).isEmpty
    }
}
