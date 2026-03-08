import SwiftUI

struct RecruitingAdminView: View {
    let supabaseService: SupabaseService
    @State private var searchText: String = ""
    @State private var filterPosition: String = "All"
    @State private var filterState: String = "All"
    @State private var filterLevel: String = "All"
    @State private var selectedPlayer: ProfilePayload? = nil

    private let positions = ["All", "FOGO", "Midfield", "Attack", "Defense", "Goalie"]
    private let levels = ["All", "Youth", "High School", "College"]

    private var filteredProfiles: [ProfilePayload] {
        supabaseService.playerProfiles.filter { profile in
            let matchesSearch = searchText.isEmpty ||
                profile.name.localizedStandardContains(searchText)
            let matchesPosition = filterPosition == "All" || (profile.position ?? "") == filterPosition
            let matchesState = filterState == "All" || (profile.state ?? "") == filterState
            let matchesLevel = filterLevel == "All" || (profile.playerLevel ?? "") == filterLevel
            return matchesSearch && matchesPosition && matchesState && matchesLevel
        }
    }

    private var availableStates: [String] {
        let states = Set(supabaseService.playerProfiles.compactMap { ($0.state?.isEmpty ?? true) ? nil : $0.state })
        return ["All"] + states.sorted()
    }

    var body: some View {
        VStack(spacing: 0) {
            filterBar
            playerList
        }
        .task {
            await supabaseService.fetchPlayerProfiles()
        }
        .sheet(item: $selectedPlayer) { player in
            PlayerDetailSheet(player: player)
        }
    }

    private var filterBar: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Search players...", text: $searchText)
                    .foregroundStyle(.white)
                    .textInputAutocapitalization(.never)
                if !searchText.isEmpty {
                    Button { searchText = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(12)
            .background(FOATheme.cardBackground)
            .clipShape(.rect(cornerRadius: 10))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    filterChip(title: "Level", selection: $filterLevel, options: levels)
                    filterChip(title: "Position", selection: $filterPosition, options: positions)
                    filterChip(title: "State", selection: $filterState, options: availableStates)
                }
            }
            .contentMargins(.horizontal, 0)

            HStack {
                Text("\(filteredProfiles.count) player\(filteredProfiles.count == 1 ? "" : "s")")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
    }

    private func filterChip(title: String, selection: Binding<String>, options: [String]) -> some View {
        Menu {
            ForEach(options, id: \.self) { option in
                Button {
                    selection.wrappedValue = option
                } label: {
                    HStack {
                        Text(option)
                        if selection.wrappedValue == option {
                            Image(systemName: "checkmark")
                        }
                    }
                }
            }
        } label: {
            HStack(spacing: 4) {
                Text(selection.wrappedValue == "All" ? title : selection.wrappedValue)
                    .font(.caption.bold())
                Image(systemName: "chevron.down")
                    .font(.caption2)
            }
            .foregroundStyle(selection.wrappedValue == "All" ? .secondary : FOATheme.gold)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(selection.wrappedValue == "All" ? FOATheme.cardBackground : FOATheme.gold.opacity(0.15))
            .clipShape(.rect(cornerRadius: 8))
        }
    }

