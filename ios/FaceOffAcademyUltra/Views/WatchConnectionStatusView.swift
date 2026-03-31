import SwiftUI

struct WatchConnectionStatusView: View {
    let watchService: WatchConnectivityService
    @State private var pulse: Bool = false

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "applewatch")
                .font(.system(size: 14))
                .foregroundStyle(statusColor)

            Circle()
                .fill(statusColor)
                .frame(width: 8, height: 8)
                .scaleEffect(watchService.isWatchReachable && pulse ? 1.3 : 1.0)
                .animation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true), value: pulse)

            Text(statusText)
                .font(.caption2)
                .foregroundStyle(statusColor)
        }
        .onAppear { pulse = true }
    }

    private var statusColor: Color {
        if watchService.isWatchReachable { return .green }
        if watchService.isPaired { return .orange }
        return .gray
    }

    private var statusText: String {
        if watchService.isWatchReachable { return "Connected" }
        if watchService.isPaired { return "Paired" }
        return "Not Connected"
    }
}
