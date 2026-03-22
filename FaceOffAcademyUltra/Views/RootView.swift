import SwiftUI

struct RootView: View {
    let authService: AuthService
    let storageService: StorageService
    let pushService: PushNotificationService
    let supabaseService: SupabaseService
    let inAppMessageService: InAppMessageService
    @State private var showSignUp: Bool = true
    @State private var showForgotPassword: Bool = false
    @State private var wasAuthenticated: Bool = false
    @State private var hasSeenPushOptIn: Bool = UserDefaults.standard.bool(forKey: "hasSeenPushOptIn")

    var body: some View {
        Group {
            if authService.isAuthenticated {
                if authService.isEmailVerified {
                    MainTabView(authService: authService, storageService: storageService, pushService: pushService, supabaseService: supabaseService, inAppMessageService: inAppMessageService)
                } else {
                    EmailVerificationView(authService: authService) {
                        withAnimation(.spring(duration: 0.5)) {}
                    }
                }
            } else if showForgotPassword {
                ForgotPasswordView(authService: authService) {
                    withAnimation(.spring(duration: 0.4)) {
                        showForgotPassword = false
                    }
                }
            } else if showSignUp {
                SignUpView(authService: authService, storageService: storageService, supabaseService: supabaseService) {
                    withAnimation(.spring(duration: 0.5)) {}
                } onSwitchToSignIn: {
                    withAnimation(.spring(duration: 0.4)) {
                        showSignUp = false
                    }
                }
            } else {
                SignInView(authService: authService) {
                    withAnimation(.spring(duration: 0.5)) {}
                } onSwitchToSignUp: {
                    withAnimation(.spring(duration: 0.4)) {
                        showSignUp = true
                    }
                } onForgotPassword: {
                    withAnimation(.spring(duration: 0.4)) {
                        showForgotPassword = true
                    }
                }
            }
        }
    }
}
