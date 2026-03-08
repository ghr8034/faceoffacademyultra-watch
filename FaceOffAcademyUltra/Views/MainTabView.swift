import SwiftUI

struct MainTabView: View {
    let authService: AuthService
    let storageService: StorageService
    let pushService: PushNotificationService
    let supabaseService: SupabaseService
    let inAppMessageService: InAppMessageService
    @State private var selectedTab: Tab = .home
    @State private var audioService = AudioService()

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
                    inAppMessageService: inAppMessageService
                )
            }

            SwiftUI.Tab("Game Day", systemImage: "sportscourt.fill", value: Tab.gameDay) {
                GameDayView(pushService: pushService)
            }

            SwiftUI.Tab("Leaderboard", systemImage: "trophy.fill", value: Tab.leaderboard) {
                LeaderboardView(supabaseService: supabaseService)
            }

            SwiftUI.Tab("Profile", systemImage: "person.crop.circle.fill", value: Tab.profile) {
                ProfileView(
                    storageService: storageService,
                    authService: authService,
                    pushService: pushService,
                    supabaseService: supabaseService
                )
            }
        }
        .tint(FOATheme.gold)
        .preferredColorScheme(.dark)
        .sensoryFeedback(.selection, trigger: selectedTab)
        .task {
            await pushService.requestPermission()
            let state = storageService.profile.state
            if !state.isEmpty {
                await pushService.registerDeviceWithBackend(
                    email: authService.currentUserEmail,
                    state: state
                )
            }
        }
    }
}
