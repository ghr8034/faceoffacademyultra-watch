import SwiftUI

@main
struct FaceOffAcademyCloneApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var authService = AuthService()
    @State private var storageService = StorageService()
    @State private var pushService = PushNotificationService()
    @State private var supabaseService = SupabaseService()
    var body: some Scene {
        WindowGroup {
            RootView(authService: authService, storageService: storageService, pushService: pushService, supabaseService: supabaseService)
                .onAppear {
                    appDelegate.pushService = pushService
                }
                .task {
                    await pushService.refreshPermissionStatus()
                }
        }
    }
}
