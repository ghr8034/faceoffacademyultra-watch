import SwiftUI
import WebKit

struct FOAPlusWebView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                FOATheme.background.ignoresSafeArea()
                WebView(url: URL(string: "https://www.foaplus.com")!)
            }
            .preferredColorScheme(.dark)
            .navigationTitle("FOA+")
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
