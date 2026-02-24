import SwiftUI

struct NotificationAdminView: View {
    let pushService: PushNotificationService
    @State private var selectedStates: Set<String> = []
    @State private var notificationTitle: String = "FaceOff Academy is Coming!"
    @State private var notificationBody: String = ""
    @State private var adminKey: String = ""
    @State private var isSending: Bool = false
    @State private var resultMessage: String?
    @State private var resultSuccess: Bool = false
    @State private var registeredStates: [String: Int] = [:]
    @State private var isLoadingStates: Bool = false
    @State private var showStatePicker: Bool = false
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

    private let regions: [(name: String, icon: String, states: [String])] = [
        ("Northeast", "building.2.fill", ["CT", "DE", "ME", "MD", "MA", "NH", "NJ", "NY", "PA", "RI", "VT"]),
        ("Southeast", "sun.max.fill", ["AL", "AR", "FL", "GA", "KY", "LA", "MS", "NC", "SC", "TN", "VA", "WV"]),
        ("Midwest", "leaf.fill", ["IL", "IN", "IA", "KS", "MI", "MN", "MO", "NE", "ND", "OH", "SD", "WI"]),
        ("West", "mountain.2.fill", ["AZ", "CA", "CO", "HI", "ID", "MT", "NV", "NM", "OK", "OR", "TX", "UT", "WA", "WY"]),
        ("Lacrosse Hotbeds", "flame.fill", ["MD", "NY", "NJ", "VA", "CT", "MA", "PA", "NC", "FL", "CO"])
    ]

    private var totalSelectedDevices: Int {
        selectedStates.reduce(0) { $0 + (registeredStates[$1] ?? 0) }
    }

