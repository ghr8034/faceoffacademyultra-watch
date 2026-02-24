import SwiftUI
import PhotosUI

nonisolated enum ShareError: LocalizedError, Identifiable {
    case renderFailed
    case instagramNotInstalled
    case instagramDataFailed
    case photoLoadFailed
    case noPresenter

    nonisolated var id: String { errorDescription ?? "unknown" }

    var errorDescription: String? {
        switch self {
        case .renderFailed:
            return "Unable to create stats card image. Please try again."
        case .instagramNotInstalled:
            return "Instagram is not installed on this device."
        case .instagramDataFailed:
            return "Failed to prepare image for Instagram. Please try sharing instead."
        case .photoLoadFailed:
            return "Some photos couldn't be loaded. Please try selecting them again."
        case .noPresenter:
            return "Unable to open share sheet. Please try again."
        }
    }
}

@MainActor
struct StatsShareService {

    static func renderSeasonCard(season: Season, playerName: String, photos: [UIImage] = []) throws -> UIImage {
        let view = StatsShareCardView(season: season, playerName: playerName, photos: photos)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 3
        guard let image = renderer.uiImage else { throw ShareError.renderFailed }
        return image
    }

    static func renderGameCard(game: GameLog, gameNumber: Int, seasonYear: Int, playerName: String, photos: [UIImage] = []) throws -> UIImage {
        let view = GameShareCardView(game: game, gameNumber: gameNumber, seasonYear: seasonYear, playerName: playerName, photos: photos)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 3
        guard let image = renderer.uiImage else { throw ShareError.renderFailed }
        return image
    }

    static var canShareToInstagramStories: Bool {
        guard let url = URL(string: "instagram-stories://share") else { return false }
        return UIApplication.shared.canOpenURL(url)
    }

    static func shareToInstagramStories(image: UIImage) throws {
        guard let url = URL(string: "instagram-stories://share?source_application=\(Bundle.main.bundleIdentifier ?? "")") else {
            throw ShareError.instagramNotInstalled
        }
        guard UIApplication.shared.canOpenURL(url) else {
            throw ShareError.instagramNotInstalled
        }
        guard let imageData = image.pngData() else {
            throw ShareError.instagramDataFailed
        }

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

    static func shareImage(_ image: UIImage) throws {
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let window = windowScene.windows.first,
              let rootVC = window.rootViewController else {
            throw ShareError.noPresenter
        }

        var presenter = rootVC
        while let presented = presenter.presentedViewController {
            presenter = presented
        }

        let activityVC = UIActivityViewController(activityItems: [image], applicationActivities: nil)
        activityVC.popoverPresentationController?.sourceView = presenter.view
        activityVC.popoverPresentationController?.sourceRect = CGRect(x: presenter.view.bounds.midX, y: presenter.view.bounds.midY, width: 0, height: 0)
        presenter.present(activityVC, animated: true)
    }

    static func loadPhotos(from items: [PhotosPickerItem]) async -> (images: [UIImage], hadErrors: Bool) {
        var images: [UIImage] = []
        var hadErrors = false
        for item in items {
            do {
                if let data = try await item.loadTransferable(type: Data.self),
                   let uiImage = UIImage(data: data) {
                    images.append(uiImage)
                } else {
                    hadErrors = true
                }
            } catch {
                hadErrors = true
            }
        }
        return (images, hadErrors)
    }
}
