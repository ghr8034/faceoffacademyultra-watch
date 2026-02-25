import SwiftUI

struct EmailVerificationView: View {
    let authService: AuthService
    var onVerified: () -> Void

    @State private var codeDigits: [String] = Array(repeating: "", count: 6)
    @FocusState private var focusedIndex: Int?
    @State private var isResending: Bool = false
    @State private var resendCooldown: Int = 0

    private var enteredCode: String {
        codeDigits.joined()
    }

    var body: some View {
        ZStack {
            FOATheme.background.ignoresSafeArea()

            VStack(spacing: 32) {
                Spacer()

                iconSection

                instructionSection

                codeInputSection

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
            focusedIndex = 0
            startCooldown()
        }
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
            Text("Verify Your Email")
                .font(.title2.bold())
                .foregroundStyle(.white)

            Text("Enter the 6-digit code sent to")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Text(authService.currentUserEmail)
                .font(.subheadline.bold())
                .foregroundStyle(FOATheme.gold)

            Text("(Check below for your code)")
                .font(.caption)
                .foregroundStyle(.secondary.opacity(0.7))
                .padding(.top, 2)

            if !authService.verificationCode.isEmpty {
                Text("Your code: \(authService.verificationCode)")
                    .font(.system(.callout, design: .monospaced).bold())
                    .foregroundStyle(FOATheme.gold)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(FOATheme.gold.opacity(0.1))
                    .clipShape(.rect(cornerRadius: 8))
                    .padding(.top, 4)
            }
        }
        .multilineTextAlignment(.center)
    }

    private var codeInputSection: some View {
        HStack(spacing: 10) {
            ForEach(0..<6, id: \.self) { index in
                TextField("", text: $codeDigits[index])
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.center)
                    .font(.system(size: 24, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white)
                    .frame(width: 48, height: 56)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(FOATheme.cardBackground)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(
                                focusedIndex == index ? FOATheme.gold : .white.opacity(0.1),
                                lineWidth: focusedIndex == index ? 2 : 1
                            )
                    )
                    .focused($focusedIndex, equals: index)
                    .onChange(of: codeDigits[index]) { _, newValue in
                        if newValue.count > 1 {
                            codeDigits[index] = String(newValue.suffix(1))
                        }
                        if !newValue.isEmpty && index < 5 {
                            focusedIndex = index + 1
                        }
                    }
            }
        }
    }

    private var verifyButton: some View {
        Button {
            authService.errorMessage = nil
            if authService.verifyEmail(code: enteredCode) {
                onVerified()
            }
        } label: {
            Text("Verify Email")
                .fontWeight(.semibold)
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(enteredCode.count == 6 ? FOATheme.gold : FOATheme.gold.opacity(0.4))
                .clipShape(.capsule)
        }
        .disabled(enteredCode.count < 6)
    }

    private var resendSection: some View {
        Group {
            if resendCooldown > 0 {
                Text("Resend code in \(resendCooldown)s")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                Button {
                    authService.sendVerificationCode()
                    startCooldown()
                } label: {
                    Text("Resend Code")
                        .font(.subheadline.bold())
                        .foregroundStyle(FOATheme.gold)
                }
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
