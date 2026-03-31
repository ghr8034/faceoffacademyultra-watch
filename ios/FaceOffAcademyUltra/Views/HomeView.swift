import SwiftUI

struct HomeView: View {
    let authService: AuthService
    let storageService: StorageService
    let pushService: PushNotificationService
    let supabaseService: SupabaseService
    let audioService: AudioService
    let watchService: WatchConnectivityService
    @State private var showSettings: Bool = false
    @State private var showDrill: Bool = false
    @State private var showHistory: Bool = false
    @State private var showNotificationAdmin: Bool = false
    @State private var showAdminDashboard: Bool = false
    @State private var showStore: Bool = false
    @State private var showFOAPlus: Bool = false
    @State private var showMenu: Bool = false
    @State private var showPlayerStats: Bool = false
    @State private var showReminders: Bool = false
    @State private var showHandSpeedHistory: Bool = false
    @State private var drillViewModel: DrillViewModel?
    @State private var pendingDestination: MenuDestination? = nil
    @State private var reminderService = ReminderService()

    nonisolated enum MenuDestination: Sendable {
        case playerStats, store, foaPlus, settings, adminDashboard, reminders, handSpeed
    }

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

                    if !storageService.recentReactionTimes.isEmpty {
                        lastTenFaceoffsSection
                    }

                    statsBar

                    bottomControls
                }
            }
            .preferredColorScheme(.dark)
            .sheet(isPresented: $showSettings) {
                DrillSettingsView(storageService: storageService, watchService: watchService)
            }
            .fullScreenCover(isPresented: $showDrill) {
                if let vm = drillViewModel {
                    DrillExecutionView(viewModel: vm, audioService: audioService, watchService: watchService)
                }
            }
            .sheet(isPresented: $showHistory) {
                HistoryView(storageService: storageService)
            }
            .sheet(isPresented: $showNotificationAdmin) {
                NotificationAdminView(pushService: pushService)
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
            .sheet(isPresented: $showPlayerStats) {
                PlayerStatsView()
            }
            .sheet(isPresented: $showReminders) {
                TechniqueReminderView(reminderService: reminderService)
            }
            .sheet(isPresented: $showMenu) {
                menuSheet
                    .presentationDetents([.medium])
                    .presentationDragIndicator(.visible)
            }
            .onChange(of: showMenu) { _, isShowing in
                if !isShowing, let dest = pendingDestination {
                    pendingDestination = nil
                    switch dest {
                    case .playerStats: showPlayerStats = true
                    case .store: showStore = true
                    case .foaPlus: showFOAPlus = true
                    case .settings: showSettings = true
                    case .adminDashboard: showAdminDashboard = true
                    case .reminders: showReminders = true
                    case .handSpeed: showHandSpeedHistory = true
                    }
                }
            }
            .sheet(isPresented: $showHandSpeedHistory) {
                if let latest = storageService.handSpeedSessions.first {
                    HandSpeedResultsView(session: latest)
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
            .sensoryFeedback(.selection, trigger: showSettings)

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
            .sensoryFeedback(.selection, trigger: showHistory)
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
            if let bestMs = storageService.bestReactionTimeMs {
                Divider()
                    .frame(height: 30)
                    .background(FOATheme.gold.opacity(0.3))
                statItem(value: String(format: "%.0f", bestMs), label: "BEST MS")
            }
        }
        .padding(.vertical, 16)
        .background(FOATheme.cardBackground)
        .clipShape(.rect(cornerRadius: 12))
        .padding(.horizontal)
        .padding(.bottom, 20)
    }

    private var lastTenFaceoffsSection: some View {
        VStack(spacing: 8) {
            HStack {
                Image(systemName: "hand.raised.fingers.spread.fill")
                    .foregroundStyle(.cyan)
                    .font(.caption)
                Text("LAST 10 FACEOFFS")
                    .font(.caption2.bold())
                    .foregroundStyle(.white.opacity(0.5))
                    .tracking(1)
                Spacer()
            }
            .padding(.horizontal)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(storageService.recentReactionTimes) { result in
                        VStack(spacing: 4) {
                            Text(String(format: "%.0f", result.reactionTimeMs))
                                .font(.system(.body, design: .monospaced).bold())
                                .foregroundStyle(reactionTimeColor(ms: result.reactionTimeMs))
                            Text("ms")
                                .font(.system(size: 9))
                                .foregroundStyle(.white.opacity(0.4))
                        }
                        .frame(width: 56, height: 50)
                        .background(FOATheme.cardBackground)
                        .clipShape(.rect(cornerRadius: 8))
                    }
                }
                .padding(.horizontal)
            }
        }
        .padding(.bottom, 12)
    }

    private func reactionTimeColor(ms: Double) -> Color {
        if ms < 150 { return .green }
        if ms < 250 { return FOATheme.gold }
        return .red
    }

    private var menuSheet: some View {
        VStack(spacing: 0) {
            Text("Menu")
                .font(.title3.bold())
                .foregroundStyle(.white)
                .padding(.top, 20)
                .padding(.bottom, 16)

            VStack(spacing: 4) {
                menuRow(icon: "hand.raised.fingers.spread.fill", title: "Hand Speed", color: .cyan) {
                    pendingDestination = .handSpeed
                    showMenu = false
                }
                menuRow(icon: "chart.bar.fill", title: "Player Stats", color: .cyan) {
                    pendingDestination = .playerStats
                    showMenu = false
                }
                menuRow(icon: "bag.fill", title: "FOA Store", color: .orange) {
                    pendingDestination = .store
                    showMenu = false
                }
                menuRow(icon: "plus.circle.fill", title: "FOA+", color: .blue) {
                    pendingDestination = .foaPlus
                    showMenu = false
                }
                menuRow(icon: "bell.badge.fill", title: "Technique Reminders", color: .green) {
                    pendingDestination = .reminders
                    showMenu = false
                }
                menuRow(icon: "gearshape.fill", title: "Drill Settings", color: .gray) {
                    pendingDestination = .settings
                    showMenu = false
                }
                if authService.isAdmin {
                    menuRow(icon: "shield.lefthalf.filled", title: "Admin Dashboard", color: .red) {
                        pendingDestination = .adminDashboard
                        showMenu = false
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
        VStack(spacing: 10) {
            Button {
                let vm = DrillViewModel(audioService: audioService, storageService: storageService, supabaseService: supabaseService, authService: authService, watchService: watchService)
                vm.settings = storageService.savedSettings
                drillViewModel = vm
                showDrill = true
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "play.fill")
                        .font(.title3)
                    Text("Start Faceoff")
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
                HStack(spacing: 10) {
                    Image(systemName: "line.3.horizontal")
                        .font(.title3)
                    Text("Menu")
                        .font(.headline)
                }
                .foregroundStyle(FOATheme.gold)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(FOATheme.cardBackground)
                .clipShape(.capsule)
            }
            .sensoryFeedback(.selection, trigger: showMenu)
        }
        .padding(.horizontal)
        .padding(.bottom, 8)
    }
}
