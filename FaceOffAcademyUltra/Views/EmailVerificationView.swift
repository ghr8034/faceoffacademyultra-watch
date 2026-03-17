import SwiftUI

struct EmailVerificationView: View {
    let authService: AuthService
    var onVerified: () -> Void

    @State private var isChecking: Bool = false
    @State private var isResending: Bool = false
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

                verifyButton

                resendSection

                Spacer()

                signOutButton
            }
            .padding()
        }
        .preferredColorScheme(.dark)
        .onAppear {
            startCooldown()
        }
    }

    private var iconSection: some View {
        ZStack {
            Circle()
                .fill(FOATheme.gold.opacity(0.15))
                .frame(width: 120, height: 120)

            Image(systemName: "envelope.badge.shield.half.filled")
                .font(.system(size: 48))
                .foregroundStyle(FOATheme.gold)
        }
    }

    private var instructionSection: some View {
        VStack(spacing: 12) {
            Text("Check Your Email")
                .font(.title2.bold())
                .foregroundStyle(.white)

            Text("We sent a verification link to")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Text(authService.currentUserEmail)
                .font(.subheadline.bold())
                .foregroundStyle(FOATheme.gold)

            Text("Tap the link in the email to verify your account, then come back and tap the button below.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 20)
                .padding(.top, 4)

            if showResendSuccess {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    Text("Verification email resent!")
                        .foregroundStyle(.green)
                }
                .font(.footnote.bold())
                .transition(.opacity)
            }
        }
        .multilineTextAlignment(.center)
    }

    private var verifyButton: some View {
        Button {
            checkVerification()
        } label: {
            HStack(spacing: 8) {
                if isChecking {
                    ProgressView()
                        .tint(.black)
                } else {
                    Text("I've Verified My Email")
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
                Text("Resend email in \(resendCooldown)s")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                Button {
                    resendEmail()
                } label: {
                    HStack(spacing: 6) {
                        if isResending {
                            ProgressView()
                                .tint(FOATheme.gold)
                        }
                        Text("Resend Verification Email")
                            .font(.subheadline.bold())
                            .foregroundStyle(FOATheme.gold)
                    }
                }
                .disabled(isResending)
            }
        }
    }

    private var signOutButton: some View {
        Button {
            authService.signOut()
        } label: {
            Text("Use a different email")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(.bottom, 16)
    }

    private func checkVerification() {
        isChecking = true
        authService.errorMessage = nil
        Task {
            let verified = await authService.checkEmailVerification()
            isChecking = false
            if verified {
                onVerified()
            } else {
                authService.errorMessage = "Email not yet verified. Please check your inbox and tap the verification link."
            }
        }
    }

    private func resendEmail() {
        isResending = true
        showResendSuccess = false
        Task {
            let success = await authService.resendVerificationEmail()
            isResending = false
            if success {
                withAnimation {
                    showResendSuccess = true
                }
                startCooldown()
                try? await Task.sleep(for: .seconds(3))
                withAnimation {
                    showResendSuccess = false
                }
            }
        }
    }

    private func startCooldown() {
        resendCooldown = 60
        Task {
            while resendCooldown > 0 {
                try? await Task.sleep(for: .seconds(1))
                resendCooldown -= 1
            }
        }
    }
}