    private var playerList: some View {
        Group {
            if supabaseService.isLoading {
                VStack {
                    Spacer()
                    ProgressView().tint(FOATheme.gold)
                    Spacer()
                }
            } else if filteredProfiles.isEmpty {
                VStack(spacing: 12) {
                    Spacer()
                    Image(systemName: "person.crop.rectangle.badge.plus")
                        .font(.system(size: 40))
                        .foregroundStyle(.secondary)
                    Text("No player profiles yet")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                    Text("Players will appear here after they save their profile.")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .multilineTextAlignment(.center)
                    Spacer()
                }
                .padding()
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(filteredProfiles) { player in
                            Button {
                                selectedPlayer = player
                            } label: {
                                playerRow(player)
                            }
                        }
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 16)
                }
            }
        }
    }

    private func playerRow(_ player: ProfilePayload) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Circle()
                    .fill(FOATheme.gold.opacity(0.2))
                    .frame(width: 40, height: 40)
                    .overlay {
                        Text(playerInitials(player))
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(FOATheme.gold)
                    }

                VStack(alignment: .leading, spacing: 2) {
                    Text(player.name.isEmpty ? player.id : player.name)
                        .font(.subheadline.bold())
                        .foregroundStyle(.white)
                        .lineLimit(1)

                    HStack(spacing: 6) {
                        if let level = player.playerLevel, !level.isEmpty {
                            Text(level)
                                .font(.caption2.bold())
                                .foregroundStyle(levelColor(level))
                        }
                        if let position = player.position, !position.isEmpty {
                            Text("• \(position)")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        if let state = player.state, !state.isEmpty {
                            Text("• \(state)")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Spacer()

                if let phone = player.phone, !phone.isEmpty {
                    Image(systemName: "phone.fill")
                        .font(.caption)
                        .foregroundStyle(FOATheme.gold.opacity(0.6))
                }
            }
        }
        .padding(12)
        .background(FOATheme.cardBackground)
        .clipShape(.rect(cornerRadius: 10))
    }

    private func levelColor(_ level: String) -> Color {
        switch level {
        case "Youth": return .green
        case "High School": return .orange
        case "College": return .blue
        default: return .secondary
        }
    }

    private func playerInitials(_ player: ProfilePayload) -> String {
        let parts = player.name.split(separator: " ")
        let initials = parts.prefix(2).map { String($0.prefix(1)) }.joined().uppercased()
        return initials.isEmpty ? "?" : initials
    }
}

struct PlayerDetailSheet: View {
    let player: ProfilePayload
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                FOATheme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 20) {
                        headerSection
                        contactSection
                    }
                    .padding()
                }
            }
            .preferredColorScheme(.dark)
            .navigationTitle("Player Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(FOATheme.gold)
                }
            }
        }
    }

    private var headerSection: some View {
        VStack(spacing: 8) {
            Circle()
                .fill(FOATheme.gold.opacity(0.2))
                .frame(width: 80, height: 80)
                .overlay {
                    Text(initials)
                        .font(.system(size: 28, weight: .bold))
                        .foregroundStyle(FOATheme.gold)
                }

            Text(player.name.isEmpty ? "No Name" : player.name)
                .font(.title2.bold())
                .foregroundStyle(.white)

            HStack(spacing: 8) {
                if let level = player.playerLevel, !level.isEmpty {
                    Text(level)
                        .font(.caption.bold())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(levelColorForDetail(level).opacity(0.3))
                        .clipShape(.rect(cornerRadius: 6))
                }
                if let position = player.position, !position.isEmpty {
                    Text(position)
                        .font(.caption.bold())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(FOATheme.gold.opacity(0.3))
                        .clipShape(.rect(cornerRadius: 6))
                }
            }
        }
    }

    private var contactSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Info")
                .font(.headline)
                .foregroundStyle(.white)
                .padding(.bottom, 4)
            VStack(spacing: 10) {
                infoRow(icon: "person.fill", label: "ID", value: player.id)
                if let state = player.state, !state.isEmpty {
                    infoRow(icon: "mappin.circle.fill", label: "State", value: state)
                }
                if let phone = player.phone, !phone.isEmpty {
                    infoRow(icon: "phone.fill", label: "Phone", value: phone)
                }
                if let level = player.playerLevel, !level.isEmpty {
                    infoRow(icon: "figure.run", label: "Player Level", value: level)
                }
                if let position = player.position, !position.isEmpty {
                    infoRow(icon: "figure.lacrosse", label: "Position", value: position)
                }
            }
            .padding(14)
            .background(FOATheme.cardBackground)
            .clipShape(.rect(cornerRadius: 12))
        }
    }

    private func infoRow(icon: String, label: String, value: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .foregroundStyle(FOATheme.gold)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.subheadline)
                    .foregroundStyle(.white)
            }
            Spacer()
        }
    }

    private func levelColorForDetail(_ level: String) -> Color {
        switch level {
        case "Youth": return .green
        case "High School": return .orange
        case "College": return .blue
        default: return .secondary
        }
    }

    private var initials: String {
        let parts = player.name.split(separator: " ")
        let result = parts.prefix(2).map { String($0.prefix(1)) }.joined().uppercased()
        return result.isEmpty ? "?" : result
    }
}
