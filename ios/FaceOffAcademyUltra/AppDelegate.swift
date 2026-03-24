import UIKit
import UserNotifications

class AppDelegate: NSObject, UIApplicationDelegate {
    var pushService: PushNotificationService?

    nonisolated func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        Task { @MainActor in
            pushService?.handleDeviceToken(deviceToken)
        }
    }

    nonisolated func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        Task { @MainActor in
            pushService?.handleRegistrationError(error)
        }
    }
}
