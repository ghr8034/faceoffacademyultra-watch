import SwiftUI

struct NotificationAdminView: View {
    let pushService: PushNotificationService
    @State private var selectedState: String = ""
    @State private var selectedCity: String = ""
    @State private var notificationTitle: String = "FaceOff Academy is Coming!"
    @State private var notificationBody: String = ""
    @State private var adminKey: String = ""
    @State private var isSending: Bool = false
    @State private var resultMessage: String?
    @State private var resultSuccess: Bool = false
    @State private var registeredStates: [String: Int] = [:]
    @State private var registeredCities: [String: [String: Int]] = [:]
    @State private var isLoadingStates: Bool = false
    @State private var targetByCity: Bool = false
    @Environment(\.dismiss) private var dismiss

    private let usStates = [
        "AL", "AK", "AZ", "AR", "CA", "CO", "CT", "DE", "FL", "GA",
        "HI", "ID", "IL", "IN", "IA", "KS", "KY", "LA", "ME", "MD",
        "MA", "MI", "MN", "MS", "MO", "MT", "NE", "NV", "NH", "NJ",
        "NM", "NY", "NC", "ND", "OH", "OK", "OR", "PA", "RI", "SC",
        "SD", "TN", "TX", "UT", "VT", "VA", "WA", "WV", "WI", "WY"
    ]

    private let stateNames: [String: String] = [
        "AL": "Alabama", "AK": "Alaska", "AZ": "Arizona", "AR": "Arkansas",
        "CA": "California", "CO": "Colorado", "CT": "Connecticut", "DE": "Delaware",
        "FL": "Florida", "GA": "Georgia", "HI": "Hawaii", "ID": "Idaho",
        "IL": "Illinois", "IN": "Indiana", "IA": "Iowa", "KS": "Kansas",
        "KY": "Kentucky", "LA": "Louisiana", "ME": "Maine", "MD": "Maryland",
        "MA": "Massachusetts", "MI": "Michigan", "MN": "Minnesota", "MS": "Mississippi",
        "MO": "Missouri", "MT": "Montana", "NE": "Nebraska", "NV": "Nevada",
        "NH": "New Hampshire", "NJ": "New Jersey", "NM": "New Mexico", "NY": "New York",
        "NC": "North Carolina", "ND": "North Dakota", "OH": "Ohio", "OK": "Oklahoma",
        "OR": "Oregon", "PA": "Pennsylvania", "RI": "Rhode Island", "SC": "South Carolina",
        "SD": "South Dakota", "TN": "Tennessee", "TX": "Texas", "UT": "Utah",
        "VT": "Vermont", "VA": "Virginia", "WA": "Washington", "WV": "West Virginia",
        "WI": "Wisconsin", "WY": "Wyoming"
    ]

    private var citiesForSelectedState: [String: Int] {
        guard !selectedState.isEmpty else { return [:] }
        return registeredCities[selectedState] ?? [:]
    }

