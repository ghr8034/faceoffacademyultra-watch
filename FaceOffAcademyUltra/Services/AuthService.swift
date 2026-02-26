import SwiftUI
import CryptoKit

@Observable
class AuthService {
    var isAuthenticated: Bool = false
    var isEmailVerified: Bool = false
    var currentUserEmail: String = ""
    var verificationCode: String = ""
    var errorMessage: String?

    private static let adminEmails: Set<String> = [
        "admin@thefaceoffacademy.com"
    ]

    var isAdmin: Bool {
        Self.adminEmails.contains(currentUserEmail)
    }

    private let accountsKey = "registeredAccounts"
    private let currentUserKey = "currentUserEmail"
    private let verifiedKey = "emailVerified"

    init() {
        if let email = UserDefaults.standard.string(forKey: currentUserKey), !email.isEmpty {
            currentUserEmail = email
            isAuthenticated = true
            isEmailVerified = UserDefaults.standard.bool(forKey: verifiedKey + email)
        }
    }

    func signUp(email: String, password: String) -> Bool {
        errorMessage = nil
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        guard isValidEmail(trimmedEmail) else {
            errorMessage = "Please enter a valid email address."
            return false
        }
        guard password.count >= 6 else {
            errorMessage = "Password must be at least 6 characters."
            return false
        }

        var accounts = getAccounts()
        guard accounts[trimmedEmail] == nil else {
            errorMessage = "An account with this email already exists."
            return false
        }

        accounts[trimmedEmail] = hashPassword(password)
        saveAccounts(accounts)

        currentUserEmail = trimmedEmail
        isAuthenticated = true
        isEmailVerified = false
        UserDefaults.standard.set(trimmedEmail, forKey: currentUserKey)
        UserDefaults.standard.set(false, forKey: verifiedKey + trimmedEmail)

        sendVerificationCode()
        return true
    }

    func signIn(email: String, password: String) -> Bool {
        errorMessage = nil
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        let accounts = getAccounts()
        guard let storedHash = accounts[trimmedEmail] else {
            errorMessage = "No account found with this email."
            return false
        }

        guard hashPassword(password) == storedHash else {
            errorMessage = "Incorrect password."
            return false
        }

        currentUserEmail = trimmedEmail
        isAuthenticated = true
        isEmailVerified = UserDefaults.standard.bool(forKey: verifiedKey + trimmedEmail)
        UserDefaults.standard.set(trimmedEmail, forKey: currentUserKey)

        if !isEmailVerified {
            sendVerificationCode()
        }
        return true
    }

    func sendVerificationCode() {
        let code = String(format: "%06d", Int.random(in: 0...999999))
        verificationCode = code
        UserDefaults.standard.set(code, forKey: "pendingVerification_" + currentUserEmail)
    }

    func verifyEmail(code: String) -> Bool {
        errorMessage = nil
        let storedCode = UserDefaults.standard.string(forKey: "pendingVerification_" + currentUserEmail) ?? ""

        guard code == storedCode else {
            errorMessage = "Invalid verification code. Please try again."
            return false
        }

        isEmailVerified = true
        UserDefaults.standard.set(true, forKey: verifiedKey + currentUserEmail)
        UserDefaults.standard.removeObject(forKey: "pendingVerification_" + currentUserEmail)
        return true
    }

    func signOut() {
        UserDefaults.standard.removeObject(forKey: currentUserKey)
        UserDefaults.standard.synchronize()
        currentUserEmail = ""
        verificationCode = ""
        errorMessage = nil
        isEmailVerified = false
        isAuthenticated = false
    }

    private func isValidEmail(_ email: String) -> Bool {
        let pattern = #"^[A-Z0-9a-z._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$"#
        return email.range(of: pattern, options: .regularExpression) != nil
    }

    private func hashPassword(_ password: String) -> String {
        let data = Data(password.utf8)
        let hash = SHA256.hash(data: data)
        return hash.compactMap { String(format: "%02x", $0) }.joined()
    }

    private func getAccounts() -> [String: String] {
        guard let data = UserDefaults.standard.data(forKey: accountsKey),
              let accounts = try? JSONDecoder().decode([String: String].self, from: data) else {
            return [:]
        }
        return accounts
    }

    private func saveAccounts(_ accounts: [String: String]) {
        if let data = try? JSONEncoder().encode(accounts) {
            UserDefaults.standard.set(data, forKey: accountsKey)
        }
    }
}
