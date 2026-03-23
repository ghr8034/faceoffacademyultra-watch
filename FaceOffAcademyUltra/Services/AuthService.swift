import SwiftUI
import Supabase

@Observable
@MainActor
class AuthService {
    var isAuthenticated: Bool = false
    var isEmailVerified: Bool = false
    var currentUserEmail: String = ""
    var errorMessage: String?
    var isLoading: Bool = false
    var pendingSignUpPassword: String = ""

    private static let adminEmails: Set<String> = [
        "admin@thefaceoffacademy.com"
    ]

    var isAdmin: Bool {
        Self.adminEmails.contains(currentUserEmail)
    }

    var isPendingEmailVerification: Bool {
        isAuthenticated && !isEmailVerified
    }

    func restoreSession() async {
        do {
            let session = try await supabase.auth.session
            currentUserEmail = session.user.email ?? ""
            let confirmedFromSession = session.user.emailConfirmedAt != nil
            if confirmedFromSession {
                isEmailVerified = true
            } else {
                do {
                    let user = try await supabase.auth.user()
                    isEmailVerified = user.emailConfirmedAt != nil
                } catch {
                    isEmailVerified = confirmedFromSession
                }
            }
            isAuthenticated = true
        } catch {
            do {
                try await supabase.auth.refreshSession()
                let session = try await supabase.auth.session
                currentUserEmail = session.user.email ?? ""
                isEmailVerified = session.user.emailConfirmedAt != nil
                isAuthenticated = true
            } catch {
                isAuthenticated = false
                isEmailVerified = false
                currentUserEmail = ""
            }
        }
    }

    func signUp(email: String, password: String) async -> Bool {
        isLoading = true
        errorMessage = nil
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
            let result = try await supabase.auth.signUp(
                email: trimmedEmail,
                password: password
            )
            currentUserEmail = trimmedEmail
            pendingSignUpPassword = password
            isEmailVerified = result.user.emailConfirmedAt != nil
            isAuthenticated = true
            return true
        } catch {
            errorMessage = mapAuthError(error)
            return false
        }
    }

    func signIn(email: String, password: String) async -> Bool {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        guard !trimmedEmail.isEmpty, !password.isEmpty else {
            errorMessage = "Please enter your email and password."
            return false
        }

        do {
            let session = try await supabase.auth.signIn(
                email: trimmedEmail,
                password: password
            )
            currentUserEmail = session.user.email ?? trimmedEmail
            isEmailVerified = session.user.emailConfirmedAt != nil
            isAuthenticated = true
            pendingSignUpPassword = ""
            return true
        } catch {
            errorMessage = mapAuthError(error)
            return false
        }
    }

    func deleteAccount() async {
        do {
            try await supabase.rpc("delete_own_account").execute()
        } catch {
            // RPC may not exist yet — fall through to sign out
        }
        do {
            try await supabase.auth.signOut()
        } catch {}
        isAuthenticated = false
        isEmailVerified = false
        currentUserEmail = ""
        errorMessage = nil
        pendingSignUpPassword = ""
    }

    func signOut() async {
        do {
            try await supabase.auth.signOut(scope: .local)
        } catch {}
        isAuthenticated = false
        isEmailVerified = false
        currentUserEmail = ""
        errorMessage = nil
        pendingSignUpPassword = ""
    }

    func resendConfirmation() async {
        guard !currentUserEmail.isEmpty else { return }
        errorMessage = nil
        do {
            try await supabase.auth.resend(
                email: currentUserEmail,
                type: .signup
            )
        } catch {
            errorMessage = mapAuthError(error)
        }
    }

    /// After user confirms email, try signing in to get a real session
    func checkEmailConfirmed() async -> Bool {
        errorMessage = nil

        // First try: if we have a session, just refresh the user
        do {
            let user = try await supabase.auth.user()
            if user.emailConfirmedAt != nil {
                isEmailVerified = true
                currentUserEmail = user.email ?? currentUserEmail
                return true
            }
        } catch {
            // No session — fall through to sign-in attempt
        }

        // Second try: sign in with stored password
        if !pendingSignUpPassword.isEmpty {
            do {
                let session = try await supabase.auth.signIn(
                    email: currentUserEmail,
                    password: pendingSignUpPassword
                )
                if session.user.emailConfirmedAt != nil {
                    isEmailVerified = true
                    currentUserEmail = session.user.email ?? currentUserEmail
                    pendingSignUpPassword = ""
                    return true
                } else {
                    errorMessage = "Email not yet confirmed. Please check your inbox and tap the confirmation link."
                    return false
                }
            } catch {
                errorMessage = "Email not yet confirmed. Please check your inbox and tap the confirmation link."
                return false
            }
        }

        errorMessage = "Email not yet confirmed. Please check your inbox and tap the confirmation link."
        return false
    }

    private func isValidEmail(_ email: String) -> Bool {
        let pattern = #"^[A-Z0-9a-z._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$"#
        return email.range(of: pattern, options: .regularExpression) != nil
    }

    private func mapAuthError(_ error: Error) -> String {
        let message = error.localizedDescription.lowercased()
        if message.contains("already registered") || message.contains("already been registered") {
            return "An account with this email already exists."
        } else if message.contains("invalid login") || message.contains("invalid credentials") {
            return "Invalid email or password."
        } else if message.contains("email not confirmed") {
            return "Please confirm your email before signing in."
        } else if message.contains("rate limit") || message.contains("too many requests") {
            return "Too many attempts. Please try again later."
        } else if message.contains("network") || message.contains("connection") || message.contains("offline") || message.contains("timed out") {
            return "Network error. Please check your connection."
        } else if message.contains("user not found") {
            return "No account found with this email."
        }
        return "Login failed: \(error.localizedDescription)"
    }
}
