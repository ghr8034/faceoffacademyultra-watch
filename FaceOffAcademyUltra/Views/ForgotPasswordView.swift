import SwiftUI

struct ForgotPasswordView: View {
    let authService: AuthService
    var onBack: () -> Void

    @State private var email: String = ""

    var body: some View {
        ZStack {
            FOATheme.background.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 32) {
                    Spacer().frame(height: 60)

                    iconSection

                    if authService.passwordResetSent {
                        successSection
                    } else {
                        formSection
                    }

                    if let error = authService.errorMessage {
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                    }

                    if authService.passwordResetSent {
                        backToSignInButton
                    } else {
                        resetButton
                    }

                    backLink
                }
                .padding()
            }
        }
        .preferredColorScheme(.dark)
    }

    private var iconSection: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(FOATheme.gold.opacity(0.15))
                    .frame(width: 120, height: 120)

                Image(systemName: authService.passwordResetSent ? "envelope.open.fill" : "lock.rotation")
                    .font(.system(size: 48))
                    .foregroundStyle(FOATheme.gold)
            }

            Text(authService.passwordResetSent ? "Check Your Email" : "Reset Password")
                .font(.title.bold())
                .foregroundStyle(.white)
        }
    }

    private var formSection: some View {
        VStack(spacing: 12) {
            Text("Enter the email address associated with your account and we'll send you a link to reset your password.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 8)

            HStack(spacing: 12) {
                Image(systemName: "envelope.fill")
                    .foregroundStyle(FOATheme.gold)
                    .frame(width: 24)

                TextField("Email Address", text: $email)
                    .foregroundStyle(.white)
                    .textContentType(.emailAddress)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            .padding(16)
            .background(FOATheme.cardBackground)
            .clipShape(.rect(cornerRadius: 12))
        }
    }

    private var successSection: some View {
        VStack(spacing: 12) {
            Text("We've sent a password reset link to:")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Text(email)
                .font(.subheadline.bold())
                .foregroundStyle(FOATheme.gold)

            Text("Check your inbox and follow the link to set a new password. Then come back here to sign in.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 8)
        }
    }

    private var resetButton: some View {
        Button {
            sendReset()
        } label: {
            HStack(spacing: 8) {
                if authService.isLoading {
                    ProgressView()
                        .tint(.black)
                } else {
                    Text("Send Reset Link")
                        .fontWeight(.semibold)
                    Image(systemName: "paperplane.fill")
                        .font(.subheadline.bold())
                }
            }
            .foregroundStyle(.black)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(email.isEmpty ? FOATheme.gold.opacity(0.4) : FOATheme.gold)
            .clipShape(.capsule)
        }
        .disabled(email.isEmpty || authService.isLoading)
    }

    private var backToSignInButton: some View {
        Button {
            authService.passwordResetSent = false
            authService.showForgotPassword = false
            onBack()
        } label: {
            HStack(spacing: 8) {
                Text("Back to Sign In")
                    .fontWeight(.semibold)
                Image(systemName: "arrow.right")
                    .font(.subheadline.bold())
            }
            .foregroundStyle(.black)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(FOATheme.gold)
            .clipShape(.capsule)
        }
    }

    private var backLink: some View {
        Button {
            authService.passwordResetSent = false
            authService.errorMessage = nil
            onBack()
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "arrow.left")
                    .font(.subheadline)
                Text("Back to Sign In")
                    .font(.subheadline)
            }
            .foregroundStyle(.secondary)
        }
    }

    private func sendReset() {
        Task {
            await authService.resetPassword(email: email)
        }
    }
}
