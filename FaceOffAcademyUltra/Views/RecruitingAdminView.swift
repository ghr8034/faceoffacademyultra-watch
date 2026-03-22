import SwiftUI

struct RecruitingAdminView: View {
    let supabaseService: SupabaseService
    @State private var searchText: String = ""
    @State private var filterPosition: String = "All"
    @State private var filterState: String = "All"
    @State private var filterCoach: String = "All"
    @State private var selectedPlayer: PlayerProfilePayload? = nil

    private let positions = ["All", "FOGO", "Midfield", "Attack", "Defense", "Goalie"]

    private var filteredProfiles: [PlayerProfilePayload] {
        supabaseService.playerProfiles.filter { profile in
            let matchesSearch = searchText.isEmpty ||
                profile.name.localizedStandardContains(searchText) ||
                profile.userEmail.localizedStandardContains(searchText) ||
                profile.highSchool.localizedStandardContains(searchText) ||
                profile.clubTeam.localizedStandardContains(searchText)
            let matchesPosition = filterPosition == "All" || profile.position == filterPosition
            let matchesState = filterState == "All" || profile.state == filterState
            let matchesCoach = filterCoach == "All" || profile.foaCoach == filterCoach
            return matchesSearch && matchesPosition && matchesState && matchesCoach
        }
    }

    private var availableStates: [String] {
        let states = Set(supabaseService.playerProfiles.compactMap { $0.state.isEmpty ? nil : $0.state })
        return ["All"] + states.sorted()
    }

