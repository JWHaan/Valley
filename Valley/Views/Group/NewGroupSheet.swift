import SwiftUI

/// "Start a group": name it, pick the plan to read together, invite friends. Opened from the
/// group switcher in the Community header (CommunityView). On success the new group is open.
struct NewGroupSheet: View {
    @Environment(GroupStore.self) private var group
    @Environment(LanguageProfileStore.self) private var languages
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var planId = ""
    @State private var invited: Set<UUID> = []
    @State private var isCreating = false
    @State private var errorMessage: String?
    /// One id per sheet, so pressing Create again after a lost response can't make a second group.
    @State private var draftId = UUID()
    @FocusState private var nameFocused: Bool

    private var lang: AppLang { languages.profile.primary }
    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var canCreate: Bool { !trimmedName.isEmpty && !invited.isEmpty && !isCreating }

    /// Everyone but the reader. Until the list has loaded, the seeded friends (the database holds
    /// the same people under the same ids).
    private var friends: [Friend] {
        let source = group.friends.isEmpty ? SeedPlanData.demoFriends : group.friends
        return source.filter { $0.id != languages.currentMemberId }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(GroupStrings.t(.nameHeader, lang)) {
                    TextField(GroupStrings.t(.namePlaceholder, lang), text: $name)
                        .textInputAutocapitalization(.words)
                        .submitLabel(.done)
                        .focused($nameFocused)
                        .accessibilityIdentifier("newGroup.name")
                }

                Section(GroupStrings.t(.planHeader, lang)) {
                    ForEach(PlanCatalog.all) { plan in
                        Button {
                            planId = plan.id
                        } label: {
                            PlanChoiceRow(plan: plan, lang: lang, isSelected: plan.id == planId)
                        }
                        .accessibilityIdentifier("newGroup.plan.\(plan.id)")
                    }
                }

                Section {
                    ForEach(friends) { friend in
                        Button {
                            toggle(friend.id)
                        } label: {
                            FriendRow(friend: friend, lang: lang, isSelected: invited.contains(friend.id))
                        }
                        .accessibilityIdentifier("newGroup.friend.\(friend.name)")
                    }
                } header: {
                    HStack {
                        Text(GroupStrings.t(.inviteHeader, lang))
                        Spacer()
                        if !invited.isEmpty {
                            Text(GroupStrings.t(.invitedCount, lang, invited.count))
                                .contentTransition(.numericText())
                        }
                    }
                } footer: {
                    Text(GroupStrings.t(.inviteFooter, lang))
                }

                if let errorMessage {
                    Section {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle(GroupStrings.t(.startGroup, lang))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(GroupStrings.t(.cancel, lang)) { dismiss() }
                        .disabled(isCreating)
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isCreating {
                        ProgressView()
                            .accessibilityLabel(GroupStrings.t(.creating, lang))
                    } else {
                        Button(GroupStrings.t(.create, lang)) { create() }
                            .fontWeight(.semibold)
                            .disabled(!canCreate)
                            .accessibilityIdentifier("newGroup.create")
                    }
                }
            }
            .sensoryFeedback(.selection, trigger: invited)
            .sensoryFeedback(.selection, trigger: planId)
            .onAppear {
                if planId.isEmpty { planId = group.plan.id }
            }
        }
        .interactiveDismissDisabled(isCreating)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private func toggle(_ id: UUID) {
        withAnimation(.snappy) {
            if invited.contains(id) { invited.remove(id) } else { invited.insert(id) }
        }
    }

    private func create() {
        guard canCreate else { return }
        nameFocused = false
        isCreating = true
        errorMessage = nil
        let plan = PlanCatalog.plan(id: planId)
        // Keep the order people were listed in, so the roster reads the same as the sheet.
        let ids = friends.map(\.id).filter(invited.contains)
        Task {
            let failure = await group.createGroup(id: draftId, name: trimmedName, plan: plan, friendIds: ids)
            isCreating = false
            if let failure {
                withAnimation(.smooth) { errorMessage = failure }
            } else {
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                dismiss()
            }
        }
    }
}

private struct PlanChoiceRow: View {
    let plan: CanonicalPlan
    let lang: AppLang
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(plan.title(for: lang))
                    .foregroundStyle(.primary)
                Text(GroupStrings.t(.dayCount, lang, plan.days.count))
                    .font(.footnote)
                    .foregroundStyle(ValleyTheme.metaText)
            }
            Spacer(minLength: 8)
            if isSelected {
                Image(systemName: "checkmark")
                    .fontWeight(.semibold)
                    .foregroundStyle(ValleyTheme.accentText)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct FriendRow: View {
    let friend: Friend
    let lang: AppLang
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 12) {
            ZStack(alignment: .bottomTrailing) {
                Circle()
                    .fill(ValleyTheme.accentSoft)
                    .frame(width: 40, height: 40)
                    .overlay {
                        Text(friend.initials)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(ValleyTheme.accentText)
                    }
                if !friend.flag.isEmpty {
                    Text(friend.flag)
                        .font(.system(size: 15))
                        .offset(x: 3, y: 3)
                }
            }
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(friend.name)
                    .foregroundStyle(.primary)
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(ValleyTheme.metaText)
                    .lineLimit(2)
            }

            Spacer(minLength: 8)

            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                .font(.title3)
                .foregroundStyle(isSelected ? ValleyTheme.accent : Color.secondary.opacity(0.5))
                .contentTransition(.symbolEffect(.replace))
                .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// "Malaysia · Bahasa Melayu", with the country named in the reader's language.
    private var detail: String {
        let country = CountryFlag.name(friend.country, in: lang)
        let langs = friend.languages.map(\.displayName).joined(separator: " · ")
        return country.isEmpty ? langs : "\(country) · \(langs)"
    }
}

#Preview {
    NewGroupSheet()
        .environment(GroupStore())
        .environment(LanguageProfileStore())
}
