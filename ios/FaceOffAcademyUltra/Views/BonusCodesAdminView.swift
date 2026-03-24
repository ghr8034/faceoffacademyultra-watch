import SwiftUI

struct BonusCodesAdminView: View {
    let supabaseService: SupabaseService
    @State private var showCreateSheet: Bool = false

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Button {
                    showCreateSheet = true
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "plus.circle.fill")
                        Text("Create Bonus Code")
                            .font(.headline)
                    }
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(FOATheme.gold)
                    .clipShape(.capsule)
                }

                if supabaseService.bonusCodes.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "gift.fill")
                            .font(.system(size: 40))
                            .foregroundStyle(FOATheme.gold.opacity(0.4))
                        Text("No Bonus Codes")
                            .font(.subheadline.bold())
                            .foregroundStyle(.white)
                        Text("Create codes to reward your most active players")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 40)
                } else {
                    ForEach(supabaseService.bonusCodes) { code in
                        bonusCodeCard(code)
                    }
                }
            }
            .padding()
        }
        .sheet(isPresented: $showCreateSheet) {
            CreateBonusCodeView(supabaseService: supabaseService)
        }
    }

    private func bonusCodeCard(_ code: BonusCode) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(code.code)
                    .font(.headline.monospaced())
                    .foregroundStyle(FOATheme.gold)

                Spacer()

                Text(code.isActive ? "Active" : "Inactive")
                    .font(.caption2.bold())
                    .foregroundStyle(code.isActive ? .green : .secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(code.isActive ? Color.green.opacity(0.15) : FOATheme.surfaceBackground)
                    .clipShape(.capsule)
            }

            Text(code.description)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.8))

            HStack(spacing: 16) {
                Label("\(code.discount)% off", systemImage: "tag.fill")
                    .font(.caption)
                    .foregroundStyle(FOATheme.gold)

                if let email = code.targetEmail, !email.isEmpty {
                    Label(email, systemImage: "person.fill")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                if let expires = code.expiresAt {
                    HStack(spacing: 4) {
                        Image(systemName: "clock")
                        Text(expires, format: .dateTime.month(.abbreviated).day())
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            }

            HStack(spacing: 12) {
                Button {
                    Task { await supabaseService.toggleBonusCode(id: code.id, isActive: !code.isActive) }
                } label: {
                    Text(code.isActive ? "Deactivate" : "Activate")
                        .font(.caption.bold())
                        .foregroundStyle(code.isActive ? .orange : .green)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(code.isActive ? Color.orange.opacity(0.12) : Color.green.opacity(0.12))
                        .clipShape(.capsule)
                }

                Button {
                    Task { await supabaseService.deleteBonusCode(id: code.id) }
                } label: {
                    Text("Delete")
                        .font(.caption.bold())
                        .foregroundStyle(.red)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.red.opacity(0.12))
                        .clipShape(.capsule)
                }
            }
        }
        .padding(14)
        .background(FOATheme.cardBackground)
        .clipShape(.rect(cornerRadius: 12))
    }
}

struct CreateBonusCodeView: View {
    let supabaseService: SupabaseService
    @State private var code: String = ""
    @State private var description: String = ""
    @State private var discount: Int = 10
    @State private var targetEmail: String = ""
    @State private var hasExpiry: Bool = false
    @State private var expiryDate: Date = Calendar.current.date(byAdding: .month, value: 1, to: Date()) ?? Date()
    @State private var isCreating: Bool = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                FOATheme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 20) {
                        VStack(spacing: 4) {
                            sectionHeader("Code")
                            fieldRow(icon: "number", placeholder: "e.g. FOAVIP20", text: $code)
                                .textInputAutocapitalization(.characters)
                        }

                        VStack(spacing: 4) {
                            sectionHeader("Description")
                            fieldRow(icon: "text.alignleft", placeholder: "What's this code for?", text: $description)
                        }

                        VStack(spacing: 4) {
                            sectionHeader("Discount %")
                            HStack(spacing: 12) {
                                Image(systemName: "tag.fill")
                                    .foregroundStyle(FOATheme.gold)
                                    .frame(width: 24)
                                Picker("Discount", selection: $discount) {
                                    ForEach([5, 10, 15, 20, 25, 30, 40, 50, 75, 100], id: \.self) { val in
                                        Text("\(val)%").tag(val)
                                    }
                                }
                                .tint(FOATheme.gold)
                                Spacer()
                            }
                            .padding(16)
                            .background(FOATheme.cardBackground)
                            .clipShape(.rect(cornerRadius: 12))
                        }

                        VStack(spacing: 4) {
                            sectionHeader("Target Player (Optional)")
                            fieldRow(icon: "envelope.fill", placeholder: "player@email.com", text: $targetEmail)
                                .textContentType(.emailAddress)
                                .keyboardType(.emailAddress)
                        }

                        VStack(spacing: 4) {
                            sectionHeader("Expiry")
                            Toggle(isOn: $hasExpiry) {
                                Label("Set Expiration", systemImage: "clock.fill")
                                    .foregroundStyle(.white)
                            }
                            .tint(FOATheme.gold)
                            .padding(16)
                            .background(FOATheme.cardBackground)
                            .clipShape(.rect(cornerRadius: 12))

                            if hasExpiry {
                                DatePicker("Expires", selection: $expiryDate, in: Date()..., displayedComponents: .date)
                                    .tint(FOATheme.gold)
                                    .foregroundStyle(.white)
                                    .padding(16)
                                    .background(FOATheme.cardBackground)
                                    .clipShape(.rect(cornerRadius: 12))
                            }
                        }

                        Button {
                            Task { await createCode() }
                        } label: {
                            HStack(spacing: 10) {
                                if isCreating {
                                    ProgressView().tint(.black)
                                } else {
                                    Image(systemName: "checkmark.circle.fill")
                                }
                                Text(isCreating ? "Creating..." : "Create Code")
                                    .font(.headline)
                            }
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                            .background(canCreate ? FOATheme.gold : FOATheme.gold.opacity(0.3))
                            .clipShape(.capsule)
                        }
                        .disabled(!canCreate || isCreating)
                    }
                    .padding()
                }
            }
            .preferredColorScheme(.dark)
            .navigationTitle("New Bonus Code")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(FOATheme.gold)
                }
            }
        }
    }

    private var canCreate: Bool {
        !code.trimmingCharacters(in: .whitespaces).isEmpty &&
        !description.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private func createCode() async {
        isCreating = true
        let email = targetEmail.trimmingCharacters(in: .whitespaces)
        let success = await supabaseService.createBonusCode(
            code: code,
            description: description,
            discount: discount,
            targetEmail: email.isEmpty ? nil : email,
            expiresAt: hasExpiry ? expiryDate : nil
        )
        isCreating = false
        if success { dismiss() }
    }

    private func fieldRow(icon: String, placeholder: String, text: Binding<String>) -> some View {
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

    private func sectionHeader(_ title: String) -> some View {
        HStack {
            Text(title)
                .font(.headline)
                .foregroundStyle(.white)
            Spacer()
        }
        .padding(.bottom, 4)
    }
}
