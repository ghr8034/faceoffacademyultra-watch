import SwiftUI

struct InAppBannerView: View {
    let message: InAppMessage
    var onDismiss: () -> Void
    var onAction: () -> Void

    private var typeIcon: String {
        switch message.messageType {
        case "promo": return "tag.fill"
        case "event": return "calendar.badge.clock"
        case "product": return "shippingbox.fill"
        default: return "megaphone.fill"
        }
    }

    private var accentColor: Color {
        switch message.messageType {
        case "promo": return .orange
        case "event": return .cyan
        case "product": return .purple
        default: return FOATheme.gold
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(accentColor.opacity(0.2))
                        .frame(width: 32, height: 32)
                    Image(systemName: typeIcon)
                        .font(.subheadline)
                        .foregroundStyle(accentColor)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(message.title)
                        .font(.subheadline.bold())
                        .foregroundStyle(.white)
                        .lineLimit(1)

                    if !message.targetStates.isEmpty {
                        Text(message.targetStates.prefix(5).joined(separator: ", ") + (message.targetStates.count > 5 ? " +\(message.targetStates.count - 5)" : ""))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                Button {
                    withAnimation(.spring(duration: 0.3)) { onDismiss() }
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                        .frame(width: 28, height: 28)
                        .background(.white.opacity(0.08))
                        .clipShape(Circle())
                }
            }

            Text(message.body)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.85))
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)

            if message.actionUrl != nil {
                Button {
                    onAction()
                } label: {
                    HStack(spacing: 6) {
                        Text("Learn More")
                            .font(.caption.bold())
                        Image(systemName: "arrow.right")
                            .font(.caption2.bold())
                    }
                    .foregroundStyle(.black)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(accentColor)
                    .clipShape(.capsule)
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(FOATheme.cardBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .strokeBorder(accentColor.opacity(0.25), lineWidth: 1)
                )
        )
    }
}
