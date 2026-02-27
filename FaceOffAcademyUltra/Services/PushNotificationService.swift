import SwiftUI
import UserNotifications
import Supabase

@Observable
class PushNotificationService: NSObject {
    var isRegistered: Bool = false
    var deviceToken: String = ""
    var permissionStatus: UNAuthorizationStatus = .notDetermined
    var errorMessage: String?

    private let baseURL: String = {
        if let url = ProcessInfo.processInfo.environment["EXPO_PUBLIC_RORK_API_BASE_URL"], !url.isEmpty {
            return url
        }
        if let url = Bundle.main.object(forInfoDictionaryKey: "API_BASE_URL") as? String, !url.isEmpty {
            return url
        }
        return ""
    }()

    func requestPermission() async {
        let center = UNUserNotificationCenter.current()
        do {
            let granted = try await center.requestAuthorization(options: [.alert, .badge, .sound])
            if granted {
                await registerForRemoteNotifications()
            }
            await refreshPermissionStatus()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func refreshPermissionStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        permissionStatus = settings.authorizationStatus
    }

    private func registerForRemoteNotifications() async {
        await UIApplication.shared.registerForRemoteNotifications()
    }

    func handleDeviceToken(_ tokenData: Data) {
        let token = tokenData.map { String(format: "%02.2hhx", $0) }.joined()
        deviceToken = token
        isRegistered = true
        UserDefaults.standard.set(token, forKey: "apnsDeviceToken")
    }

    func handleRegistrationError(_ error: Error) {
        errorMessage = "Push registration failed: \(error.localizedDescription)"
        isRegistered = false
    }

    func saveTokenToSupabase(email: String, state: String) async {
        guard !deviceToken.isEmpty, !email.isEmpty else { return }

        let payload = PushDevicePayload(
            device_token: deviceToken,
            user_email: email,
            state: state.uppercased(),
            registered_at: ISO8601DateFormatter().string(from: Date())
        )

        do {
            try await supabase
                .from("push_devices")
                .upsert(payload, onConflict: "device_token")
                .execute()
        } catch {
            errorMessage = "Failed to save push token: \(error.localizedDescription)"
        }
    }

    func registerDeviceWithBackend(email: String, state: String, city: String = "", latitude: Double = 0, longitude: Double = 0) async {
        guard !deviceToken.isEmpty, !state.isEmpty else { return }
        guard !baseURL.isEmpty else { return }

        let url = URL(string: "\(baseURL)/api/trpc/notifications.registerDevice")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        var deviceInfo: [String: Any] = [
            "deviceToken": deviceToken,
            "userEmail": email,
            "state": state.uppercased()
        ]
        if !city.isEmpty {
            deviceInfo["city"] = city
        }
        if latitude != 0 || longitude != 0 {
            deviceInfo["latitude"] = latitude
            deviceInfo["longitude"] = longitude
        }

        let body: [String: Any] = [
            "json": deviceInfo
        ]

        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
            let (_, response) = try await URLSession.shared.data(for: request)
            if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 {
                UserDefaults.standard.set(true, forKey: "deviceRegisteredForPush")
            }
        } catch {
            errorMessage = "Failed to register device: \(error.localizedDescription)"
        }
    }

    func sendNotificationToState(state: String, title: String, body: String, adminKey: String, city: String = "") async -> NotificationSendResult {
        guard !baseURL.isEmpty else {
            return NotificationSendResult(success: false, message: "API URL not configured")
        }

        let url = URL(string: "\(baseURL)/api/trpc/notifications.sendToState")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        var notifPayload: [String: Any] = [
            "state": state.uppercased(),
            "title": title,
            "body": body,
            "adminKey": adminKey
        ]
        if !city.isEmpty {
            notifPayload["city"] = city
        }

        let payload: [String: Any] = [
            "json": notifPayload
        ]

        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: payload)
            let (data, response) = try await URLSession.shared.data(for: request)

            if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 {
                if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let result = json["result"] as? [String: Any],
                   let resultData = result["data"] as? [String: Any],
                   let jsonData = resultData["json"] as? [String: Any] {
                    let sent = jsonData["sent"] as? Int ?? 0
                    let total = jsonData["total"] as? Int ?? 0
                    let message = jsonData["message"] as? String ?? "Sent"
                    return NotificationSendResult(success: true, sent: sent, total: total, message: message)
                }
                return NotificationSendResult(success: true, message: "Notification sent")
            } else {
                return NotificationSendResult(success: false, message: "Server error")
            }
        } catch {
            return NotificationSendResult(success: false, message: error.localizedDescription)
        }
    }

    func sendNotificationToMultipleStates(states: [String], title: String, body: String, adminKey: String) async -> NotificationSendResult {
        guard !baseURL.isEmpty else {
            return NotificationSendResult(success: false, message: "API URL not configured")
        }

        let url = URL(string: "\(baseURL)/api/trpc/notifications.sendToMultipleStates")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let notifPayload: [String: Any] = [
            "states": states.map { $0.uppercased() },
            "title": title,
            "body": body,
            "adminKey": adminKey
        ]

        let payload: [String: Any] = [
            "json": notifPayload
        ]

        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: payload)
            let (data, response) = try await URLSession.shared.data(for: request)

            if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 {
                if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let result = json["result"] as? [String: Any],
                   let resultData = result["data"] as? [String: Any],
                   let jsonData = resultData["json"] as? [String: Any] {
                    let sent = jsonData["sent"] as? Int ?? 0
                    let total = jsonData["total"] as? Int ?? 0
                    let message = jsonData["message"] as? String ?? "Sent"
                    return NotificationSendResult(success: true, sent: sent, total: total, message: message)
                }
                return NotificationSendResult(success: true, message: "Notification sent")
            } else {
                return NotificationSendResult(success: false, message: "Server error")
            }
        } catch {
            return NotificationSendResult(success: false, message: error.localizedDescription)
        }
    }

    func fetchRegisteredStates() async -> [String: Int] {
        guard !baseURL.isEmpty else { return [:] }

        let url = URL(string: "\(baseURL)/api/trpc/notifications.getRegisteredStates")!
        var request = URLRequest(url: url)
        request.httpMethod = "GET"

        do {
            let (data, _) = try await URLSession.shared.data(for: request)
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let result = json["result"] as? [String: Any],
               let resultData = result["data"] as? [String: Any],
               let jsonData = resultData["json"] as? [String: Any],
               let states = jsonData["states"] as? [String: Int] {
                return states
            }
        } catch {}

        return [:]
    }

    func fetchRegisteredCities() async -> [String: [String: Int]] {
        guard !baseURL.isEmpty else { return [:] }

        let url = URL(string: "\(baseURL)/api/trpc/notifications.getRegisteredCities")!
        var request = URLRequest(url: url)
        request.httpMethod = "GET"

        do {
            let (data, _) = try await URLSession.shared.data(for: request)
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let result = json["result"] as? [String: Any],
               let resultData = result["data"] as? [String: Any],
               let jsonData = resultData["json"] as? [String: Any],
               let cities = jsonData["cities"] as? [String: [String: Int]] {
                return cities
            }
        } catch {}

        return [:]
    }
}

nonisolated struct PushDevicePayload: Codable, Sendable {
    let device_token: String
    let user_email: String
    let state: String
    let registered_at: String
}

nonisolated struct NotificationSendResult: Sendable {
    let success: Bool
    var sent: Int = 0
    var total: Int = 0
    var message: String = ""
}
