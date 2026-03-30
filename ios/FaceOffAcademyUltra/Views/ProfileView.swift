import SwiftUI
import PhotosUI

struct ProfileView: View {
    let storageService: StorageService
    let authService: AuthService
    let pushService: PushNotificationService
    let supabaseService: SupabaseService
    @Binding var selectedTab: MainTabView.Tab
    @State private var firstName: String = ""
    @State private var lastName: String = ""
    @State private var email: String = ""
    @State private var cellPhone: String = ""
    @State private var selectedState: String = ""
    @State private var highSchool: String = ""
    @State private var clubTeam: String = ""
    @State private var graduationYear: String = ""
    @State private var position: String = "FOGO"
    @State private var foaCoach: String = ""
    @State private var contactEmail: String = ""
    @State private var highlightLinks: [String] = ["", "", ""]
    @State private var showSignOutConfirmation: Bool = false
    @State private var showDeleteConfirmation: Bool = false
    @State private var isDeletingAccount: Bool = false
    @State private var deleteError: String? = nil
    @State private var selectedPhotoItem: PhotosPickerItem? = nil
    @State private var playerPhotoData: Data? = nil
    @State private var savedTrigger: Bool = false
    @State private var showSavedBanner: Bool = false
    @State private var showSyncError: Bool = false
    @FocusState private var isAnyFieldFocused: Bool

    private let positions = ["FOGO", "Midfield", "Attack", "Defense", "Goalie"]

    private let foaCoaches = [
        "Brandon Neff", "Brendan Fowler", "Chris Eck",
        "Chris Mattes", "Colby Cohen", "Greg Gurenlian",
        "Jack Rogers", "Jake Phaup", "Jake Withers",
        "Jerry Ragonese", "Jimmy Spillane", "Luke Sadd",
        "Matt Constantinides", "Nick McEvoy",
        "Peyton Smith", "Ted Ottens", "Tommy Burke",
        "Trevor Baptiste", "Tyler Sandoval",
        "Vance Flick", "Zac Tucci", "Zack Ornstein"
    ]

    private let usStates = [
        "AL", "AK", "AZ", "AR", "CA", "CO", "CT", "DE", "FL", "GA",
        "HI", "ID", "IL", "IN", "IA", "KS", "KY", "LA", "ME", "MD",
        "MA", "MI", "MN", "MS", "MO", "MT", "NE", "NV", "NH", "NJ",
        "NM", "NY", "NC", "ND", "OH", "OK", "OR", "PA", "RI", "SC",
        "SD", "TN", "TX", "UT", "VT", "VA", "WA", "WV", "WI", "WY"
    ]

