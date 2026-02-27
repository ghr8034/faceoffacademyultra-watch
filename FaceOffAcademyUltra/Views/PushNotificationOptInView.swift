import SwiftUI

struct PushNotificationOptInView: View {
    let pushService: PushNotificationService
    let userEmail: String
    let userState: String
    var onComplete: () -> Void

    @State private var isAnimating: Bool = false
    @State private var showCheckmark: Bool = false

    private let perks: [(icon: String, text: String)] = [
        ("tag.fill", "Exclusive discount codes"),
        ("shippingbox.fill", "First to know about new product drops"),
        ("figure.lacrosse", "Training opportunities & camps"),
        ("trophy.fill", "Leaderboard updates & challenges"),
        ("megaphone.fill", "Tips from top FOA coaches")
    ]

    var body: some View {
        ZStack {
            FOATheme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer()

                bellIcon

                titleSection
                    .padding(.top, 28)

                perksSection
                    .padding(.top, 32)

                Spacer()

                buttonsSection
                    .padding(.bottom, 16)
            }
            .padding(.horizontal, 24)
        }
        .preferredColorScheme(.dark)
        .onAppear {
            withAnimation(.spring(duration: 0.8).delay(0.2)) {
                isAnimating = true
            }
        }
    }

    private var bellIcon: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [FOATheme.gold.opacity(0.25), FOATheme.gold.opacity(0.05), .clear],
                        center: .center,
                        startRadius: 30,
                        endRadius: 90
                    )
                )
                .frame(width: 180, height: 180)

            Circle()
                .fill(FOATheme.gold.opacity(0.12))
                .frame(width: 110, height: 110)

            Image(systemName: "bell.badge.fill")
                .font(.system(size: 48, weight: .medium))
                .foregroundStyle(FOATheme.gold)
                .symbolEffect(.bounce, value: isAnimating)
        }
    }

    private var titleSection: some View {
        VStack(spacing: 10) {
            Text("Stay in the Game")
                .font(.title.bold())
                .foregroundStyle(.white)

            Text("Turn on notifications so you never miss out")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    private var perksSection: some View {
        VStack(spacing: 0) {
            ForEach(Array(perks.enumerated()), id: \.offset) { index, perk in
                HStack(spacing: 14) {
                    Image(systemName: perk.icon)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(FOATheme.gold)
                        .frame(width: 32, height: 32)
                        .background(FOATheme.gold.opacity(0.12))
                        .clipShape(Circle())

                    Text(perk.text)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white)

                    Spacer()
                }
                .padding(.vertical, 12)
                .padding(.horizontal, 16)

                if index < perks.count - 1 {
                    Divider()
                        .background(.white.opacity(0.06))
                        .padding(.leading, 62)
                }
            }
        }
        .background(FOATheme.cardBackground)
        .clipShape(.rect(cornerRadius: 16))
    }

    private var buttonsSection: some View {
        VStack(spacing: 12) {
            Button {
                Task {
                    await pushService.requestPermission()
                    UserDefaults.standard.set(true, forKey: "hasSeenPushOptIn")
                    showCheckmark = true
                    for _ in 0..<10 {
                        if !pushService.deviceToken.isEmpty { break }
                        try? await Task.sleep(for: .seconds(0.3))
                    }
                    if !pushService.deviceToken.isEmpty {
                        await pushService.saveTokenToSupabase(email: userEmail, state: userState)
                    }
                    try? await Task.sleep(for: .seconds(0.4))
                    onComplete()
                }
            } label: {
                HStack(spacing: 8) {
                    if showCheckmark {
                        Image(systemName: "checkmark")
                            .font(.headline.bold())
                            .transition(.scale.combined(with: .opacity))
                    } else {
                        Image(systemName: "bell.fill")
                            .font(.subheadline.bold())
                        Text("Turn On Notifications")
                            .fontWeight(.semibold)
                    }
                }
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(FOATheme.gold)
                .clipShape(.capsule)
                .animation(.spring(duration: 0.3), value: showCheckmark)
            }
            .sensoryFeedback(.impact(weight: .medium), trigger: showCheckmark)

            Button {
                UserDefaults.standard.set(true, forKey: "hasSeenPushOptIn")
                onComplete()
            } label: {
                Text("Maybe Later")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
            }
        }
    }
}
