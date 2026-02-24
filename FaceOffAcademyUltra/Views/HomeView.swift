import SwiftUI

struct HomeView: View {
    let authService: AuthService
    let storageService: StorageService
    let pushService: PushNotificationService
    let supabaseService: SupabaseService
    @State private var audioService = AudioService()
    @State private var showSettings = false
    @State private var showDrill = false
    @State private var showHistory = false
    @State private var showProfile = false
    @State private var showNotificationAdmin = false
    @State private var showLeaderboard = false
    @State private var showAdminDashboard = false
    @State private var showStore = false
    @State private var showFOAPlus = false
    @State private var showGameDay = false
    @State private var showMenu = false
    @State private var showPlayerStats = false
    @State private var drillViewModel: DrillViewModel?

    var body: some View {
        NavigationStack {
            ZStack {
                FOATheme.background.ignoresSafeArea()

                Image("FOALogo")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 300, height: 300)
                    .opacity(0.06)

                VStack(spacing: 0) {
                    headerBar

                    Spacer()

                    logoSection

                    Spacer()

                    statsBar

                    bottomControls
                }
            }
            .preferredColorScheme(.dark)
            .sheet(isPresented: $showSettings) {
                DrillSettingsView(storageService: storageService)
            }
            .fullScreenCover(isPresented: $showDrill) {
                if let vm = drillViewModel {
                    DrillExecutionView(viewModel: vm, audioService: audioService)
                }
            }
            .sheet(isPresented: $showHistory) {
                HistoryView(storageService: storageService)
            }
            .sheet(isPresented: $showProfile) {
                ProfileView(storageService: storageService, authService: authService, pushService: pushService, supabaseService: supabaseService)
            }
            .sheet(isPresented: $showNotificationAdmin) {
                NotificationAdminView(pushService: pushService)
            }
            .sheet(isPresented: $showLeaderboard) {
                LeaderboardView(supabaseService: supabaseService)
            }
            .sheet(isPresented: $showAdminDashboard) {
                AdminDashboardView(supabaseService: supabaseService, pushService: pushService)
            }
            .sheet(isPresented: $showStore) {
                StoreWebView()
            }
            .sheet(isPresented: $showFOAPlus) {
                FOAPlusWebView()
            }
            .sheet(isPresented: $showGameDay) {
                GameDayView()
            }
            .sheet(isPresented: $showPlayerStats) {
                PlayerStatsView()
            }
            .sheet(isPresented: $showMenu) {
                menuSheet
                    .presentationDetents([.medium])
                    .presentationDragIndicator(.visible)
            }
            .task {
                await pushService.requestPermission()
                let state = storageService.profile.state
                if !state.isEmpty {
                    await pushService.registerDeviceWithBackend(
                        email: authService.currentUserEmail,
                        state: state
                    )
                }
            }
        }
    }

    private var headerBar: some View {
        HStack {
            Button {
                showSettings = true
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.title2)
                    .foregroundStyle(FOATheme.gold)
                    .frame(width: 44, height: 44)
            }

            Spacer()

            Image("FOALogo")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(height: 36)

            Spacer()

            Button {
                showHistory = true
            } label: {
                Image(systemName: "calendar")
                    .font(.title2)
                    .foregroundStyle(FOATheme.gold)
                    .frame(width: 44, height: 44)
            }
        }
        .padding(.horizontal)
    }

    private var logoSection: some View {
        VStack(spacing: 24) {
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [FOATheme.gold.opacity(0.3), .clear],
                            center: .center,
                            startRadius: 60,
                            endRadius: 140
                        )
                    )
                    .frame(width: 280, height: 280)

                Image("FOALogo")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 180, height: 180)
            }

            VStack(spacing: 4) {
                Text("THE FACEOFF ACADEMY")
                    .font(.caption)
                    .fontWeight(.bold)
                    .tracking(4)
                    .foregroundStyle(FOATheme.gold.opacity(0.7))
            }
        }
    }

    private var statsBar: some View {
        HStack(spacing: 0) {
            statItem(value: "\(storageService.profile.totalReps)", label: "TOTAL REPS")
            Divider()
                .frame(height: 30)
                .background(FOATheme.gold.opacity(0.3))
            statItem(value: String(format: "%.0f", storageService.profile.totalPracticeMinutes), label: "MINUTES")
            Divider()
                .frame(height: 30)
                .background(FOATheme.gold.opacity(0.3))
            statItem(value: "\(storageService.sessions.count)", label: "SESSIONS")
        }
        .padding(.vertical, 16)
        .background(FOATheme.cardBackground)
        .clipShape(.rect(cornerRadius: 12))
        .padding(.horizontal)
        .padding(.bottom, 20)
    }

    private var menuSheet: some View {
        VStack(spacing: 0) {
            Text("Menu")
                .font(.title3.bold())
                .foregroundStyle(.white)
                .padding(.top, 20)
                .padding(.bottom, 16)

            VStack(spacing: 4) {
                menuRow(icon: "trophy.fill", title: "Leaderboard", color: FOATheme.gold) {
                    showMenu = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { showLeaderboard = true }
                }
                menuRow(icon: "sportscourt.fill", title: "Game Day", color: .green) {
                    showMenu = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { showGameDay = true }
                }
                menuRow(icon: "chart.bar.fill", title: "Player Stats", color: .cyan) {
                    showMenu = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { showPlayerStats = true }
                }
                menuRow(icon: "bag.fill", title: "FOA Store", color: .orange) {
                    showMenu = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { showStore = true }
                }
                menuRow(icon: "plus.circle.fill", title: "FOA+", color: .blue) {
                    showMenu = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { showFOAPlus = true }
                }
                menuRow(icon: "gearshape.fill", title: "Drill Settings", color: .gray) {
                    showMenu = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { showSettings = true }
                }
                if authService.isAdmin {
                    menuRow(icon: "shield.lefthalf.filled", title: "Admin Dashboard", color: .red) {
                        showMenu = false
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { showAdminDashboard = true }
                    }
                }
                menuRow(icon: "play.rectangle.fill", title: "FOA Youtube", color: .red.opacity(0.8)) {
                    showMenu = false
                    if let url = URL(string: "https://www.youtube.com/@FaceoffAcademy") {
                        UIApplication.shared.open(url)
                    }
                }
                menuRow(icon: "globe", title: "The FOA", color: FOATheme.gold) {
                    showMenu = false
                    if let url = URL(string: "https://www.thefaceoffacademy.com") {
                        UIApplication.shared.open(url)
                    }
                }
            }
            .padding(.horizontal)

            Spacer()
        }
        .background(FOATheme.background)
    }

    private func menuRow(icon: String, title: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 16) {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundStyle(color)
                    .frame(width: 36, height: 36)

                Text(title)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white)

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.3))
            }
            .padding(.horizontal, 16)
            .frame(height: 56)
            .background(FOATheme.cardBackground)
            .clipShape(.rect(cornerRadius: 12))
        }
    }

    private func statItem(value: String, label: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.title2.bold())
                .foregroundStyle(FOATheme.gold)
            Text(label)
                .font(.caption2)
                .fontWeight(.medium)
                .foregroundStyle(.white.opacity(0.5))
        }
        .frame(maxWidth: .infinity)
    }

    private var bottomControls: some View {
        HStack(spacing: 16) {
            Button {
                showProfile = true
            } label: {
                Image(systemName: "person.crop.circle")
                    .font(.title2)
                    .foregroundStyle(FOATheme.gold)
                    .frame(width: 52, height: 52)
                    .background(FOATheme.cardBackground)
                    .clipShape(Circle())
            }

            Button {
                let vm = DrillViewModel(audioService: audioService, storageService: storageService, supabaseService: supabaseService, authService: authService)
                vm.settings = storageService.savedSettings
                drillViewModel = vm
                showDrill = true
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "play.fill")
                        .font(.title3)
                    Text("Start Face Off")
                        .font(.headline)
                }
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(FOATheme.gold)
                .clipShape(.capsule)
            }
            .sensoryFeedback(.impact(weight: .medium), trigger: showDrill)

            Button {
                showMenu = true
            } label: {
                Image(systemName: "ellipsis.circle.fill")
                    .font(.title2)
                    .foregroundStyle(FOATheme.gold)
                    .frame(width: 52, height: 52)
                    .background(FOATheme.cardBackground)
                    .clipShape(Circle())
            }
        }
        .padding(.horizontal)
        .padding(.bottom, 8)
    }
}
