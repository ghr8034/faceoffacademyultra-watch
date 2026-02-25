import Foundation
import Supabase

nonisolated(unsafe) let supabase: SupabaseClient = {
    let url = "https://cirabyufdwmrghuqzezi.supabase.co"
    let key = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImNpcmFieXVmZHdtcmdodXF6ZXppIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzE4NTc1NDIsImV4cCI6MjA4NzQzMzU0Mn0.3K-uld2CD9zY1mQ_RgjjWolbx4uEzW4ebTqDGFmzvsc"
    return SupabaseClient(
        supabaseURL: URL(string: url)!,
        supabaseKey: key
    )
}()
