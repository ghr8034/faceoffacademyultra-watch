import SwiftUI

struct CameraRecordView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                FOATheme.background.ignoresSafeArea()
                CameraUnavailablePlaceholder()
            }
            .preferredColorScheme(.dark)
            .navigationTitle("Record")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(FOATheme.gold)
                }
            }
        }
    }
}

struct CameraUnavailablePlaceholder: View {
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "video.fill")
                .font(.system(size: 56))
                .foregroundStyle(FOATheme.gold.opacity(0.6))

            Text("Camera Preview")
                .font(.title2.bold())
                .foregroundStyle(.white)

            Text("Install this app on your device\nvia the Rork App to use the camera.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            VStack(spacing: 8) {
                featureRow(icon: "video.fill", text: "Record your faceoffs")
                featureRow(icon: "arrow.triangle.2.circlepath", text: "Switch front/back camera")
                featureRow(icon: "square.and.arrow.up", text: "Share with coaches")
                featureRow(icon: "note.text", text: "Add notes for review")
            }
            .padding(.top, 12)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func featureRow(icon: String, text: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(FOATheme.gold)
                .frame(width: 24)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.7))
            Spacer()
        }
        .padding(.horizontal, 40)
    }
}
