import SwiftUI

struct SignUpView: View {
    let authService: AuthService
    let storageService: StorageService
    let supabaseService: SupabaseService
    var onSignUpComplete: () -> Void
    var onSwitchToSignIn: () -> Void

    @State private var email: String = ""
    @State private var password: String = ""
    @State private var confirmPassword: String = ""
    @State private var firstName: String = ""
    @State private var lastName: String = ""
    @State private var cellPhone: String = ""
    @State private var selectedState: String = ""
    @State private var highSchool: String = ""
    @State private var clubTeam: String = ""
    @State private var graduationYear: String = ""
    @State private var currentStep: Int = 0
    @State private var showPassword: Bool = false
    @State private var localError: String?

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
        ZStack {
            FOATheme.background.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 32) {
                    headerSection

                    stepIndicator

                    if currentStep == 0 {
                        accountStep
                    } else {
                        profileStep
                    }

                    if let error = localError ?? authService.errorMessage {
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                    }

                    actionButton

                    if currentStep == 0 {
                        signInLink
                    } else {
                        Button {
                            withAnimation(.spring(duration: 0.4)) {
                                currentStep = 0
                                localError = nil
                                authService.errorMessage = nil
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "arrow.left")
                                Text("Back")
                            }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(FOATheme.gold)
                        }
                    }
                }
                .padding()
                .padding(.top, 20)
            }
        }
        .preferredColorScheme(.dark)
    }

    private var headerSection: some View {
        VStack(spacing: 12) {
            Image(systemName: "figure.lacrosse")
                .font(.system(size: 48))
                .foregroundStyle(FOATheme.gold)

            Text("Join FaceOff Academy")
                .font(.title2.bold())
                .foregroundStyle(.white)

            Text(currentStep == 0 ? "Create your account" : "Tell us about yourself")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var stepIndicator: some View {
        HStack(spacing: 8) {
            ForEach(0..<2, id: \.self) { step in
                Capsule()
                    .fill(step <= currentStep ? FOATheme.gold : .white.opacity(0.15))
                    .frame(height: 4)
                    .animation(.spring(duration: 0.3), value: currentStep)
            }
        }
        .padding(.horizontal, 40)
    }

    private var accountStep: some View {
        VStack(spacing: 16) {
            formField(icon: "person.fill", placeholder: "First Name", text: $firstName)
                .textContentType(.givenName)
                .autocorrectionDisabled()

            formField(icon: "person.fill", placeholder: "Last Name", text: $lastName)
                .textContentType(.familyName)
                .autocorrectionDisabled()

            formField(icon: "envelope.fill", placeholder: "Email Address", text: $email)
                .textContentType(.emailAddress)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()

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
                .textContentType(.newPassword)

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

            HStack(spacing: 12) {
                Image(systemName: "lock.fill")
                    .foregroundStyle(FOATheme.gold)
                    .frame(width: 24)

                SecureField("Confirm Password", text: $confirmPassword)
                    .foregroundStyle(.white)
                    .textContentType(.newPassword)
            }
            .padding(16)
            .background(FOATheme.cardBackground)
            .clipShape(.rect(cornerRadius: 12))
        }
    }

    private var profileStep: some View {
        VStack(spacing: 16) {
            formField(icon: "phone.fill", placeholder: "Cell Phone", text: $cellPhone)
                .textContentType(.telephoneNumber)
                .keyboardType(.phonePad)

            HStack(spacing: 12) {
                Image(systemName: "mappin.circle.fill")
                    .foregroundStyle(FOATheme.gold)
                    .frame(width: 24)

                Picker("State", selection: $selectedState) {
                    Text("Select State").tag("")
                    ForEach(usStates, id: \.self) { state in
                        Text(state).tag(state)
                    }
                }
                .tint(selectedState.isEmpty ? .secondary : FOATheme.gold)

                Spacer()
            }
            .padding(16)
            .background(FOATheme.cardBackground)
            .clipShape(.rect(cornerRadius: 12))

            formField(icon: "building.columns.fill", placeholder: "High School", text: $highSchool)
                .autocorrectionDisabled()

            formField(icon: "shield.fill", placeholder: "Club Team", text: $clubTeam)
                .autocorrectionDisabled()

            HStack(spacing: 12) {
                Image(systemName: "graduationcap.fill")
                    .foregroundStyle(FOATheme.gold)
                    .frame(width: 24)

                Picker("Graduation Year", selection: $graduationYear) {
                    Text("Graduation Year").tag("")
                    ForEach(graduationYears, id: \.self) { year in
                        Text(year).tag(year)
                    }
                }
                .tint(graduationYear.isEmpty ? .secondary : FOATheme.gold)

                Spacer()
            }
            .padding(16)
            .background(FOATheme.cardBackground)
            .clipShape(.rect(cornerRadius: 12))
        }
    }

    private func formField(icon: String, placeholder: String, text: Binding<String>) -> some View {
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

    private var actionButton: some View {
        Button {
            handleAction()
        } label: {
            HStack(spacing: 8) {
                if authService.isLoading {
                    ProgressView()
                        .tint(.black)
                } else {
                    Text(currentStep == 0 ? "Continue" : "Create Account")
                        .fontWeight(.semibold)
                    Image(systemName: currentStep == 0 ? "arrow.right" : "checkmark")
                        .font(.subheadline.bold())
                }
            }
            .foregroundStyle(.black)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(authService.isLoading ? FOATheme.gold.opacity(0.6) : FOATheme.gold)
            .clipShape(.capsule)
        }
        .disabled(authService.isLoading)
        .sensoryFeedback(.impact(weight: .medium), trigger: currentStep)
    }

    private var signInLink: some View {
        HStack(spacing: 4) {
            Text("Already have an account?")
                .foregroundStyle(.secondary)
            Button("Sign In") {
                onSwitchToSignIn()
            }
            .foregroundStyle(FOATheme.gold)
            .fontWeight(.semibold)
        }
        .font(.subheadline)
    }

    private func handleAction() {
        localError = nil
        authService.errorMessage = nil

        if currentStep == 0 {
            guard !firstName.trimmingCharacters(in: .whitespaces).isEmpty else {
                localError = "Please enter your first name."
                return
            }
            guard !lastName.trimmingCharacters(in: .whitespaces).isEmpty else {
                localError = "Please enter your last name."
                return
            }
            guard !email.trimmingCharacters(in: .whitespaces).isEmpty else {
                localError = "Please enter your email address."
                return
            }
            guard password.count >= 6 else {
                localError = "Password must be at least 6 characters."
                return
            }
            guard password == confirmPassword else {
                localError = "Passwords do not match."
                return
            }
            withAnimation(.spring(duration: 0.4)) {
                currentStep = 1
            }
        } else {
            guard !cellPhone.trimmingCharacters(in: .whitespaces).isEmpty else {
                localError = "Please enter your cell phone number."
                return
            }
            guard !selectedState.isEmpty else {
                localError = "Please select your state."
                return
            }
            guard !highSchool.trimmingCharacters(in: .whitespaces).isEmpty else {
                localError = "Please enter your high school."
                return
            }
            guard !graduationYear.isEmpty else {
                localError = "Please select your graduation year."
                return
            }

            Task {
                let success = await authService.signUp(email: email, password: password)
                if success {
                    var profile = UserProfile()
                    profile.firstName = firstName.trimmingCharacters(in: .whitespaces)
                    profile.lastName = lastName.trimmingCharacters(in: .whitespaces)
                    profile.email = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                    profile.cellPhone = cellPhone.trimmingCharacters(in: .whitespaces)
                    profile.state = selectedState
                    profile.highSchool = highSchool.trimmingCharacters(in: .whitespaces)
                    profile.clubTeam = clubTeam.trimmingCharacters(in: .whitespaces)
                    profile.graduationYear = graduationYear
                    storageService.saveProfile(profile)
                    Task {
                        await supabaseService.syncPlayerProfile(
                            email: profile.email,
                            profile: profile
                        )
                    }
                    onSignUpComplete()
                }
            }
        }
    }
}
