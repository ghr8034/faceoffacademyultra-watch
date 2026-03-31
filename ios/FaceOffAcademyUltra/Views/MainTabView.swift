import SwiftUI

struct MainTabView: View {
    let authService: AuthService
    let storageService: StorageService
    let pushService: PushNotificationService
    let supabaseService: SupabaseService
    let watchService: WatchConnectivityService
    @State private var selectedTab: Tab = .home
    @State private var audioService = AudioService()
    @State private var showOnboardingProfile: Bool = false

    nonisolated enum Tab: Hashable, Sendable {
        case home, gameDay, leaderboard, profile
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            SwiftUI.Tab("Home", systemImage: "house.fill", value: Tab.home) {
                HomeView(
                    authService: authService,
                    storageService: storageService,
                    pushService: pushService,
                    supabaseService: supabaseService,
                    audioService: audioService,
                    watchService: watchService
                )
            }

            SwiftUI.Tab("Game Day", systemImage: "sportscourt.fill", value: Tab.gameDay) {
                GameDayView()
            }

            SwiftUI.Tab("Leaderboard", systemImage: "trophy.fill", value: Tab.leaderboard) {
                LeaderboardView(supabaseService: supabaseService)
            }

            SwiftUI.Tab("Profile", systemImage: "person.crop.circle.fill", value: Tab.profile) {
                ProfileView(
                    storageService: storageService,
                    authService: authService,
                    pushService: pushService,
                    supabaseService: supabaseService,
                    selectedTab: $selectedTab
                )
            }
        }
        .tint(FOATheme.gold)
        .preferredColorScheme(.dark)
        .sensoryFeedback(.selection, trigger: selectedTab)
        .onAppear {
            showOnboardingProfile = !storageService.profile.isProfileComplete
        }
        .fullScreenCover(isPresented: $showOnboardingProfile) {
            OnboardingProfileView(
                storageService: storageService,
                authService: authService,
                pushService: pushService,
                supabaseService: supabaseService,
                onComplete: {
                    showOnboardingProfile = false
                }
            )
        }
        .task {
            await pushService.requestPermission()
            let profile = storageService.profile
            let state = profile.state
            if !state.isEmpty {
                await pushService.registerDeviceWithBackend(
                    email: authService.currentUserEmail,
                    state: state
                )
            }
            // Sync local profile to Supabase (debounced: max once per 15 min).
            // Runs after email confirmation so session is fully authenticated.
            let lastSync = UserDefaults.standard.double(forKey: "lastProfileSyncTime")
            let now = Date().timeIntervalSince1970
            if !authService.currentUserEmail.isEmpty && (now - lastSync > 900) {
                await supabaseService.syncPlayerProfile(
                    email: authService.currentUserEmail,
                    profile: profile
                )
                UserDefaults.standard.set(now, forKey: "lastProfileSyncTime")
            }
        }
    }
}
