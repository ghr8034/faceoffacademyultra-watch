import SwiftUI
import Supabase
import CryptoKit

@Observable
class AuthService {
    var isAuthenticated: Bool = false
    var isEmailVerified: Bool = false
    var currentUserEmail: String = ""
    var errorMessage: String?
    var isLoading: Bool = false
    var showForgotPassword: Bool = false
    var passwordResetSent: Bool = false

    private static let adminEmails: Set<String> = [
        "admin@thefaceoffacademy.com"
    ]

    var isAdmin: Bool {
        Self.adminEmails.contains(currentUserEmail)
    }

    private let currentUserKey = "currentUserEmail"
    private let verifiedKey = "emailVerified"
    private let legacyAccountsKey = "registeredAccounts"

    init() {
        if let email = UserDefaults.standard.string(forKey: currentUserKey), !email.isEmpty {
            currentUserEmail = email
            isAuthenticated = true
            isEmailVerified = UserDefaults.standard.bool(forKey: verifiedKey + email)
        }
    }

    func restoreSession() async {
        do {
            let session = try await supabase.auth.session
            let email = session.user.email ?? ""
            let verified = session.user.emailConfirmedAt != nil
            currentUserEmail = email
            isAuthenticated = true
            isEmailVerified = verified
            UserDefaults.standard.set(email, forKey: currentUserKey)
            UserDefaults.standard.set(verified, forKey: verifiedKey + email)
        } catch {
            if let email = UserDefaults.standard.string(forKey: currentUserKey), !email.isEmpty {
                currentUserEmail = email
                isAuthenticated = true
                isEmailVerified = UserDefaults.standard.bool(forKey: verifiedKey + email)
            }
        }
    }

    func signUp(email: String, password: String) async -> Bool {
        errorMessage = nil
        isLoading = true
        defer { isLoading = false }

        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        guard isValidEmail(trimmedEmail) else {
            errorMessage = "Please enter a valid email address."
            return false
        }
        guard password.count >= 6 else {
            errorMessage = "Password must be at least 6 characters."
            return false
        }

        do {
            let response = try await supabase.auth.signUp(
                email: trimmedEmail,
                password: password
            )

            switch response {
            case .session(let session):
                let userEmail = session.user.email ?? trimmedEmail
                let verified = session.user.emailConfirmedAt != nil
                currentUserEmail = userEmail
                isAuthenticated = true
                isEmailVerified = verified
                UserDefaults.standard.set(userEmail, forKey: currentUserKey)
                UserDefaults.standard.set(verified, forKey: verifiedKey + userEmail)
            case .user(let user):
                if let identities = user.identities, identities.isEmpty {
                    errorMessage = "An account with this email already exists. Please sign in instead."
                    return false
                }
                let userEmail = user.email ?? trimmedEmail
                currentUserEmail = userEmail
                isAuthenticated = true
                isEmailVerified = false
                UserDefaults.standard.set(userEmail, forKey: currentUserKey)
                UserDefaults.standard.set(false, forKey: verifiedKey + userEmail)
            }
            return true
        } catch {
            errorMessage = parseAuthError(error)
            return false
        }
    }

    func signIn(email: String, password: String) async -> Bool {
        errorMessage = nil
        isLoading = true
        defer { isLoading = false }

        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        do {
            let session = try await supabase.auth.signIn(
                email: trimmedEmail,
                password: password
            )
            let userEmail = session.user.email ?? trimmedEmail
            let verified = session.user.emailConfirmedAt != nil
            currentUserEmail = userEmail
            isAuthenticated = true
            isEmailVerified = verified
            UserDefaults.standard.set(userEmail, forKey: currentUserKey)
            UserDefaults.standard.set(verified, forKey: verifiedKey + userEmail)
            return true
        } catch {
            let legacyResult = attemptLegacySignIn(email: trimmedEmail, password: password)
            if legacyResult {
                do {
                    let response = try await supabase.auth.signUp(
                        email: trimmedEmail,
                        password: password
                    )
                    switch response {
                    case .session(let session):
                        let verified = session.user.emailConfirmedAt != nil
                        isEmailVerified = verified
                        UserDefaults.standard.set(verified, forKey: verifiedKey + trimmedEmail)
                    case .user:
                        isEmailVerified = false
                        UserDefaults.standard.set(false, forKey: verifiedKey + trimmedEmail)
                    }
                } catch {}
                currentUserEmail = trimmedEmail
                isAuthenticated = true
                UserDefaults.standard.set(trimmedEmail, forKey: currentUserKey)
                return true
            }
            errorMessage = parseAuthError(error)
            return false
        }
    }

