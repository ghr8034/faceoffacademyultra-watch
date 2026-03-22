import Foundation
import Supabase

nonisolated(unsafe) let supabase: SupabaseClient = {
    let url = ProcessInfo.processInfo.environment["EXPO_PUBLIC_SUPABASE_URL"]
        ?? Bundle.main.object(forInfoDictionaryKey: "SUPABASE_URL") as? String
        ?? ""
    let key = ProcessInfo.processInfo.environment["EXPO_PUBLIC_SUPABASE_ANON_KEY"]
        ?? Bundle.main.object(forInfoDictionaryKey: "SUPABASE_ANON_KEY") as? String
        ?? ""
    return SupabaseClient(
        supabaseURL: URL(string: url) ?? URL(string: "https://placeholder.supabase.co")!,
        supabaseKey: key
    )
}()
