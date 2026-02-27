import Foundation
import Supabase

@Observable
@MainActor
class InAppMessageService {
    var messages: [InAppMessage] = []
    var activeMessagesForUser: [InAppMessage] = []
    var isLoading: Bool = false
    var errorMessage: String?

    private let dismissedKey = "dismissedInAppMessages"

    private var dismissedMessageIds: Set<String> {
        get { Set(UserDefaults.standard.stringArray(forKey: dismissedKey) ?? []) }
        set { UserDefaults.standard.set(Array(newValue), forKey: dismissedKey) }
    }

    func fetchMessagesForUser(state: String) async {
        do {
            let allMessages: [InAppMessage] = try await supabase
                .from("in_app_messages")
                .select()
                .eq("active", value: true)
                .order("created_at", ascending: false)
                .execute()
                .value

            let now = ISO8601DateFormatter().date(from: ISO8601DateFormatter().string(from: Date())) ?? Date()
            let dismissed = dismissedMessageIds
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

            let fallbackFormatter = ISO8601DateFormatter()

            activeMessagesForUser = allMessages.filter { msg in
                if dismissed.contains(msg.id) { return false }

                if let expiresStr = msg.expiresAt, !expiresStr.isEmpty {
                    if let expires = formatter.date(from: expiresStr) ?? fallbackFormatter.date(from: expiresStr) {
                        if expires < now { return false }
                    }
                }

                guard let states = msg.targetStates, !states.isEmpty else { return true }

                let upperState = state.uppercased().trimmingCharacters(in: .whitespaces)
                return states.contains(where: { $0.uppercased() == upperState })
            }
        } catch {
            errorMessage = "Failed to load messages: \(error.localizedDescription)"
        }
    }

    func dismissMessage(_ id: String) {
        var dismissed = dismissedMessageIds
        dismissed.insert(id)
        dismissedMessageIds = dismissed
        activeMessagesForUser.removeAll { $0.id == id }
    }

    func fetchAllMessages() async {
        isLoading = true
        defer { isLoading = false }
        do {
            messages = try await supabase
                .from("in_app_messages")
                .select()
                .order("created_at", ascending: false)
                .execute()
                .value
        } catch {
            errorMessage = "Failed to load messages: \(error.localizedDescription)"
        }
    }

    func createMessage(title: String, body: String, targetStates: [String], messageType: String, actionUrl: String?, expiresAt: Date?) async -> Bool {
        do {
            let payload = InAppMessageInsert(
                title: title,
                body: body,
                targetStates: targetStates.isEmpty ? nil : targetStates,
                messageType: messageType,
                actionUrl: actionUrl?.isEmpty == true ? nil : actionUrl,
                isActive: true,
                expiresAt: expiresAt.map { ISO8601DateFormatter().string(from: $0) }
            )
            try await supabase
                .from("in_app_messages")
                .insert(payload)
                .execute()
            await fetchAllMessages()
            return true
        } catch {
            errorMessage = "Failed to create message: \(error.localizedDescription)"
            return false
        }
    }

    func toggleMessage(id: String, isActive: Bool) async {
        do {
            try await supabase
                .from("in_app_messages")
                .update(["active": isActive])
                .eq("id", value: id)
                .execute()
            await fetchAllMessages()
        } catch {
            errorMessage = "Failed to update message: \(error.localizedDescription)"
        }
    }

    func deleteMessage(id: String) async {
        do {
            try await supabase
                .from("in_app_messages")
                .delete()
                .eq("id", value: id)
                .execute()
            await fetchAllMessages()
        } catch {
            errorMessage = "Failed to delete message: \(error.localizedDescription)"
        }
    }
}
