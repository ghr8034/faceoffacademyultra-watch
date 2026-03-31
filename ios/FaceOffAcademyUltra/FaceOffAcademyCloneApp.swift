import SwiftUI

@main
struct FaceOffAcademyCloneApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var authService: AuthService = AuthService()
    @State private var storageService: StorageService = StorageService()
    @State private var pushService: PushNotificationService = PushNotificationService()
    @State private var supabaseService: SupabaseService = SupabaseService()
    @State private var watchService: WatchConnectivityService = WatchConnectivityService()

    var body: some Scene {
        WindowGroup {
            RootView(authService: authService, storageService: storageService, pushService: pushService, supabaseService: supabaseService, watchService: watchService)
                .onAppear {
                    appDelegate.pushService = pushService
                    watchService.activate()
                }
                .task {
                    await pushService.refreshPermissionStatus()
                }
        }
    }
}