    func signOut() {
        Task {
            try? await supabase.auth.signOut()
        }
        UserDefaults.standard.removeObject(forKey: currentUserKey)
        UserDefaults.standard.synchronize()
        currentUserEmail = ""
        errorMessage = nil
        isEmailVerified = false
        isAuthenticated = false
        showForgotPassword = false
        passwordResetSent = false
    }

    func deleteAccount() async -> Bool {
        isLoading = true
        defer { isLoading = false }

        do {
            let user = try await supabase.auth.user()
            try await supabase.from("profiles").delete().eq("id", value: user.id.uuidString).execute()
        } catch {}

        do {
            try await supabase.rpc("delete_user").execute()
        } catch {
            do {
                try await supabase.auth.update(user: UserAttributes(data: ["deleted": .bool(true)]))
            } catch {}
        }

        let email = currentUserEmail
        signOut()
        UserDefaults.standard.removeObject(forKey: verifiedKey + email)
        return true
    }

    func resetPassword(email: String) async -> Bool {
        errorMessage = nil
        isLoading = true
        defer { isLoading = false }

        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        guard isValidEmail(trimmedEmail) else {
            errorMessage = "Please enter a valid email address."
            return false
        }

        do {
            try await supabase.auth.resetPasswordForEmail(trimmedEmail)
            passwordResetSent = true
            return true
        } catch {
            errorMessage = "Failed to send reset email. Please try again."
            return false
        }
    }

    func resendVerificationEmail() async -> Bool {
        errorMessage = nil
        isLoading = true
        defer { isLoading = false }

        guard !currentUserEmail.isEmpty else {
            errorMessage = "No email address found."
            return false
        }

        do {
            try await supabase.auth.resend(email: currentUserEmail, type: .signup)
            return true
        } catch {
            errorMessage = "Failed to resend verification email. Please try again."
            return false
        }
    }

    func checkEmailVerification() async -> Bool {
        do {
            let user = try await supabase.auth.user()
            let verified = user.emailConfirmedAt != nil
            if verified {
                isEmailVerified = true
                UserDefaults.standard.set(true, forKey: verifiedKey + currentUserEmail)
            }
            return verified
        } catch {
            return false
        }
    }

    private func isValidEmail(_ email: String) -> Bool {
        let pattern = #"^[A-Z0-9a-z._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$"#
        return email.range(of: pattern, options: .regularExpression) != nil
    }

    private func attemptLegacySignIn(email: String, password: String) -> Bool {
        guard let data = UserDefaults.standard.data(forKey: legacyAccountsKey),
              let accounts = try? JSONDecoder().decode([String: String].self, from: data),
              let storedHash = accounts[email] else {
            return false
        }
        let inputHash = hashPassword(password)
        return inputHash == storedHash
    }

    private func hashPassword(_ password: String) -> String {
        let data = Data(password.utf8)
        let hash = SHA256.hash(data: data)
        return hash.compactMap { String(format: "%02x", $0) }.joined()
    }

    private func parseAuthError(_ error: Error) -> String {
        let message = error.localizedDescription.lowercased()
        let mirrorDesc = String(describing: error).lowercased()
        let combined = message + " " + mirrorDesc
        if combined.contains("rate limit") || combined.contains("rate_limit") || combined.contains("429") || combined.contains("too many requests") {
            return "Too many attempts. Please wait a few minutes and try again."
        } else if combined.contains("invalid login") || combined.contains("invalid credentials") {
            return "Incorrect email or password."
        } else if combined.contains("already registered") || combined.contains("already exists") || combined.contains("user already registered") {
            return "An account with this email already exists. Please sign in instead."
        } else if combined.contains("email not confirmed") {
            return "Please verify your email before signing in."
        } else if combined.contains("network") || combined.contains("connection") || combined.contains("could not connect") || combined.contains("urlsessiontask") || combined.contains("timed out") {
            return "Network error. Please check your internet connection and try again."
        } else if combined.contains("weak password") || (combined.contains("password") && combined.contains("too short")) {
            return "Password is too weak. Please use at least 6 characters."
        } else if combined.contains("signup_disabled") || combined.contains("signups not allowed") {
            return "Sign-ups are currently disabled. Please contact support."
        } else if combined.contains("email_address_invalid") || combined.contains("invalid email") {
            return "Please enter a valid email address."
        }
        let fallback = error.localizedDescription
        if !fallback.isEmpty && fallback != "The operation couldn\u{2019}t be completed." {
            return fallback
        }
        return "Something went wrong. Please try again."
    }
}
