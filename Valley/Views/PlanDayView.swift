import SwiftUI
import YouVersionPlatform

// OWNER: Kynaston (Lane B).
// Today's devotional + passage + live group check-ins. Expects to be inside a
// NavigationStack, with LanguageProfileStore and GroupStore in the environment.

struct PlanDayView: View {
    @Environment(LanguageProfileStore.self) private var languages
    @Environment(GroupStore.self) private var group

    @State private var completeTrigger = 0
    @Environment(\.openURL) private var openURL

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
                GroupStatusBanner(lang: lang)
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

                if !day.alsoRead.isEmpty {
                    alsoReadCard(day.alsoRead)
                }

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

                // Plans friends shared, in whatever language they wrote them (translated on open).
                SharedPlansCard(lang: lang)

                if let source = plan.source {
                    sourceFooter(plan: plan, source: source)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 100)
            .animation(.spring(duration: 0.35), value: group.lastError)
        }
        .safeAreaInset(edge: .bottom) {
            completeButton(day: day.day, isDone: isDone)
        }
        .navigationTitle(PlanStrings.t(.planTab, lang))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { planMenu(current: plan) }
        }
        .sensoryFeedback(.success, trigger: completeTrigger)
        // Evan's DemoPersonaSheet (shake / Settings) changes the member; keep the group in sync.
        .onChange(of: languages.currentMemberId) { _, newId in
            group.setCurrentMember(newId)
        }
        .task {
            await group.start(currentMemberId: me)
        }
        .refreshable {
            await group.refresh()
        }
    }

    // MARK: Pieces

    @ViewBuilder
    private func header(plan: CanonicalPlan, day: PlanDay) -> some View {
        let content = VStack(alignment: .leading, spacing: 4) {
            Text(PlanStrings.t(.dayOf, lang, day.day, plan.days.count).uppercased())
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(plan.title(for: lang))
                    .font(.largeTitle.weight(.bold))
                    .multilineTextAlignment(.leading)
                if ReadingPlanLibrary.readingPlan(for: plan.id) != nil {
                    Image(systemName: "chevron.right")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .padding(.top, 8)

        // Tapping the plan title opens the plan overview + step-by-step reader.
        if let readingPlan = ReadingPlanLibrary.readingPlan(for: plan.id) {
            NavigationLink { TranslatedPlanView(plan: readingPlan) } label: { content }
                .buttonStyle(.plain)
        } else {
            content
        }
    }

    private func passageCard(day: PlanDay) -> some View {
        let reference = BibleService.bibleReference(day.passage, lang: lang)
        return VStack(alignment: .leading, spacing: 0) {
            BibleCardView(reference: reference, fontSize: 17)
                .id(reference) // BibleCardView keeps its reference in @State; force a fresh card per day/lang.

            Divider()

            NavigationLink {
                // Jiawei's reader (with Peek for multilingual readers), opened at the day's first verse.
                ReaderScreenView(initialRef: PassageRef(
                    bookId: day.passage.bookId,
                    chapter: day.passage.chapter,
                    verse: day.passage.verseStart ?? 1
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

    private func alsoReadCard(_ refs: [PassageRef]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(PlanStrings.t(.alsoRead, lang).uppercased())
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding([.horizontal, .top])
                .padding(.bottom, 4)
            ForEach(Array(refs.enumerated()), id: \.offset) { index, ref in
                if index > 0 { Divider().padding(.leading) }
                NavigationLink {
                    ReaderScreenView(initialRef: PassageRef(
                        bookId: ref.bookId, chapter: ref.chapter, verse: ref.verseStart ?? 1
                    ))
                } label: {
                    HStack {
                        Label(ref.label(in: lang), systemImage: "text.book.closed")
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 12)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
        .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 14))
    }

    private func sourceFooter(plan: CanonicalPlan, source: PlanSource) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(PlanStrings.t(.adaptedFrom, lang, plan.title(for: .en), source.publisher))
                .font(.footnote)
                .foregroundStyle(.secondary)
            Button(PlanStrings.t(.viewOnYouVersion, lang)) { openURL(source.youVersionURL) }
                .font(.footnote.weight(.semibold))
        }
        .padding(.top, 4)
    }

    private func planMenu(current: CanonicalPlan) -> some View {
        Menu {
            Picker(PlanStrings.t(.choosePlan, lang), selection: Binding(
                get: { current.id },
                set: { id in
                    withAnimation(.spring(duration: 0.3)) { group.selectPlan(PlanCatalog.plan(id: id)) }
                }
            )) {
                ForEach(PlanCatalog.all) { plan in
                    Text(plan.title(for: lang) + " · " + PlanStrings.t(.daysCount, lang, plan.days.count))
                        .tag(plan.id)
                }
            }
        } label: {
            Label(PlanStrings.t(.choosePlan, lang), systemImage: "square.stack")
        }
    }

    private func completeButton(day: Int, isDone: Bool) -> some View {
        Button {
            guard !isDone else { return }
            Task {
                // Success haptic only once the backend has the check-in; a failure shows the banner.
                if await group.markDayComplete(memberId: me, day: day, readLang: lang) {
                    completeTrigger += 1
                }
            }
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