    private var totalRegisteredDevices: Int {
        registeredStates.values.reduce(0, +)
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
                        sendButton

                        if let _ = resultMessage {
                            resultBanner
                        }
                    }
                    .padding()
                }
            }
            .preferredColorScheme(.dark)
            .navigationTitle("Location Announcements")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close") { dismiss() }
                        .foregroundStyle(FOATheme.gold)
                }
            }
            .sheet(isPresented: $showStatePicker) {
                statePickerSheet
            }
            .task {
                isLoadingStates = true
                registeredStates = await pushService.fetchRegisteredStates()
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

                Image(systemName: "location.fill.viewfinder")
                    .font(.system(size: 32))
                    .foregroundStyle(FOATheme.gold)
            }

            Text("Location Announcements")
                .font(.title3.bold())
                .foregroundStyle(.white)

            Text("Send targeted push notifications to players by state or region for events, sales, and more.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    private var locationTargetingSection: some View {
        VStack(spacing: 12) {
            sectionHeader("Target Audience", count: totalSelectedDevices)

            quickSelectRow

            regionButtons

            if !selectedStates.isEmpty {
                selectedStatesChips
            }

            Button {
                showStatePicker = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "map.fill")
                        .foregroundStyle(FOATheme.gold)
                        .frame(width: 24)

                    Text(selectedStates.isEmpty ? "Pick States..." : "\(selectedStates.count) state\(selectedStates.count == 1 ? "" : "s") selected")
                        .foregroundStyle(selectedStates.isEmpty ? Color.secondary : Color.white)

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .padding(16)
                .background(FOATheme.cardBackground)
                .clipShape(.rect(cornerRadius: 12))
            }

            if !selectedStates.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "person.2.fill")
                        .font(.caption)
                    Text("\(totalSelectedDevices) device\(totalSelectedDevices == 1 ? "" : "s") across \(selectedStates.count) state\(selectedStates.count == 1 ? "" : "s")")
                        .font(.caption)
                }
                .foregroundStyle(totalSelectedDevices > 0 ? FOATheme.gold : .secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 4)
            }
        }
    }

    private var quickSelectRow: some View {
        HStack(spacing: 8) {
            quickActionButton(title: "All States", icon: "globe.americas.fill") {
                withAnimation(Animation.easeInOut(duration: 0.25)) {
                    if selectedStates.count == usStates.count {
                        selectedStates.removeAll()
                    } else {
                        selectedStates = Set(usStates)
                    }
                }
            }

            quickActionButton(title: "With Devices", icon: "antenna.radiowaves.left.and.right") {
                withAnimation(Animation.easeInOut(duration: 0.25)) {
                    selectedStates = Set(registeredStates.keys)
                }
            }

            quickActionButton(title: "Clear", icon: "xmark.circle") {
                withAnimation(Animation.easeInOut(duration: 0.25)) {
                    selectedStates.removeAll()
                }
            }
        }
    }

    private func quickActionButton(title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.subheadline)
                Text(title)
                    .font(.caption2.bold())
            }
            .foregroundStyle(FOATheme.gold)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(FOATheme.gold.opacity(0.1))
            .clipShape(.rect(cornerRadius: 10))
        }
    }

    private var regionButtons: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(regions, id: \.name) { region in
                    let regionSet = Set(region.states)
                    let isFullySelected = regionSet.isSubset(of: selectedStates)

                    Button {
                        withAnimation(Animation.easeInOut(duration: 0.25)) {
                            if isFullySelected {
                                selectedStates.subtract(regionSet)
                            } else {
                                selectedStates.formUnion(regionSet)
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: region.icon)
                                .font(.caption2)
                            Text(region.name)
                                .font(.caption.bold())

                            let deviceCount = region.states.reduce(0) { $0 + (registeredStates[$1] ?? 0) }
                            if deviceCount > 0 {
                                Text("(\(deviceCount))")
                                    .font(.caption2)
                                    .foregroundStyle(isFullySelected ? .black.opacity(0.6) : .secondary)
                            }
                        }
                        .foregroundStyle(isFullySelected ? .black : FOATheme.gold)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(isFullySelected ? FOATheme.gold : FOATheme.cardBackground)
                        .clipShape(.capsule)
                    }
                }
            }
        }
        .contentMargins(.horizontal, 0)
    }

    private var selectedStatesChips: some View {
        let sortedStates = selectedStates.sorted()
        return LazyVGrid(columns: [GridItem(.adaptive(minimum: 60), spacing: 6)], spacing: 6) {
            ForEach(sortedStates, id: \.self) { state in
                Button {
                    withAnimation(Animation.easeInOut(duration: 0.2)) {
                        _ = selectedStates.remove(state)
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(state)
                            .font(.caption.bold())
                        if let count = registeredStates[state] {
                            Text("\(count)")
                                .font(.caption2)
                                .foregroundStyle(.black.opacity(0.6))
                        }
                        Image(systemName: "xmark")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(.black.opacity(0.5))
                    }
                    .foregroundStyle(.black)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(FOATheme.gold)
                    .clipShape(.capsule)
                }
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

            if !selectedStates.isEmpty && !notificationBody.isEmpty {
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
                Text(isSending ? "Sending..." : "Send to \(selectedStates.count) State\(selectedStates.count == 1 ? "" : "s")")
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
        !selectedStates.isEmpty && !notificationTitle.isEmpty && !notificationBody.isEmpty && !adminKey.isEmpty
    }

    private func sendNotification() async {
        isSending = true
        resultMessage = nil

        let states = Array(selectedStates)

        let result = await pushService.sendNotificationToMultipleStates(
            states: states,
            title: notificationTitle,
            body: notificationBody,
            adminKey: adminKey
        )

        withAnimation(Animation.easeInOut(duration: 0.35)) {
            resultSuccess = result.success
            resultMessage = result.message
        }
        isSending = false
    }

    private func sectionHeader(_ title: String, count: Int? = nil) -> some View {
        HStack {
            Text(title)
                .font(.headline)
                .foregroundStyle(.white)
            Spacer()
            if let count, count > 0 {
                Text("\(count) devices")
                    .font(.caption)
                    .foregroundStyle(FOATheme.gold)
            }
        }
        .padding(.bottom, 8)
    }

    private var statePickerSheet: some View {
        NavigationStack {
            ZStack {
                FOATheme.background.ignoresSafeArea()

                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 8)], spacing: 8) {
                        ForEach(usStates, id: \.self) { code in
                            let isSelected = selectedStates.contains(code)
                            let deviceCount = registeredStates[code] ?? 0

                            Button {
                                withAnimation(Animation.easeInOut(duration: 0.2)) {
                                    if isSelected {
                                        selectedStates.remove(code)
                                    } else {
                                        selectedStates.insert(code)
                                    }
                                }
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(isSelected ? FOATheme.gold : .secondary)
                                        .font(.body)

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(stateNames[code] ?? code)
                                            .font(.subheadline.bold())
                                            .foregroundStyle(isSelected ? .white : .secondary)
                                            .lineLimit(1)

                                        if deviceCount > 0 {
                                            Text("\(deviceCount) device\(deviceCount == 1 ? "" : "s")")
                                                .font(.caption2)
                                                .foregroundStyle(isSelected ? FOATheme.gold : .secondary)
                                        }
                                    }

                                    Spacer()
                                }
                                .padding(12)
                                .background(isSelected ? FOATheme.gold.opacity(0.15) : FOATheme.cardBackground)
                                .clipShape(.rect(cornerRadius: 10))
                            }
                        }
                    }
                    .padding()
                }
            }
            .preferredColorScheme(.dark)
            .navigationTitle("Select States")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(selectedStates.count == usStates.count ? "Deselect All" : "Select All") {
                        withAnimation(Animation.easeInOut(duration: 0.25)) {
                            if selectedStates.count == usStates.count {
                                selectedStates.removeAll()
                            } else {
                                selectedStates = Set(usStates)
                            }
                        }
                    }
                    .foregroundStyle(FOATheme.gold)
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { showStatePicker = false }
                        .fontWeight(.semibold)
                        .foregroundStyle(FOATheme.gold)
                }
            }
        }
    }
}
