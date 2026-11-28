import SwiftUI
import YouVersionPlatform

// OWNER: Kynaston (Lane B).
// Today's devotional + passage + live group check-ins. Expects to be inside a
// NavigationStack, with LanguageProfileStore and GroupStore in the environment.

struct PlanDayView: View {
    @Environment(LanguageProfileStore.self) private var languages
    @Environment(GroupStore.self) private var group

    @State private var completeTrigger = 0
    @State private var showsPersonaSwitcher = false

    private var lang: AppLang { languages.profile.primary }
    private var me: UUID { languages.currentMemberId }

    var body: some View {
        @Bindable var group = group
        let plan = group.plan
        let day = plan.day(group.currentDay) ?? plan.days[0]
        let variant = day.variant(for: lang)
        let isDone = group.isComplete(memberId: me, day: day.day)

        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header(plan: plan, day: day)
                ProgressStrip(day: day.day)
                DayPicker(selection: $group.currentDay, days: plan.days.map(\.day))

                VStack(alignment: .leading, spacing: 10) {
                    Text(variant.title)
                        .font(.title2.weight(.bold))
                    Text(variant.devotional)
                        .font(.body)
                        .lineSpacing(4)
                        .foregroundStyle(Color.primary.opacity(0.9))
                }

                passageCard(day: day)

                NavigationLink {
                    GroupFeedView()
                } label: {
                    HStack {
                        Label(PlanStrings.t(.groupTalk, lang), systemImage: "bubble.left.and.bubble.right.fill")
                        Spacer()
                        let count = group.comments(forDay: day.day).count
                        if count > 0 {
                            Text("\(count)")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .padding()
                    .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 14))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 100)
        }
        .safeAreaInset(edge: .bottom) {
            completeButton(day: day.day, isDone: isDone)
        }
        .navigationTitle(PlanStrings.t(.planTab, lang))
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.success, trigger: completeTrigger)
        .confirmationDialog(PlanStrings.t(.switchPersona, lang), isPresented: $showsPersonaSwitcher) {
            ForEach(DemoPersona.allCases) { persona in
                Button(persona.label) {
                    languages.apply(persona)
                    group.setCurrentMember(persona.memberId)
                }
            }
        }
        .task {
            await group.start(currentMemberId: me)
        }
        .refreshable {
            await group.refresh()
        }
    }

    // MARK: Pieces

    private func header(plan: CanonicalPlan, day: PlanDay) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(PlanStrings.t(.dayOf, lang, day.day, plan.days.count).uppercased())
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(plan.title(for: lang))
                .font(.largeTitle.weight(.bold))
        }
        .padding(.top, 8)
        .contentShape(.rect)
        // Hidden demo persona switcher (temporary until Evan's E2 RootTabView lands).
        .onTapGesture(count: 3) { showsPersonaSwitcher = true }
    }

    private func passageCard(day: PlanDay) -> some View {
        let reference = BibleService.bibleReference(day.passage, lang: lang)
        return VStack(alignment: .leading, spacing: 0) {
            BibleCardView(reference: reference, fontSize: 17)
                .id(reference) // BibleCardView keeps its reference in @State; force a fresh card per day/lang.

            Divider()

            NavigationLink {
                PlanChapterReader(reference: BibleReference(
                    versionId: reference.versionId,
                    bookId: day.passage.bookId,
                    chapter: day.passage.chapter,
                    verse: day.passage.verseStart
                ))
            } label: {
                HStack {
                    Label(PlanStrings.t(.readFullChapter, lang), systemImage: "book")
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
                .padding()
            }
            .buttonStyle(.plain)
        }
        .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 14))
        .clipShape(.rect(cornerRadius: 14))
    }

    private func completeButton(day: Int, isDone: Bool) -> some View {
        Button {
            guard !isDone else { return }
            completeTrigger += 1
            Task { await group.markDayComplete(memberId: me, day: day, readLang: lang) }
        } label: {
            Label(
                isDone ? PlanStrings.t(.completed, lang, day) : PlanStrings.t(.markComplete, lang, day),
                systemImage: isDone ? "checkmark.circle.fill" : "circle"
            )
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        }
        .buttonStyle(.borderedProminent)
        .tint(isDone ? Color.green : Color.accentColor)
        .controlSize(.large)
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(.bar)
        .animation(.spring(duration: 0.35), value: isDone)
    }
}

// MARK: - Progress strip

/// Avatars for every member with live checkmarks, plus a quiet caption when someone checks in.
private struct ProgressStrip: View {
    @Environment(LanguageProfileStore.self) private var languages
    @Environment(GroupStore.self) private var group
    let day: Int

    private var lang: AppLang { languages.profile.primary }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 14) {
                ForEach(group.members) { member in
                    let done = group.isComplete(memberId: member.id, day: day)
                    VStack(spacing: 4) {
                        ZStack(alignment: .bottomTrailing) {
                            Circle()
                                .fill(done ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.12))
                                .frame(width: 44, height: 44)
                                .overlay {
                                    Text(member.initials)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(done ? Color.accentColor : .secondary)
                                }
                            if done {
                                Image(systemName: "checkmark.circle.fill")
                                    .symbolRenderingMode(.palette)
                                    .foregroundStyle(.white, .green)
                                    .font(.system(size: 16))
                                    .transition(.scale.combined(with: .opacity))
                            }
                        }
                        Text(member.id == languages.currentMemberId ? PlanStrings.t(.you, lang) : member.name)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .animation(.spring(duration: 0.4, bounce: 0.4), value: done)
                }
            }

            if let checkIn = group.latestCheckIn, checkIn.day == day,
               let member = group.member(checkIn.memberId) {
                Text(caption(member: member, checkIn: checkIn))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .id(checkIn.memberId)
            }
        }
        .animation(.spring(duration: 0.35), value: group.latestCheckIn)
    }

    private func caption(member: GroupMember, checkIn: MemberProgress) -> String {
        let finished = PlanStrings.t(.finishedDay, lang, member.name, checkIn.day)
        // Hide the language tag entirely for a monolingual group.
        guard group.isGroupMultilingual else { return finished }
        return finished + " · " + PlanStrings.t(.readIn, lang, checkIn.readLang.displayName)
    }
}

// MARK: - Day picker

private struct DayPicker: View {
    @Binding var selection: Int
    let days: [Int]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(days, id: \.self) { day in
                    Button {
                        withAnimation(.spring(duration: 0.3)) { selection = day }
                    } label: {
                        Text("\(day)")
                            .font(.subheadline.weight(.semibold))
                            .frame(width: 36, height: 36)
                            .background(
                                selection == day ? Color.accentColor : Color.secondary.opacity(0.12),
                                in: .circle
                            )
                            .foregroundStyle(selection == day ? Color.white : Color.primary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

// MARK: - Full chapter

/// Temporary full-chapter destination. Jiawei's ReaderScreenView (with Peek) replaces
/// this during Evan's E3 integration.
struct PlanChapterReader: View {
    let reference: BibleReference

    var body: some View {
        BibleReaderView(reference: reference, showsFullChapter: true)
            .usingNavigationStack(.shared) // keep the host Back button
    }
}
