import Foundation
import Supabase

nonisolated(unsafe) let supabase: SupabaseClient = {
    let url = "https://cirabyufdwmrghuqzezi.supabase.co"
    let key = ProcessInfo.processInfo.environment["EXPO_PUBLIC_SUPABASE_ANON_KEY"]
        ?? Bundle.main.object(forInfoDictionaryKey: "SUPABASE_ANON_KEY") as? String
        ?? ""
    return SupabaseClient(
        supabaseURL: URL(string: url)!,
        supabaseKey: key
    )
}()
