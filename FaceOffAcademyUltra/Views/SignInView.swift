import SwiftUI

struct SignInView: View {
    let authService: AuthService
    var onSignInComplete: () -> Void
    var onSwitchToSignUp: () -> Void
    var onForgotPassword: () -> Void

    @State private var email: String = ""
    @State private var password: String = ""
    @State private var showPassword: Bool = false

    var body: some View {
        ZStack {
            FOATheme.background.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 32) {
                    Spacer().frame(height: 40)

                    headerSection

                    formSection

                    if let error = authService.errorMessage {
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                    }

                    signInButton

                    forgotPasswordLink

                    signUpLink
                }
                .padding()
            }
        }
        .preferredColorScheme(.dark)
    }

    private var headerSection: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [FOATheme.gold.opacity(0.3), .clear],
                            center: .center,
                            startRadius: 20,
                            endRadius: 80
                        )
                    )
                    .frame(width: 160, height: 160)

                VStack(spacing: 8) {
                    Image(systemName: "figure.lacrosse")
                        .font(.system(size: 56))
                        .foregroundStyle(FOATheme.gold)

                    Text("FOA")
                        .font(.system(size: 24, weight: .black))
                        .foregroundStyle(FOATheme.gold)
                }
            }

            Text("Welcome Back")
                .font(.title.bold())
                .foregroundStyle(.white)

            Text("Sign in to continue your training")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var formSection: some View {
        VStack(spacing: 16) {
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

            HStack(spacing: 12) {
                Image(systemName: "lock.fill")
                    .foregroundStyle(FOATheme.gold)
                    .frame(width: 24)

                Group {
                    if showPassword {
                        TextField("Password", text: $password)
                    } else {
                        SecureField("Password", text: $password)
                    }
                }
                .foregroundStyle(.white)
                .textContentType(.password)

                Button {
                    showPassword.toggle()
                } label: {
                    Image(systemName: showPassword ? "eye.slash.fill" : "eye.fill")
                        .foregroundStyle(.secondary)
                }
            }
            .padding(16)
            .background(FOATheme.cardBackground)
            .clipShape(.rect(cornerRadius: 12))
        }
    }

    private var signInButton: some View {
        Button {
            performSignIn()
        } label: {
            HStack(spacing: 8) {
                if authService.isLoading {
                    ProgressView()
                        .tint(.black)
                } else {
                    Text("Sign In")
                        .fontWeight(.semibold)
                    Image(systemName: "arrow.right")
                        .font(.subheadline.bold())
                }
            }
            .foregroundStyle(.black)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(FOATheme.gold)
            .clipShape(.capsule)
        }
        .disabled(authService.isLoading)
    }

    private var forgotPasswordLink: some View {
        Button {
            authService.errorMessage = nil
            onForgotPassword()
        } label: {
            Text("Forgot Password?")
                .font(.subheadline)
                .foregroundStyle(FOATheme.gold)
        }
    }

    private var signUpLink: some View {
        HStack(spacing: 4) {
            Text("Don't have an account?")
                .foregroundStyle(.secondary)
            Button("Sign Up") {
                onSwitchToSignUp()
            }
            .foregroundStyle(FOATheme.gold)
            .fontWeight(.semibold)
        }
        .font(.subheadline)
    }

    private func performSignIn() {
        authService.errorMessage = nil
        Task {
            if await authService.signIn(email: email, password: password) {
                onSignInComplete()
            }
        }
    }
}