    var body: some View {
        NavigationStack {
            ZStack {
                FOATheme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 24) {
                        headerSection
                        locationTargetingSection
                        messageSection
                        adminSection

                        if !registeredStates.isEmpty {
                            registeredDevicesSection
                        }

                        sendButton

                        if let _ = resultMessage {
                            resultBanner
                        }
                    }
                    .padding()
                }
            }
            .preferredColorScheme(.dark)
            .navigationTitle("Send Notification")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close") { dismiss() }
                        .foregroundStyle(FOATheme.gold)
                }
            }
            .task {
                isLoadingStates = true
                async let statesTask = pushService.fetchRegisteredStates()
                async let citiesTask = pushService.fetchRegisteredCities()
                registeredStates = await statesTask
                registeredCities = await citiesTask
                isLoadingStates = false
            }
        }
    }

    private var headerSection: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(FOATheme.gold.opacity(0.15))
                    .frame(width: 80, height: 80)

                Image(systemName: "megaphone.fill")
                    .font(.system(size: 32))
                    .foregroundStyle(FOATheme.gold)
            }

            Text("Notify Players by Location")
                .font(.title3.bold())
                .foregroundStyle(.white)

            Text("Send push notifications to FaceOff Academy players by state or city.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    private var locationTargetingSection: some View {
        VStack(spacing: 4) {
            sectionHeader("Target Location")

            HStack(spacing: 12) {
                Image(systemName: "mappin.and.ellipse")
                    .foregroundStyle(FOATheme.gold)
                    .frame(width: 24)

                Picker("State", selection: $selectedState) {
                    Text("Select a State").tag("")
                    ForEach(usStates, id: \.self) { code in
                        HStack {
                            Text(stateNames[code] ?? code)
                            if let count = registeredStates[code] {
                                Text("(\(count))")
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .tag(code)
                    }
                }
                .tint(FOATheme.gold)

                Spacer()
            }
            .padding(16)
            .background(FOATheme.cardBackground)
            .clipShape(.rect(cornerRadius: 12))
            .onChange(of: selectedState) { _, _ in
                selectedCity = ""
            }

            if !selectedState.isEmpty {
                let stateCount = registeredStates[selectedState] ?? 0

                HStack(spacing: 12) {
                    Image(systemName: "building.2.fill")
                        .foregroundStyle(FOATheme.gold)
                        .frame(width: 24)

                    Toggle("Target Specific City", isOn: $targetByCity)
                        .tint(FOATheme.gold)
                        .foregroundStyle(.white)
                }
                .padding(16)
                .background(FOATheme.cardBackground)
                .clipShape(.rect(cornerRadius: 12))

                if targetByCity {
                    if citiesForSelectedState.isEmpty {
                        HStack(spacing: 8) {
                            Image(systemName: "info.circle")
                                .foregroundStyle(.secondary)
                            Text("No city data available for \(stateNames[selectedState] ?? selectedState). Users need to enable location services.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(FOATheme.cardBackground)
                        .clipShape(.rect(cornerRadius: 12))
                    } else {
                        HStack(spacing: 12) {
                            Image(systemName: "mappin.circle.fill")
                                .foregroundStyle(FOATheme.gold)
                                .frame(width: 24)

                            Picker("City", selection: $selectedCity) {
                                Text("Select a City").tag("")
                                ForEach(citiesForSelectedState.sorted(by: { $0.key < $1.key }), id: \.key) { city, count in
                                    Text("\(city) (\(count))").tag(city)
                                }
                            }
                            .tint(FOATheme.gold)

                            Spacer()
                        }
                        .padding(16)
                        .background(FOATheme.cardBackground)
                        .clipShape(.rect(cornerRadius: 12))
                    }
                }

                HStack(spacing: 6) {
                    Image(systemName: "person.2.fill")
                        .font(.caption)

                    if targetByCity && !selectedCity.isEmpty {
                        let cityCount = citiesForSelectedState[selectedCity] ?? 0
                        Text("\(cityCount) device\(cityCount == 1 ? "" : "s") in \(selectedCity), \(stateNames[selectedState] ?? selectedState)")
                            .font(.caption)
                    } else {
                        Text("\(stateCount) device\(stateCount == 1 ? "" : "s") in \(stateNames[selectedState] ?? selectedState)")
                            .font(.caption)
                    }
                }
                .foregroundStyle(stateCount > 0 ? FOATheme.gold : .secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 4)
            }
        }
    }

    private var messageSection: some View {
        VStack(spacing: 4) {
            sectionHeader("Notification Content")

            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    Image(systemName: "textformat")
                        .foregroundStyle(FOATheme.gold)
                        .frame(width: 24)

                    TextField("Notification Title", text: $notificationTitle)
                        .foregroundStyle(.white)
                }
                .padding(16)
                .background(FOATheme.cardBackground)
                .clipShape(.rect(cornerRadius: 12))

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 12) {
                        Image(systemName: "text.alignleft")
                            .foregroundStyle(FOATheme.gold)
                            .frame(width: 24)
                            .frame(maxHeight: .infinity, alignment: .top)
                            .padding(.top, 4)

                        TextField("Message body...", text: $notificationBody, axis: .vertical)
                            .foregroundStyle(.white)
                            .lineLimit(3...6)
                    }
                }
                .padding(16)
                .background(FOATheme.cardBackground)
                .clipShape(.rect(cornerRadius: 12))
            }

            if !selectedState.isEmpty && !notificationBody.isEmpty {
                previewCard
            }
        }
    }

    private var previewCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: "eye.fill")
                    .font(.caption2)
                Text("Preview")
                    .font(.caption2.bold())
            }
            .foregroundStyle(FOATheme.gold.opacity(0.7))
            .padding(.leading, 4)

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Image(systemName: "figure.lacrosse")
                        .font(.caption)
                        .foregroundStyle(FOATheme.gold)
                        .frame(width: 20, height: 20)
                        .background(FOATheme.gold.opacity(0.2))
                        .clipShape(.rect(cornerRadius: 4))

                    Text("FaceOff Academy")
                        .font(.caption2)
                        .foregroundStyle(.secondary)

                    Spacer()

                    Text("now")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                Text(notificationTitle)
                    .font(.subheadline.bold())
                    .foregroundStyle(.white)

                Text(notificationBody)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            .padding(12)
            .background(.ultraThinMaterial)
            .clipShape(.rect(cornerRadius: 16))
        }
        .padding(.top, 4)
    }

    private var adminSection: some View {
        VStack(spacing: 4) {
            sectionHeader("Admin Authentication")

            HStack(spacing: 12) {
                Image(systemName: "key.fill")
                    .foregroundStyle(FOATheme.gold)
                    .frame(width: 24)

                SecureField("Admin Key", text: $adminKey)
                    .foregroundStyle(.white)
            }
            .padding(16)
            .background(FOATheme.cardBackground)
            .clipShape(.rect(cornerRadius: 12))
        }
    }

    private var registeredDevicesSection: some View {
        VStack(spacing: 4) {
            sectionHeader("Registered Devices by State")

            LazyVGrid(columns: [
                GridItem(.adaptive(minimum: 70), spacing: 8)
            ], spacing: 8) {
                ForEach(registeredStates.sorted(by: { $0.key < $1.key }), id: \.key) { state, count in
                    VStack(spacing: 4) {
                        Text(state)
                            .font(.caption.bold())
                            .foregroundStyle(selectedState == state ? .black : FOATheme.gold)
                        Text("\(count)")
                            .font(.caption2)
                            .foregroundStyle(selectedState == state ? .black.opacity(0.7) : .secondary)

                        if let cities = registeredCities[state], !cities.isEmpty {
                            Image(systemName: "mappin.circle.fill")
                                .font(.system(size: 8))
                                .foregroundStyle(selectedState == state ? .black.opacity(0.5) : FOATheme.gold.opacity(0.5))
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(selectedState == state ? FOATheme.gold : FOATheme.cardBackground)
                    .clipShape(.rect(cornerRadius: 8))
                    .onTapGesture {
                        selectedState = state
                    }
                }
            }

            if !selectedState.isEmpty, let cities = registeredCities[selectedState], !cities.isEmpty {
                VStack(spacing: 4) {
                    HStack {
                        Text("Cities in \(stateNames[selectedState] ?? selectedState)")
                            .font(.caption.bold())
                            .foregroundStyle(FOATheme.gold)
                        Spacer()
                    }
                    .padding(.top, 8)

                    ForEach(cities.sorted(by: { $0.value > $1.value }), id: \.key) { city, count in
                        HStack {
                            Image(systemName: "mappin")
                                .font(.caption2)
                                .foregroundStyle(FOATheme.gold.opacity(0.7))
                            Text(city)
                                .font(.caption)
                                .foregroundStyle(.white)
                            Spacer()
                            Text("\(count) device\(count == 1 ? "" : "s")")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(selectedCity == city ? FOATheme.gold.opacity(0.15) : FOATheme.cardBackground)
                        .clipShape(.rect(cornerRadius: 8))
                        .onTapGesture {
                            targetByCity = true
                            selectedCity = city
                        }
                    }
                }
            }
        }
    }

    private var sendButton: some View {
        Button {
            Task {
                await sendNotification()
            }
        } label: {
            HStack(spacing: 10) {
                if isSending {
                    ProgressView()
                        .tint(.black)
                } else {
                    Image(systemName: "paperplane.fill")
                        .font(.title3)
                }
                Text(isSending ? "Sending..." : "Send Notification")
                    .font(.headline)
            }
            .foregroundStyle(.black)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(canSend ? FOATheme.gold : FOATheme.gold.opacity(0.3))
            .clipShape(.capsule)
        }
        .disabled(!canSend || isSending)
        .sensoryFeedback(.impact(weight: .medium), trigger: isSending)
        .padding(.top, 8)
    }

    @ViewBuilder
    private var resultBanner: some View {
        if let resultMessage {
            HStack(spacing: 10) {
                Image(systemName: resultSuccess ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .foregroundStyle(resultSuccess ? .green : .orange)

                Text(resultMessage)
                    .font(.subheadline)
                    .foregroundStyle(.white)

                Spacer()
            }
            .padding(16)
            .background(resultSuccess ? Color.green.opacity(0.15) : Color.orange.opacity(0.15))
            .clipShape(.rect(cornerRadius: 12))
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    private var canSend: Bool {
        !selectedState.isEmpty && !notificationTitle.isEmpty && !notificationBody.isEmpty && !adminKey.isEmpty
    }

    private func sendNotification() async {
        isSending = true
        resultMessage = nil

        let cityTarget = targetByCity ? selectedCity : ""

        let result = await pushService.sendNotificationToState(
            state: selectedState,
            title: notificationTitle,
            body: notificationBody,
            adminKey: adminKey,
            city: cityTarget
        )

        withAnimation(.spring(duration: 0.4)) {
            resultSuccess = result.success
            resultMessage = result.message
        }
        isSending = false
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
}
