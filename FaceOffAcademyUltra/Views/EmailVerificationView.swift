import SwiftUI

struct EmailVerificationView: View {
    let authService: AuthService
    var onVerified: () -> Void

    @State private var isChecking: Bool = false
    @State private var resendCooldown: Int = 0
    @State private var showResendSuccess: Bool = false

    var body: some View {
        ZStack {
            FOATheme.background.ignoresSafeArea()

            VStack(spacing: 32) {
                Spacer()

                iconSection

                instructionSection

                if let error = authService.errorMessage {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)
                }

                if showResendSuccess {
                    Text("Confirmation email sent!")
                        .font(.footnote)
                        .foregroundStyle(.green)
                }

                checkButton

                resendSection

                Spacer()

                signOutButton
            }
            .padding()
        }
        .preferredColorScheme(.dark)
    }

    private var iconSection: some View {
        ZStack {
            Circle()
                .fill(FOATheme.gold.opacity(0.15))
                .frame(width: 100, height: 100)

            Image(systemName: "envelope.badge.shield.half.filled")
                .font(.system(size: 40))
                .foregroundStyle(FOATheme.gold)
        }
    }

    private var instructionSection: some View {
        VStack(spacing: 8) {
            Text("Check Your Email")
                .font(.title2.bold())
                .foregroundStyle(.white)

            Text("We sent a confirmation link to")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Text(authService.currentUserEmail)
                .font(.subheadline.bold())
                .foregroundStyle(FOATheme.gold)

            Text("Tap the link in your email, then come back here and tap the button below.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.top, 4)
        }
        .multilineTextAlignment(.center)
    }

    private var checkButton: some View {
        Button {
            Task {
                isChecking = true
                let confirmed = await authService.checkEmailConfirmed()
                isChecking = false
                if confirmed {
                    onVerified()
                }
            }
        } label: {
            HStack(spacing: 8) {
                if isChecking {
                    ProgressView()
                        .tint(.black)
                } else {
                    Text("I've Confirmed My Email")
                        .fontWeight(.semibold)
                    Image(systemName: "checkmark.circle")
                        .font(.subheadline.bold())
                }
            }
            .foregroundStyle(.black)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(FOATheme.gold)
            .clipShape(.capsule)
        }
        .disabled(isChecking)
    }

    private var resendSection: some View {
        Group {
            if resendCooldown > 0 {
                Text("Resend available in \(resendCooldown)s")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                Button {
                    Task {
                        showResendSuccess = false
                        await authService.resendConfirmation()
                        if authService.errorMessage == nil {
                            showResendSuccess = true
                        }
                        startCooldown()
                    }
                } label: {
                    Text("Resend Confirmation Email")
                        .font(.subheadline.bold())
                        .foregroundStyle(FOATheme.gold)
                }
            }
        }
    }

    private var signOutButton: some View {
        Button {
            Task {
                await authService.signOut()
            }
        } label: {
            Text("Use a different email")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(.bottom, 16)
    }

    private func startCooldown() {
        resendCooldown = 30
        Task {
            while resendCooldown > 0 {
                try? await Task.sleep(for: .seconds(1))
                resendCooldown -= 1
            }
        }
    }
}
