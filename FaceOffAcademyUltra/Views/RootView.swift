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
        MainTabView(authService: authService, storageService: storageService, pushService: pushService, supabaseService: supabaseService, inAppMessageService: inAppMessageService)
    }
}
