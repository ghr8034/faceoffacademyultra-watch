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
            if authService.isAuthenticated && authService.isEmailVerified && hasSeenPushOptIn {
                MainTabView(authService: authService, storageService: storageService, pushService: pushService, supabaseService: supabaseService, inAppMessageService: inAppMessageService)
                    .transition(.opacity)
            } else if authService.isAuthenticated && authService.isEmailVerified && !hasSeenPushOptIn {
                PushNotificationOptInView(pushService: pushService, userEmail: authService.currentUserEmail, userState: storageService.profile.state) {
                    withAnimation(.easeInOut(duration: 0.4)) {
                        hasSeenPushOptIn = true
                    }
                }
                .transition(.opacity)
            } else if authService.isAuthenticated && !authService.isEmailVerified {
                EmailVerificationView(authService: authService) {
                    withAnimation(.easeInOut(duration: 0.4)) {}
                }
                .transition(.opacity)
            } else if showForgotPassword {
                ForgotPasswordView(authService: authService) {
                    withAnimation(.spring(duration: 0.4)) {
                        showForgotPassword = false
                    }
                }
                .transition(.move(edge: .trailing).combined(with: .opacity))
            } else if showSignUp {
                SignUpView(
                    authService: authService,
                    storageService: storageService,
                    onSignUpComplete: {
                        withAnimation(.easeInOut(duration: 0.4)) {}
                    },
                    onSwitchToSignIn: {
                        withAnimation(.spring(duration: 0.4)) {
                            showSignUp = false
                        }
                    }
                )
                .transition(.move(edge: .trailing).combined(with: .opacity))
            } else {
                SignInView(
                    authService: authService,
                    onSignInComplete: {
                        withAnimation(.easeInOut(duration: 0.4)) {}
                    },
                    onSwitchToSignUp: {
                        withAnimation(.spring(duration: 0.4)) {
                            showSignUp = true
                        }
                    },
                    onForgotPassword: {
                        withAnimation(.spring(duration: 0.4)) {
                            showForgotPassword = true
                        }
                    }
                )
                .transition(.move(edge: .leading).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.4), value: authService.isAuthenticated)
        .animation(.easeInOut(duration: 0.4), value: authService.isEmailVerified)
        .animation(.easeInOut(duration: 0.4), value: showForgotPassword)
        .onChange(of: authService.isAuthenticated) { oldValue, newValue in
            if oldValue && !newValue {
                showSignUp = false
                showForgotPassword = false
            }
        }
        .onAppear {
            wasAuthenticated = authService.isAuthenticated
        }
    }
}
