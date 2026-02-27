import SwiftUI

struct InAppMessageAdminView: View {
    let messageService: InAppMessageService
    @State private var showComposer: Bool = false
    @State private var title: String = ""
    @State private var messageBody: String = ""
    @State private var selectedStates: Set<String> = []
    @State private var messageType: String = "announcement"
    @State private var actionUrl: String = ""
    @State private var hasExpiry: Bool = false
    @State private var expiresAt: Date = Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date()
    @State private var isSending: Bool = false
    @State private var showStatePicker: Bool = false
    @State private var resultMessage: String?
    @State private var resultSuccess: Bool = false

    private let messageTypes = [
        ("announcement", "megaphone.fill", "Announcement"),
        ("promo", "tag.fill", "Promo / Discount"),
        ("event", "calendar.badge.clock", "Event / Training"),
        ("product", "shippingbox.fill", "Product Drop")
    ]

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

    var body: some View {
        ZStack {
            FOATheme.background.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 20) {
                    composerCard
                    existingMessagesSection
                }
                .padding()
            }
        }
        .sheet(isPresented: $showStatePicker) {
            statePickerSheet
        }
        .task {
            await messageService.fetchAllMessages()
        }
    }

    private var composerCard: some View {
        VStack(spacing: 16) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(FOATheme.gold.opacity(0.15))
                        .frame(width: 44, height: 44)
                    Image(systemName: "bubble.left.and.text.bubble.right.fill")
                        .font(.body)
                        .foregroundStyle(FOATheme.gold)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("In-App Messages")
                        .font(.headline)
                        .foregroundStyle(.white)
                    Text("Target players by state — no push required")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }

            messageTypeSelector

            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    Image(systemName: "textformat")
                        .foregroundStyle(FOATheme.gold)
                        .frame(width: 24)
                    TextField("Message Title", text: $title)
                        .foregroundStyle(.white)
                }
                .padding(14)
                .background(FOATheme.cardBackground)
                .clipShape(.rect(cornerRadius: 12))

                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "text.alignleft")
                        .foregroundStyle(FOATheme.gold)
                        .frame(width: 24)
                        .padding(.top, 4)
                    TextField("Message body...", text: $messageBody, axis: .vertical)
                        .foregroundStyle(.white)
                        .lineLimit(3...6)
                }
                .padding(14)
                .background(FOATheme.cardBackground)
                .clipShape(.rect(cornerRadius: 12))

                HStack(spacing: 12) {
                    Image(systemName: "link")
                        .foregroundStyle(FOATheme.gold)
                        .frame(width: 24)
                    TextField("Action URL (optional)", text: $actionUrl)
                        .foregroundStyle(.white)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.URL)
                }
                .padding(14)
                .background(FOATheme.cardBackground)
                .clipShape(.rect(cornerRadius: 12))
            }

            stateTargetingSection

            expirySection

            if !title.isEmpty && !messageBody.isEmpty {
                messagePreview
            }

            Button {
                Task { await sendMessage() }
            } label: {
                HStack(spacing: 10) {
                    if isSending {
                        ProgressView().tint(.black)
                    } else {
                        Image(systemName: "paperplane.fill")
                    }
                    Text(isSending ? "Publishing..." : selectedStates.isEmpty ? "Publish to All Players" : "Publish to \(selectedStates.count) State\(selectedStates.count == 1 ? "" : "s")")
                        .font(.headline)
                }
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(canSend ? FOATheme.gold : FOATheme.gold.opacity(0.3))
                .clipShape(.capsule)
            }
            .disabled(!canSend || isSending)
            .sensoryFeedback(.impact(weight: .medium), trigger: isSending)

            if let resultMessage {
                HStack(spacing: 10) {
                    Image(systemName: resultSuccess ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(resultSuccess ? .green : .orange)
                    Text(resultMessage)
                        .font(.subheadline)
                        .foregroundStyle(.white)
                    Spacer()
                }
                .padding(14)
                .background(resultSuccess ? Color.green.opacity(0.15) : Color.orange.opacity(0.15))
                .clipShape(.rect(cornerRadius: 12))
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .padding(16)
        .background(FOATheme.surfaceBackground)
        .clipShape(.rect(cornerRadius: 16))
    }

    private var messageTypeSelector: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(messageTypes, id: \.0) { type in
                    let isSelected = messageType == type.0
                    Button {
                        withAnimation(.spring(duration: 0.25)) { messageType = type.0 }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: type.1)
                                .font(.caption)
                            Text(type.2)
                                .font(.caption.bold())
                        }
                        .foregroundStyle(isSelected ? .black : FOATheme.gold)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(isSelected ? FOATheme.gold : FOATheme.cardBackground)
                        .clipShape(.capsule)
                    }
                }
            }
        }
        .contentMargins(.horizontal, 0)
    }

    private var stateTargetingSection: some View {
        VStack(spacing: 10) {
            HStack {
                Text("Target States")
                    .font(.subheadline.bold())
                    .foregroundStyle(.white)
                Spacer()
                if selectedStates.isEmpty {
                    Text("All players")
                        .font(.caption)
                        .foregroundStyle(FOATheme.gold)
                } else {
                    Text("\(selectedStates.count) selected")
                        .font(.caption)
                        .foregroundStyle(FOATheme.gold)
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(regions, id: \.name) { region in
                        let regionSet = Set(region.states)
                        let isFullySelected = regionSet.isSubset(of: selectedStates)

                        Button {
                            withAnimation(.easeInOut(duration: 0.25)) {
                                if isFullySelected {
                                    selectedStates.subtract(regionSet)
                                } else {
                                    selectedStates.formUnion(regionSet)
                                }
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: region.icon)
                                    .font(.caption2)
                                Text(region.name)
                                    .font(.caption2.bold())
                            }
                            .foregroundStyle(isFullySelected ? .black : .secondary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(isFullySelected ? FOATheme.gold : FOATheme.cardBackground)
                            .clipShape(.capsule)
                        }
                    }
                }
            }
            .contentMargins(.horizontal, 0)

            Button {
                showStatePicker = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "map.fill")
                        .foregroundStyle(FOATheme.gold)
                        .frame(width: 24)
                    Text(selectedStates.isEmpty ? "Pick Individual States..." : "\(selectedStates.sorted().joined(separator: ", "))")
                        .font(.subheadline)
                        .foregroundStyle(selectedStates.isEmpty ? Color.secondary : Color.white)
                        .lineLimit(2)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .padding(14)
                .background(FOATheme.cardBackground)
                .clipShape(.rect(cornerRadius: 12))
            }

            if !selectedStates.isEmpty {
                Button {
                    withAnimation { selectedStates.removeAll() }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.caption)
                        Text("Clear selection (send to all)")
                            .font(.caption)
                    }
                    .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var expirySection: some View {
        VStack(spacing: 8) {
            Toggle(isOn: $hasExpiry) {
                HStack(spacing: 10) {
                    Image(systemName: "clock.fill")
                        .foregroundStyle(FOATheme.gold)
                    Text("Set Expiry")
                        .font(.subheadline)
                        .foregroundStyle(.white)
                }
            }
            .tint(FOATheme.gold)
            .padding(14)
            .background(FOATheme.cardBackground)
            .clipShape(.rect(cornerRadius: 12))

            if hasExpiry {
                DatePicker("Expires", selection: $expiresAt, in: Date()..., displayedComponents: [.date, .hourAndMinute])
                    .datePickerStyle(.compact)
                    .tint(FOATheme.gold)
                    .foregroundStyle(.white)
                    .padding(14)
                    .background(FOATheme.cardBackground)
                    .clipShape(.rect(cornerRadius: 12))
            }
        }
    }

    private var messagePreview: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: "eye.fill")
                    .font(.caption2)
                Text("Preview")
                    .font(.caption2.bold())
            }
            .foregroundStyle(FOATheme.gold.opacity(0.7))
            .padding(.leading, 4)

            InAppBannerView(
                message: InAppMessage(
                    id: "preview",
                    title: title,
                    body: messageBody,
                    targetStates: selectedStates.isEmpty ? nil : Array(selectedStates),
                    messageType: messageType,
                    actionUrl: actionUrl.isEmpty ? nil : actionUrl,
                    isActive: true,
                    expiresAt: nil,
                    createdAt: nil
                ),
                onDismiss: {},
                onAction: {}
            )
        }
    }

    private var existingMessagesSection: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Active Messages")
                    .font(.headline)
                    .foregroundStyle(.white)
                Spacer()
                Text("\(messageService.messages.count) total")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if messageService.isLoading {
                ProgressView().tint(FOATheme.gold).padding(.top, 20)
            } else if messageService.messages.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "bubble.left.and.bubble.right")
                        .font(.title)
                        .foregroundStyle(.secondary)
                    Text("No messages yet")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 30)
            } else {
                ForEach(messageService.messages) { msg in
                    existingMessageRow(msg)
                }
            }
        }
    }

    private func existingMessageRow(_ msg: InAppMessage) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                let icon = messageTypes.first(where: { $0.0 == msg.messageType })?.1 ?? "megaphone.fill"
                Image(systemName: icon)
                    .font(.caption)
                    .foregroundStyle(msg.isActive ? FOATheme.gold : .secondary)

                Text(msg.title)
                    .font(.subheadline.bold())
                    .foregroundStyle(msg.isActive ? .white : .secondary)
                    .lineLimit(1)

                Spacer()

                if msg.isActive {
                    Text("LIVE")
                        .font(.caption2.bold())
                        .foregroundStyle(.green)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(.green.opacity(0.15))
                        .clipShape(.capsule)
                } else {
                    Text("OFF")
                        .font(.caption2.bold())
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.secondary.opacity(0.15))
                        .clipShape(.capsule)
                }
            }

            Text(msg.body)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)

            HStack(spacing: 12) {
                if let states = msg.targetStates, !states.isEmpty {
                    Label("\(states.count) states", systemImage: "mappin")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                } else {
                    Label("All states", systemImage: "globe.americas.fill")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button {
                    Task { await messageService.toggleMessage(id: msg.id, isActive: !msg.isActive) }
                } label: {
                    Image(systemName: msg.isActive ? "pause.circle.fill" : "play.circle.fill")
                        .font(.title3)
                        .foregroundStyle(msg.isActive ? .orange : .green)
                }

                Button {
                    Task { await messageService.deleteMessage(id: msg.id) }
                } label: {
                    Image(systemName: "trash.circle.fill")
                        .font(.title3)
                        .foregroundStyle(.red.opacity(0.7))
                }
            }
        }
        .padding(14)
        .background(FOATheme.cardBackground)
        .clipShape(.rect(cornerRadius: 12))
    }

    private var canSend: Bool {
        !title.isEmpty && !messageBody.isEmpty
    }

    private func sendMessage() async {
        isSending = true
        resultMessage = nil

        let success = await messageService.createMessage(
            title: title,
            body: messageBody,
            targetStates: Array(selectedStates),
            messageType: messageType,
            actionUrl: actionUrl.isEmpty ? nil : actionUrl,
            expiresAt: hasExpiry ? expiresAt : nil
        )

        withAnimation(.easeInOut(duration: 0.35)) {
            resultSuccess = success
            resultMessage = success ? "Message published successfully!" : (messageService.errorMessage ?? "Failed to publish message.")
        }

        if success {
            title = ""
            messageBody = ""
            actionUrl = ""
            selectedStates.removeAll()
            hasExpiry = false
        }

        isSending = false
    }

    private var statePickerSheet: some View {
        NavigationStack {
            ZStack {
                FOATheme.background.ignoresSafeArea()

                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 8)], spacing: 8) {
                        ForEach(usStates, id: \.self) { code in
                            let isSelected = selectedStates.contains(code)

                            Button {
                                withAnimation(.easeInOut(duration: 0.2)) {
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

                                    Text(stateNames[code] ?? code)
                                        .font(.subheadline.bold())
                                        .foregroundStyle(isSelected ? .white : .secondary)
                                        .lineLimit(1)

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
                        withAnimation(.easeInOut(duration: 0.25)) {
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
