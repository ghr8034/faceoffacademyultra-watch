import SwiftUI

struct RootView: View {
    let authService: AuthService
    let storageService: StorageService
    let pushService: PushNotificationService
    let supabaseService: SupabaseService
    let watchService: WatchConnectivityService
    @State private var showSignUp: Bool = true
    @State private var isRestoringSession: Bool = true

    var body: some View {
        Group {
            if isRestoringSession {
                ZStack {
                    FOATheme.background.ignoresSafeArea()
                    VStack(spacing: 16) {
                        Image(systemName: "figure.lacrosse")
                            .font(.system(size: 56))
                            .foregroundStyle(FOATheme.gold)
                        ProgressView()
                            .tint(FOATheme.gold)
                    }
                }
            } else if authService.isAuthenticated && authService.isEmailVerified {
                MainTabView(authService: authService, storageService: storageService, pushService: pushService, supabaseService: supabaseService, watchService: watchService)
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
                    supabaseService: supabaseService,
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
        .task {
            await authService.restoreSession()
            isRestoringSession = false
        }
    }
}
