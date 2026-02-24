import SwiftUI

@MainActor
struct StatsShareService {

    static func renderSeasonCard(season: Season, playerName: String, photos: [UIImage] = []) -> UIImage? {
        let view = StatsShareCardView(season: season, playerName: playerName, photos: photos)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 3
        return renderer.uiImage
    }

    static func renderGameCard(game: GameLog, gameNumber: Int, seasonYear: Int, playerName: String, photos: [UIImage] = []) -> UIImage? {
        let view = GameShareCardView(game: game, gameNumber: gameNumber, seasonYear: seasonYear, playerName: playerName, photos: photos)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 3
        return renderer.uiImage
    }

    static var canShareToInstagramStories: Bool {
        guard let url = URL(string: "instagram-stories://share") else { return false }
        return UIApplication.shared.canOpenURL(url)
    }

    static func shareToInstagramStories(image: UIImage) {
        guard let url = URL(string: "instagram-stories://share?source_application=\(Bundle.main.bundleIdentifier ?? "")") else { return }
        guard UIApplication.shared.canOpenURL(url) else { return }
        guard let imageData = image.pngData() else { return }

        let pasteboardItems: [String: Any] = [
            "com.instagram.sharedSticker.backgroundImage": imageData,
            "com.instagram.sharedSticker.backgroundTopColor": "#141416",
            "com.instagram.sharedSticker.backgroundBottomColor": "#141416"
        ]

        UIPasteboard.general.setItems([pasteboardItems], options: [
            .expirationDate: Date().addingTimeInterval(300)
        ])

        UIApplication.shared.open(url)
    }

    static func shareImage(_ image: UIImage) {
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let window = windowScene.windows.first,
              let rootVC = window.rootViewController else { return }

        var presenter = rootVC
        while let presented = presenter.presentedViewController {
            presenter = presented
        }

        let activityVC = UIActivityViewController(activityItems: [image], applicationActivities: nil)
        activityVC.popoverPresentationController?.sourceView = presenter.view
        activityVC.popoverPresentationController?.sourceRect = CGRect(x: presenter.view.bounds.midX, y: presenter.view.bounds.midY, width: 0, height: 0)
        presenter.present(activityVC, animated: true)
    }
}
