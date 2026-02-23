import SwiftUI

struct RootView: View {
    let authService: AuthService
    let storageService: StorageService
    let pushService: PushNotificationService
    let supabaseService: SupabaseService
    @State private var showSignUp: Bool = true

    // DEV_BYPASS: Set to true to skip login during development
    private let devBypassAuth: Bool = true

    var body: some View {
        Group {
            if devBypassAuth || (authService.isAuthenticated && authService.isEmailVerified) {
                HomeView(authService: authService, storageService: storageService, pushService: pushService, supabaseService: supabaseService)
                    .transition(.opacity)
            } else if authService.isAuthenticated && !authService.isEmailVerified {
                EmailVerificationView(authService: authService) {
                    withAnimation(.easeInOut(duration: 0.4)) {}
                }
                .transition(.opacity)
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
                    }
                )
                .transition(.move(edge: .leading).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.4), value: authService.isAuthenticated)
        .animation(.easeInOut(duration: 0.4), value: authService.isEmailVerified)
    }
}