    private var availableCoaches: [String] {
        let coaches = Set(supabaseService.playerProfiles.compactMap { $0.foaCoach.isEmpty ? nil : $0.foaCoach })
        return ["All"] + coaches.sorted()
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
                    filterChip(title: "Position", selection: $filterPosition, options: positions)
                    filterChip(title: "State", selection: $filterState, options: availableStates)
                    filterChip(title: "Coach", selection: $filterCoach, options: availableCoaches)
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

    private func playerRow(_ player: PlayerProfilePayload) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Circle()
                    .fill(FOATheme.gold.opacity(0.2))
                    .frame(width: 40, height: 40)
                    .overlay {
                        Text(playerInitials(player.name))
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(FOATheme.gold)
                    }

                VStack(alignment: .leading, spacing: 2) {
                    Text(player.name.isEmpty ? player.userEmail : player.name)
                        .font(.subheadline.bold())
                        .foregroundStyle(.white)
                        .lineLimit(1)

                    HStack(spacing: 6) {
                        if !player.graduationYear.isEmpty {
                            Text("'\(String(player.graduationYear.suffix(2)))")
                                .font(.caption2.bold())
                                .foregroundStyle(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(FOATheme.gold.opacity(0.3))
                                .clipShape(.rect(cornerRadius: 4))
                        }
                        if !player.position.isEmpty {
                            Text(player.position)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        if !player.state.isEmpty {
                            Text("• \(player.state)")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(player.totalReps)")
                        .font(.subheadline.bold())
                        .foregroundStyle(FOATheme.gold)
                    Text("reps")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            if !player.highSchool.isEmpty || !player.clubTeam.isEmpty {
                HStack(spacing: 12) {
                    if !player.highSchool.isEmpty {
                        Label(player.highSchool, systemImage: "building.columns.fill")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    if !player.clubTeam.isEmpty {
                        Label(player.clubTeam, systemImage: "shield.fill")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }
        }
        .padding(12)
        .background(FOATheme.cardBackground)
        .clipShape(.rect(cornerRadius: 10))
    }

    private func playerInitials(_ name: String) -> String {
        let components = name.split(separator: " ")
        let first = components.first?.prefix(1) ?? ""
        let last = components.count > 1 ? components.last?.prefix(1) ?? "" : ""
        let result = "\(first)\(last)".uppercased()
        return result.isEmpty ? "?" : result
    }
}

struct PlayerDetailSheet: View {
    let player: PlayerProfilePayload
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                FOATheme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 20) {
                        headerSection
                        contactSection
                        lacrosseSection
                        statsSection
                        highlightsSection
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

            if !player.position.isEmpty || !player.graduationYear.isEmpty {
                HStack(spacing: 8) {
                    if !player.position.isEmpty {
                        Text(player.position)
                            .font(.caption.bold())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(FOATheme.gold.opacity(0.3))
                            .clipShape(.rect(cornerRadius: 6))
                    }
                    if !player.graduationYear.isEmpty {
                        Text("Class of \(player.graduationYear)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private var contactSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            sectionHeader("Contact Info")
            VStack(spacing: 10) {
                infoRow(icon: "envelope.fill", label: "Account Email", value: player.userEmail)
                if !player.contactEmail.isEmpty {
                    infoRow(icon: "envelope.badge.fill", label: "Recruiting Email", value: player.contactEmail)
                }
                if !player.cellPhone.isEmpty {
                    infoRow(icon: "phone.fill", label: "Cell Phone", value: player.cellPhone)
                }
            }
            .padding(14)
            .background(FOATheme.cardBackground)
            .clipShape(.rect(cornerRadius: 12))
        }
    }

    private var lacrosseSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            sectionHeader("Lacrosse Info")
            VStack(spacing: 10) {
                if !player.state.isEmpty {
                    infoRow(icon: "mappin.circle.fill", label: "State", value: player.state)
                }
                if !player.highSchool.isEmpty {
                    infoRow(icon: "building.columns.fill", label: "High School", value: player.highSchool)
                }
                if !player.clubTeam.isEmpty {
                    infoRow(icon: "shield.fill", label: "Club Team", value: player.clubTeam)
                }
                if !player.foaCoach.isEmpty {
                    infoRow(icon: "person.2.fill", label: "FOA Coach", value: player.foaCoach)
                }
            }
            .padding(14)
            .background(FOATheme.cardBackground)
            .clipShape(.rect(cornerRadius: 12))
        }
    }

    private var statsSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            sectionHeader("Training Stats")
            HStack(spacing: 12) {
                statBlock(value: "\(player.totalReps)", label: "Reps", icon: "repeat")
                statBlock(value: String(format: "%.0f", player.totalPracticeMinutes), label: "Minutes", icon: "clock.fill")
            }
        }
    }

    private var highlightsSection: some View {
        let links = [player.highlightLink1, player.highlightLink2, player.highlightLink3].filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }

        return Group {
            if !links.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    sectionHeader("Highlight Tapes")
                    VStack(spacing: 8) {
                        ForEach(Array(links.enumerated()), id: \.offset) { index, link in
                            if let url = URL(string: link.trimmingCharacters(in: .whitespaces)) {
                                Link(destination: url) {
                                    HStack(spacing: 10) {
                                        Image(systemName: "play.rectangle.fill")
                                            .foregroundStyle(.red)
                                        Text("Highlight #\(index + 1)")
                                            .font(.subheadline)
                                            .foregroundStyle(.white)
                                        Spacer()
                                        Image(systemName: "arrow.up.right")
                                            .font(.caption)
                                            .foregroundStyle(FOATheme.gold)
                                    }
                                    .padding(14)
                                    .background(FOATheme.cardBackground)
                                    .clipShape(.rect(cornerRadius: 12))
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.headline)
            .foregroundStyle(.white)
            .padding(.bottom, 4)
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

    private func statBlock(value: String, label: String, icon: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(FOATheme.gold)
            Text(value)
                .font(.title2.bold())
                .foregroundStyle(.white)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(FOATheme.cardBackground)
        .clipShape(.rect(cornerRadius: 12))
    }

    private var initials: String {
        let components = player.name.split(separator: " ")
        let first = components.first?.prefix(1) ?? ""
        let last = components.count > 1 ? components.last?.prefix(1) ?? "" : ""
        let result = "\(first)\(last)".uppercased()
        return result.isEmpty ? "?" : result
    }
}
