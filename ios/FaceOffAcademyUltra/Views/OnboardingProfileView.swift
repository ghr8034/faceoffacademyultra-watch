import SwiftUI
import PhotosUI

struct OnboardingProfileView: View {
    let storageService: StorageService
    let authService: AuthService
    let pushService: PushNotificationService
    let supabaseService: SupabaseService
    let onComplete: () -> Void

    @State private var firstName: String = ""
    @State private var lastName: String = ""
    @State private var cellPhone: String = ""
    @State private var contactEmail: String = ""
    @State private var selectedState: String = ""
    @State private var highSchool: String = ""
    @State private var clubTeam: String = ""
    @State private var graduationYear: String = ""
    @State private var position: String = "FOGO"
    @State private var foaCoach: String = ""
    @State private var highlightLinks: [String] = ["", "", ""]
    @State private var selectedPhotoItem: PhotosPickerItem? = nil
    @State private var playerPhotoData: Data? = nil
    @State private var showValidationError: Bool = false
    @State private var showSyncError: Bool = false
    @State private var isSaving: Bool = false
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

    private var isFormValid: Bool {
        !firstName.trimmingCharacters(in: .whitespaces).isEmpty &&
        !lastName.trimmingCharacters(in: .whitespaces).isEmpty &&
        !selectedState.isEmpty &&
        !highSchool.trimmingCharacters(in: .whitespaces).isEmpty &&
        !graduationYear.isEmpty &&
        !contactEmail.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            ZStack {
                FOATheme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 28) {
                        headerSection
                        photoSection
                        requiredFieldsSection
                        lacrosseInfoSection
                        highlightTapesSection
                        saveButton
                    }
                    .padding()
                    .padding(.bottom, 40)
                }
            }
            .preferredColorScheme(.dark)
            .navigationTitle("Complete Your Profile")
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") {
                        isAnyFieldFocused = false
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(FOATheme.gold)
                }
            }
            .interactiveDismissDisabled()
            .onAppear { prefillFromSignUp() }
        }
    }

    private var headerSection: some View {
        VStack(spacing: 8) {
            Image(systemName: "figure.lacrosse")
                .font(.system(size: 44))
                .foregroundStyle(FOATheme.gold)

            Text("Welcome to FaceOff Academy!")
                .font(.title2.bold())
                .foregroundStyle(.white)

            Text("Fill out your player profile to get started.\nAll fields marked with * are required.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 8)
    }

    private var photoSection: some View {
        PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
            ZStack(alignment: .bottomTrailing) {
                if let playerPhotoData, let uiImage = UIImage(data: playerPhotoData) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 100, height: 100)
                        .clipShape(Circle())
                } else {
                    Circle()
                        .fill(FOATheme.gold.opacity(0.2))
                        .frame(width: 100, height: 100)
                        .overlay {
                            Image(systemName: "person.fill")
                                .font(.system(size: 36))
                                .foregroundStyle(FOATheme.gold.opacity(0.5))
                        }
                }

                Circle()
                    .fill(FOATheme.gold)
                    .frame(width: 30, height: 30)
                    .overlay {
                        Image(systemName: "camera.fill")
                            .font(.system(size: 13, weight: .semibold))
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
    }

    private var requiredFieldsSection: some View {
        VStack(spacing: 4) {
            sectionHeader("Personal Info")

            VStack(spacing: 12) {
                requiredField(icon: "person.fill", placeholder: "First Name *", text: $firstName)
                    .textContentType(.givenName)
                    .focused($isAnyFieldFocused)

                requiredField(icon: "person.fill", placeholder: "Last Name *", text: $lastName)
                    .textContentType(.familyName)
                    .focused($isAnyFieldFocused)

                HStack(spacing: 12) {
                    Image(systemName: "phone.fill")
                        .foregroundStyle(FOATheme.gold)
                        .frame(width: 24)

                    TextField("Cell Phone", text: $cellPhone)
                        .foregroundStyle(.white)
                        .textContentType(.telephoneNumber)
                        .keyboardType(.phonePad)
                        .focused($isAnyFieldFocused)
                }
                .padding(16)
                .background(FOATheme.cardBackground)
                .clipShape(.rect(cornerRadius: 12))

                requiredField(icon: "envelope.fill", placeholder: "Best Contact Email *", text: $contactEmail)
                    .textContentType(.emailAddress)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .focused($isAnyFieldFocused)

                requiredPickerField(icon: "mappin.circle.fill", title: "State *", selection: $selectedState) {
                    Text("Select State").tag("")
                    ForEach(usStates, id: \.self) { state in
                        Text(state).tag(state)
                    }
                }

                requiredField(icon: "building.columns.fill", placeholder: "High School *", text: $highSchool)
                    .focused($isAnyFieldFocused)

                requiredPickerField(icon: "graduationcap.fill", title: "Graduation Year *", selection: $graduationYear) {
                    Text("Select Year").tag("")
                    ForEach(graduationYears, id: \.self) { year in
                        Text(year).tag(year)
                    }
                }
            }
        }
    }

    private var lacrosseInfoSection: some View {
        VStack(spacing: 4) {
            sectionHeader("Lacrosse Info")

            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    Image(systemName: "shield.fill")
                        .foregroundStyle(FOATheme.gold)
                        .frame(width: 24)

                    TextField("Club Team", text: $clubTeam)
                        .foregroundStyle(.white)
                        .focused($isAnyFieldFocused)
                }
                .padding(16)
                .background(FOATheme.cardBackground)
                .clipShape(.rect(cornerRadius: 12))

                requiredPickerField(icon: "person.2.fill", title: "FOA Coach", selection: $foaCoach) {
                    Text("Select Coach").tag("")
                    ForEach(foaCoaches, id: \.self) { coach in
                        Text(coach).tag(coach)
                    }
                }
            }
        }
    }

    private var highlightTapesSection: some View {
        VStack(spacing: 4) {
            sectionHeader("Highlight Tapes (Optional)")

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
                            .focused($isAnyFieldFocused)
                    }
                    .padding(16)
                    .background(FOATheme.cardBackground)
                    .clipShape(.rect(cornerRadius: 12))
                }
            }
        }
    }

    private var saveButton: some View {
        VStack(spacing: 8) {
            if showValidationError {
                Text("Please fill out all required fields marked with *")
                    .font(.caption)
                    .foregroundStyle(.red)
                    .transition(.opacity)
            }

            if showSyncError {
                Text("Profile failed to sync. Please check your connection and try again.")
                    .font(.caption)
                    .foregroundStyle(.red)
                    .transition(.opacity)
            }

            Button {
                isAnyFieldFocused = false
                if isFormValid {
                    saveAndComplete()
                } else {
                    withAnimation { showValidationError = true }
                }
            } label: {
                HStack(spacing: 8) {
                    if isSaving {
                        ProgressView()
                            .tint(.black)
                    }
                    Text("Save & Get Started")
                        .fontWeight(.bold)
                }
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(FOATheme.gold)
                .clipShape(.rect(cornerRadius: 14))
            }
            .disabled(isSaving)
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

    private func requiredField(icon: String, placeholder: String, text: Binding<String>) -> some View {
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
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(
                    showValidationError && text.wrappedValue.trimmingCharacters(in: .whitespaces).isEmpty ? .red.opacity(0.6) : .clear,
                    lineWidth: 1.5
                )
        )
    }

    private func requiredPickerField<Content: View>(icon: String, title: String, selection: Binding<String>, @ViewBuilder content: () -> Content) -> some View {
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
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(
                    showValidationError && title.contains("*") && selection.wrappedValue.isEmpty ? .red.opacity(0.6) : .clear,
                    lineWidth: 1.5
                )
        )
    }

    private func prefillFromSignUp() {
        let p = storageService.profile
        if firstName.isEmpty { firstName = p.firstName }
        if lastName.isEmpty { lastName = p.lastName }
        if cellPhone.isEmpty { cellPhone = p.cellPhone }
        if contactEmail.isEmpty { contactEmail = p.email.isEmpty ? authService.currentUserEmail : p.email }
        if selectedState.isEmpty { selectedState = p.state }
        if highSchool.isEmpty { highSchool = p.highSchool }
        if clubTeam.isEmpty { clubTeam = p.clubTeam }
        if graduationYear.isEmpty { graduationYear = p.graduationYear }
    }

    private func saveAndComplete() {
        isSaving = true
        var profile = storageService.profile
        profile.firstName = firstName.trimmingCharacters(in: .whitespaces)
        profile.lastName = lastName.trimmingCharacters(in: .whitespaces)
        profile.email = authService.currentUserEmail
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

        Task {
            await supabaseService.syncPlayerProfile(
                email: authService.currentUserEmail,
                profile: profile
            )

            if supabaseService.errorMessage != nil {
                showSyncError = true
                isSaving = false
                return
            }

            if !selectedState.isEmpty {
                await pushService.registerDeviceWithBackend(
                    email: authService.currentUserEmail,
                    state: selectedState
                )
            }

            isSaving = false
            onComplete()
        }
    }
}