    private var graduationYears: [String] {
        let current = Calendar.current.component(.year, from: Date())
        return (current...(current + 8)).map { String($0) }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                FOATheme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 24) {
                        avatarSection
                        personalInfoSection
                        lacrosseInfoSection
                        highlightTapesSection
                        statsSection
                        signOutSection
                        deleteAccountSection
                    }
                    .padding()
                }
            }
            .preferredColorScheme(.dark)
            .navigationTitle("Profile")
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        isAnyFieldFocused = false
                        selectedTab = .home
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "house.fill")
                            Text("Home")
                        }
                        .foregroundStyle(FOATheme.gold)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        isAnyFieldFocused = false
                        saveProfile()
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(FOATheme.gold)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") {
                        isAnyFieldFocused = false
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(FOATheme.gold)
                }
            }
            .overlay(alignment: .top) {
                if showSavedBanner {
                    Text("Saved!")
                        .font(.subheadline.bold())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                        .background(FOATheme.gold)
                        .clipShape(.capsule)
                        .shadow(color: .black.opacity(0.3), radius: 8, y: 4)
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .padding(.top, 60)
                }
                if showSyncError {
                    Text("Profile saved locally but failed to sync. Please try saving again.")
                        .font(.caption.bold())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(Color.red)
                        .clipShape(.capsule)
                        .shadow(color: .black.opacity(0.3), radius: 8, y: 4)
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .padding(.top, 60)
                }
            }
            .animation(.spring(duration: 0.4), value: showSavedBanner)
            .animation(.spring(duration: 0.4), value: showSyncError)
            .sensoryFeedback(.success, trigger: savedTrigger)
            .onAppear {
                let profile = storageService.profile
                firstName = profile.firstName
                lastName = profile.lastName
                email = profile.email
                cellPhone = profile.cellPhone
                selectedState = profile.state
                highSchool = profile.highSchool
                clubTeam = profile.clubTeam
                graduationYear = profile.graduationYear
                position = profile.position
                highlightLinks = profile.highlightLinks
                foaCoach = profile.foaCoach
                contactEmail = profile.contactEmail
                playerPhotoData = profile.photoData
                while highlightLinks.count < 3 { highlightLinks.append("") }
                highlightLinks = Array(highlightLinks.prefix(3))
            }
            .confirmationDialog("Sign Out", isPresented: $showSignOutConfirmation) {
                Button("Sign Out", role: .destructive) {
                    Task {
                        storageService.clearAllData()
                        await authService.signOut()
                    }
                }
            } message: {
                Text("Are you sure you want to sign out?")
            }
            .confirmationDialog("Delete Account", isPresented: $showDeleteConfirmation) {
                Button("Delete Account", role: .destructive) {
                    Task {
                        await performDeleteAccount()
                    }
                }
            } message: {
                Text("This will permanently delete all your data including profile, sessions, and leaderboard stats. This action cannot be undone.")
            }
        }
    }

    private var avatarSection: some View {
        VStack(spacing: 12) {
            PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                ZStack(alignment: .bottomTrailing) {
                    if let playerPhotoData, let uiImage = UIImage(data: playerPhotoData) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 110, height: 110)
                            .clipShape(Circle())
                    } else {
                        Circle()
                            .fill(FOATheme.gold.opacity(0.2))
                            .frame(width: 110, height: 110)
                            .overlay {
                                Text(initials)
                                    .font(.system(size: 36, weight: .bold))
                                    .foregroundStyle(FOATheme.gold)
                            }
                    }

                    Circle()
                        .fill(FOATheme.gold)
                        .frame(width: 32, height: 32)
                        .overlay {
                            Image(systemName: "camera.fill")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.black)
                        }
                        .offset(x: 2, y: 2)
                }
            }
            .onChange(of: selectedPhotoItem) { _, newItem in
                Task {
                    if let data = try? await newItem?.loadTransferable(type: Data.self) {
                        playerPhotoData = data
                    }
                }
            }

            if !firstName.isEmpty || !lastName.isEmpty {
                Text([firstName, lastName].filter { !$0.isEmpty }.joined(separator: " "))
                    .font(.title2.bold())
                    .foregroundStyle(.white)
            }

            if !email.isEmpty {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.caption)
                        .foregroundStyle(.green)
                    Text(email)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var initials: String {
        let f = firstName.prefix(1)
        let l = lastName.prefix(1)
        let result = "\(f)\(l)".uppercased()
        return result.isEmpty ? "?" : result
    }

    private var personalInfoSection: some View {
        VStack(spacing: 4) {
            sectionHeader("Personal Info")

            VStack(spacing: 12) {
                profileField(icon: "person.fill", placeholder: "First Name", text: $firstName)
                    .textContentType(.givenName)
                    .focused($isAnyFieldFocused)

                profileField(icon: "person.fill", placeholder: "Last Name", text: $lastName)
                    .textContentType(.familyName)
                    .focused($isAnyFieldFocused)

                profileField(icon: "phone.fill", placeholder: "Cell Phone", text: $cellPhone)
                    .textContentType(.telephoneNumber)
                    .keyboardType(.phonePad)
                    .focused($isAnyFieldFocused)

                profileField(icon: "envelope.fill", placeholder: "Best Contact Email (Recruiting)", text: $contactEmail)
                    .textContentType(.emailAddress)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .focused($isAnyFieldFocused)

                pickerField(icon: "mappin.circle.fill", title: "State", selection: $selectedState) {
                    Text("Select State").tag("")
                    ForEach(usStates, id: \.self) { state in
                        Text(state).tag(state)
                    }
                }
            }
        }
    }

    private var lacrosseInfoSection: some View {
        VStack(spacing: 4) {
            sectionHeader("Lacrosse Info")

            VStack(spacing: 12) {
                profileField(icon: "building.columns.fill", placeholder: "High School", text: $highSchool)
                    .focused($isAnyFieldFocused)

                profileField(icon: "shield.fill", placeholder: "Club Team", text: $clubTeam)
                    .focused($isAnyFieldFocused)

                pickerField(icon: "graduationcap.fill", title: "Graduation Year", selection: $graduationYear) {
                    Text("Select Year").tag("")
                    ForEach(graduationYears, id: \.self) { year in
                        Text(year).tag(year)
                    }
                }

                pickerField(icon: "person.2.fill", title: "FOA Coach", selection: $foaCoach) {
                    Text("Select Coach").tag("")
                    ForEach(foaCoaches, id: \.self) { coach in
                        Text(coach).tag(coach)
                    }
                }
            }
        }
    }

    private var statsSection: some View {
        VStack(spacing: 4) {
            sectionHeader("Career Stats")

            HStack(spacing: 12) {
                statCard(value: "\(storageService.profile.totalReps)", label: "Total Reps", icon: "repeat")
                statCard(value: String(format: "%.0f", storageService.profile.totalPracticeMinutes), label: "Minutes", icon: "clock.fill")
            }

            HStack(spacing: 12) {
                statCard(value: "\(storageService.sessions.count)", label: "Sessions", icon: "calendar")
                statCard(value: weeklySessionsCount, label: "This Week", icon: "flame.fill")
            }
        }
    }

    private var highlightTapesSection: some View {
        VStack(spacing: 4) {
            sectionHeader("Highlight Tapes")

            VStack(spacing: 12) {
                ForEach(0..<3, id: \.self) { index in
                    HStack(spacing: 12) {
                        Image(systemName: "play.rectangle.fill")
                            .foregroundStyle(.red)
                            .frame(width: 24)

                        TextField("YouTube Link #\(index + 1)", text: $highlightLinks[index])
                            .foregroundStyle(.white)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()

                        if !highlightLinks[index].trimmingCharacters(in: .whitespaces).isEmpty,
                           let url = URL(string: highlightLinks[index].trimmingCharacters(in: .whitespaces)) {
                            Link(destination: url) {
                                Image(systemName: "arrow.up.right.square")
                                    .foregroundStyle(FOATheme.gold)
                            }
                        }
                    }
                    .padding(16)
                    .background(FOATheme.cardBackground)
                    .clipShape(.rect(cornerRadius: 12))
                }
            }
        }
    }

    private var deleteAccountSection: some View {
        VStack(spacing: 8) {
            if let deleteError {
                Text(deleteError)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
            }

            Button {
                showDeleteConfirmation = true
            } label: {
                HStack(spacing: 8) {
                    if isDeletingAccount {
                        ProgressView()
                            .tint(.red)
                    } else {
                        Image(systemName: "trash.fill")
                    }
                    Text("Delete Account")
                }
                .font(.subheadline.bold())
                .foregroundStyle(.red)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(.red.opacity(0.1))
                .clipShape(.rect(cornerRadius: 12))
            }
            .disabled(isDeletingAccount)
        }
    }

    private var signOutSection: some View {
        Button {
            showSignOutConfirmation = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "rectangle.portrait.and.arrow.right")
                Text("Sign Out")
            }
            .font(.subheadline.bold())
            .foregroundStyle(.red)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(.red.opacity(0.1))
            .clipShape(.rect(cornerRadius: 12))
        }
        .padding(.top, 8)
    }

    private func sectionHeader(_ title: String) -> some View {
        HStack {
            Text(title)
                .font(.headline)
                .foregroundStyle(.white)
            Spacer()
        }
        .padding(.bottom, 8)
    }

    private func profileField(icon: String, placeholder: String, text: Binding<String>) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(FOATheme.gold)
                .frame(width: 24)

            TextField(placeholder, text: text)
                .foregroundStyle(.white)
        }
        .padding(16)
        .background(FOATheme.cardBackground)
        .clipShape(.rect(cornerRadius: 12))
    }

    private func pickerField<Content: View>(icon: String, title: String, selection: Binding<String>, @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(FOATheme.gold)
                .frame(width: 24)

            Picker(title, selection: selection) {
                content()
            }
            .tint(FOATheme.gold)

            Spacer()
        }
        .padding(16)
        .background(FOATheme.cardBackground)
        .clipShape(.rect(cornerRadius: 12))
    }

    private func statCard(value: String, label: String, icon: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(FOATheme.gold)

            Text(value)
                .font(.title2.bold())
                .foregroundStyle(.white)

            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(FOATheme.cardBackground)
        .clipShape(.rect(cornerRadius: 12))
    }

    private var weeklySessionsCount: String {
        let weekAgo = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
        let count = storageService.sessions.filter { $0.date > weekAgo }.count
        return "\(count)"
    }

    private func performDeleteAccount() async {
        isDeletingAccount = true
        deleteError = nil
        let email = authService.currentUserEmail
        let success = await supabaseService.deleteUserData(email: email)
        if !success {
            deleteError = "Failed to delete some account data. Please try again."
            isDeletingAccount = false
            return
        }
        storageService.clearAllData()
        await authService.deleteAccount()
        isDeletingAccount = false
    }

    private func saveProfile() {
        var profile = storageService.profile
        profile.firstName = firstName.trimmingCharacters(in: .whitespaces)
        profile.lastName = lastName.trimmingCharacters(in: .whitespaces)
        profile.cellPhone = cellPhone.trimmingCharacters(in: .whitespaces)
        profile.state = selectedState
        profile.highSchool = highSchool.trimmingCharacters(in: .whitespaces)
        profile.clubTeam = clubTeam.trimmingCharacters(in: .whitespaces)
        profile.graduationYear = graduationYear
        profile.position = position
        profile.foaCoach = foaCoach
        profile.contactEmail = contactEmail.trimmingCharacters(in: .whitespaces)
        profile.highlightLinks = highlightLinks
        profile.photoData = playerPhotoData
        storageService.saveProfile(profile)
        showSyncError = false

        Task {
            await supabaseService.syncPlayerProfile(
                email: authService.currentUserEmail,
                profile: profile
            )
            if supabaseService.errorMessage != nil {
                showSyncError = true
                Task {
                    try? await Task.sleep(for: .seconds(4))
                    showSyncError = false
                }
            } else {
                savedTrigger.toggle()
                showSavedBanner = true
                Task {
                    try? await Task.sleep(for: .seconds(1.5))
                    showSavedBanner = false
                }
            }
        }

        guard !selectedState.isEmpty else { return }
        Task {
            await pushService.registerDeviceWithBackend(
                email: authService.currentUserEmail,
                state: selectedState
            )
        }
    }
}
