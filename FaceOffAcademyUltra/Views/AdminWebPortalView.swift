import SwiftUI
import WebKit

struct AdminWebPortalView: View {
    @State private var isLoading: Bool = true

    private var adminURL: URL? {
        if let url = Bundle.main.object(forInfoDictionaryKey: "API_BASE_URL") as? String, !url.isEmpty {
            return URL(string: "\(url)/api/admin")
        }
        return nil
    }

    var body: some View {
        ZStack {
            if let url = adminURL {
                AdminPortalWebView(url: url, isLoading: $isLoading)
                    .ignoresSafeArea(edges: .bottom)

                if isLoading {
                    VStack(spacing: 16) {
                        ProgressView()
                            .tint(FOATheme.gold)
                            .scaleEffect(1.2)
                        Text("Loading Admin Portal...")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            } else {
                VStack(spacing: 16) {
                    Image(systemName: "globe.badge.chevron.backward")
                        .font(.system(size: 48))
                        .foregroundStyle(.secondary)
                    Text("Admin Portal Unavailable")
                        .font(.title3.bold())
                        .foregroundStyle(.white)
                    Text("The backend URL is not configured. Please check your project settings.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                }
            }
        }
    }
}

struct AdminPortalWebView: UIViewRepresentable {
    let url: URL
    @Binding var isLoading: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> WKWebView {
        let webView = WKWebView()
        webView.navigationDelegate = context.coordinator
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear
        webView.load(URLRequest(url: url))
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    class Coordinator: NSObject, WKNavigationDelegate {
        let parent: AdminPortalWebView

        init(parent: AdminPortalWebView) {
            self.parent = parent
        }

        nonisolated func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            Task { @MainActor in
                parent.isLoading = false
            }
        }

        nonisolated func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            Task { @MainActor in
                parent.isLoading = false
            }
        }
    }
}
