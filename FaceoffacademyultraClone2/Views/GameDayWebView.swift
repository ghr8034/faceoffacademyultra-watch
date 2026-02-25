import SwiftUI
import WebKit

struct GameDayWebView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                FOATheme.background.ignoresSafeArea()
                WebView(url: URL(string: "https://www.insidelacrosse.com/ncaa/m/1/2026/scores")!)
            }
            .preferredColorScheme(.dark)
            .navigationTitle("Game Day")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(FOATheme.gold)
                }
            }
        }
    }
}
