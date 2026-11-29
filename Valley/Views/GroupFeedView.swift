import SwiftUI

// OWNER: Kynaston (Lane D).
// The day's translated group reflections, live via Supabase Realtime.
// Expects LanguageProfileStore, GroupStore and AppRouter in the environment.
// W1-7: `prefilledRef` carries a verse from the verse sheet's Reflect action (CommunityView binds
// it). While it is set, the composer shows a removable "Reflecting on …" chip, focuses the text
// field, and tags the post with that verse; it is cleared once the post is stored.
// `header` scrolls with the feed as one page (Home > Community puts its group header there).
// With `scrollsToLatestOnAppear` off, the page opens at the top. Your own new post always
// scrolls into view. Someone else's realtime post does too while you rest at the top (waiting on
// Community) or are already near the newest posts; it never moves the page while your finger is
// on it or while you're reading older reflections further up.

struct GroupFeedView<Header: View>: View {
    @Environment(LanguageProfileStore.self) private var languages
    @Environment(GroupStore.self) private var group

    @Binding private var prefilledRef: PassageRef?
    private let header: Header
    private let scrollsToLatestOnAppear: Bool

    @State private var draft = ""
    @State private var tagsVerse = true
    @State private var sendTrigger = 0
    @State private var position = FeedPosition()
    @State private var isTouching = false
    @FocusState private var isComposing: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var lang: AppLang { languages.profile.primary }
    private var me: UUID { languages.currentMemberId }

    init(prefilledRef: Binding<PassageRef?> = .constant(nil), scrollsToLatestOnAppear: Bool = true,
         @ViewBuilder header: () -> Header) {
        _prefilledRef = prefilledRef
        self.scrollsToLatestOnAppear = scrollsToLatestOnAppear
        self.header = header()
    }

    var body: some View {
        let day = group.plan.day(group.currentDay) ?? group.plan.days[0]
        let comments = group.comments(forDay: day.day)

        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 10) {
                    header
                    GroupStatusBanner(lang: lang)
                    if comments.isEmpty {
                        if !group.hasLoaded && group.lastError == nil {
                            FeedLoadingView(lang: lang)
                                .padding(.top, emptyStateTop)
                        } else {
                            ContentUnavailableView {
                                Label(PlanStrings.t(.noComments, lang), systemImage: "bubble.left.and.bubble.right")
                            } description: {
                                Text(PlanStrings.t(.noCommentsHint, lang))
                            }
                            .padding(.top, emptyStateTop)
                        }
                    }
                    ForEach(comments) { comment in
                        CommentRowView(
                            comment: comment,
                            author: group.member(comment.authorId),
                            readerLang: lang,
                            isMine: comment.authorId == me,
                            isFailed: group.isFailed(comment),
                            onRetry: { Task { await group.retryComment(comment.id) } }
                        )
                        .id(comment.id)
                        .transition(.valleyRise)
                    }
                }
                .padding(.horizontal, ValleyTheme.margin)
                .padding(.vertical, 12)
                .valleyAnimation(value: comments)
                .valleyAnimation(value: group.lastError)
            }
            .scrollDismissesKeyboard(.interactively)
            .onScrollGeometryChange(for: FeedPosition.self, of: FeedPosition.init) { _, new in
                position = new
            }
            .onScrollPhaseChange { _, phase in
                isTouching = phase == .tracking || phase == .interacting || phase == .decelerating
            }
            .onChange(of: comments.last?.id) { oldId, lastId in
                guard let lastId else { return }
                let mine = comments.last?.authorId == me
                // A real arrival: the previous latest is still listed (not a first load or a day switch).
                let arrived = oldId.map { old in comments.contains { $0.id == old } } ?? false
                let follows = arrived && !isTouching && position.followsNewPosts
                guard scrollsToLatestOnAppear || mine || follows else { return }
                // Under Reduce Motion the page jumps rather than gliding the whole feed past.
                if reduceMotion {
                    proxy.scrollTo(lastId, anchor: .bottom)
                } else {
                    withValleyAnimation { proxy.scrollTo(lastId, anchor: .bottom) }
                }
            }
            .onAppear {
                guard scrollsToLatestOnAppear, let lastId = comments.last?.id else { return }
                proxy.scrollTo(lastId, anchor: .bottom)
            }
        }
        .safeAreaInset(edge: .bottom) {
            composer(day: day)
        }
        .navigationTitle(PlanStrings.t(.groupTalk, lang))
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.impact(weight: .light), trigger: sendTrigger)
        .task {
            await group.start(currentMemberId: me)
        }
        .task(id: prefilledRef) {
            // A verse arrived from Reflect: put the cursor in the composer. The short wait lets
            // the tab and segment switch settle, or the focus request is dropped.
            guard prefilledRef != nil else { return }
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled, prefilledRef != nil else { return }
            isComposing = true
        }
    }

    /// Below a page header the empty state sits closer; on its own it is centred lower down.
    private var emptyStateTop: CGFloat { Header.self == EmptyView.self ? 60 : ValleyTheme.Space.l }

    private func composer(day: PlanDay) -> some View {
        let verseRef = "\(day.passage.bookId) \(day.passage.chapter):\(day.passage.verseStart ?? 1)"
        let verseLabel = PassageRef(bookId: day.passage.bookId, chapter: day.passage.chapter,
                                    verseStart: day.passage.verseStart, verseEnd: nil).label(in: lang)
        let canSend = !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        return VStack(alignment: .leading, spacing: 2) {
            if let reflectingOn = prefilledRef {
                reflectionChip(reflectingOn)
                    .transition(.valleyRise)
            } else {
                Button {
                    withValleyAnimation(ValleyMotion.quick) { tagsVerse.toggle() }
                } label: {
                    Label(verseLabel, systemImage: tagsVerse ? "checkmark.circle.fill" : "plus.circle")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(tagsVerse ? ValleyTheme.accentText : ValleyTheme.metaText)
                        .contentTransition(.symbolEffect(.replace))
                        .frame(minHeight: 44, alignment: .leading)
                        .contentShape(.rect)
                }
                .buttonStyle(.valleyPress)
                .accessibilityLabel(PlanStrings.t(.tagVerse, lang))
            }

            HStack(alignment: .bottom, spacing: 8) {
                TextField(PlanStrings.t(.placeholder, lang), text: $draft, axis: .vertical)
                    .lineLimit(1...5)
                    .focused($isComposing)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(Color.secondary.opacity(0.1), in: .rect(cornerRadius: 20))

                Button {
                    let text = draft
                    // Tag the post with the language it was actually written in (Wei may write
                    // in 中文 even though English is their reading language).
                    let writtenIn = TranslationService.detectLanguage(
                        of: text, among: [languages.profile.primary] + (languages.profile.effectiveHeart.map { [$0] } ?? []),
                        fallback: lang
                    )
                    // A verse from Reflect wins over the day's verse toggle. Its stored form is
                    // PassageRef.usfmLabel, which PassageRef(verseRefString:) reads back.
                    let reflectingOn = prefilledRef
                    let taggedRef = reflectingOn?.usfmLabel ?? (tagsVerse ? verseRef : nil)
                    draft = ""
                    // Drop the keyboard so the new post and the tab bar are visible again.
                    isComposing = false
                    sendTrigger += 1
                    Task {
                        // A failed post stays in the feed as "Not sent · Tap to retry", so the text isn't lost.
                        // postComment returns once the comment is stored; translation follows in the background.
                        let posted = await group.postComment(text: text, verseRef: taggedRef,
                                                             authorId: me, lang: writtenIn, day: day.day)
                        // Clear the Reflect verse only after a successful post, and only if the
                        // reader hasn't since picked a different verse.
                        if posted, let reflectingOn, prefilledRef == reflectingOn {
                            withValleyAnimation(ValleyMotion.quick) { prefilledRef = nil }
                        }
                    }
                } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 32))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(canSend ? ValleyTheme.accent : Color.secondary)
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.valleyPress)
                .disabled(!canSend)
                .accessibilityLabel(PlanStrings.t(.send, lang))
            }
        }
        .padding(.horizontal, ValleyTheme.margin)
        .padding(.top, 2)
        .padding(.bottom, 10)
        .background(.bar)
        .valleyAnimation(ValleyMotion.quick, value: prefilledRef)
        .valleyAnimation(ValleyMotion.quick, value: canSend)
    }

    /// "Reflecting on Romans 8:28" with an xmark that drops the verse (back to the day's toggle).
    private func reflectionChip(_ ref: PassageRef) -> some View {
        HStack(spacing: 2) {
            Label(CommunityStrings.t(.reflectingOn, lang, ref.label(in: lang)), systemImage: "book.closed")
                .font(.caption.weight(.medium))
                .foregroundStyle(ValleyTheme.accentText)
                .padding(.leading, 10)
                .padding(.vertical, 6)

            Button {
                withValleyAnimation(ValleyMotion.quick) { prefilledRef = nil }
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.footnote)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(ValleyTheme.accentText)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(CommunityStrings.t(.removeVerse, lang))
        }
        .background(ValleyTheme.accentSoft, in: .capsule)
    }
}

extension GroupFeedView where Header == EmptyView {
    /// Group Talk on its own (plan day, reader): opens at the latest reflection.
    init(prefilledRef: Binding<PassageRef?> = .constant(nil)) {
        self.init(prefilledRef: prefilledRef, header: { EmptyView() })
    }
}

/// Where the reader is on the feed page; it changes only when one of the two flags flips.
/// At the top means the page is resting where Community opens; near the bottom means the newest
/// post is within about one row of the bottom edge.
private struct FeedPosition: Equatable {
    var atTop = true
    var nearBottom = false

    init() {}

    init(_ geo: ScrollGeometry) {
        let fromTop = geo.contentOffset.y + geo.contentInsets.top
        let toBottom = geo.contentSize.height + geo.contentInsets.bottom
            - (geo.contentOffset.y + geo.containerSize.height)
        atTop = fromTop < 24
        nearBottom = toBottom < 160
    }

    /// Someone else's new post may scroll the page here without pulling the reader away.
    var followsNewPosts: Bool { atTop || nearBottom }
}

/// First load of the feed: a spinner from 0 s, "Still working…" from VerseTiming.slowAfter, and
/// from VerseTiming.deadline the failure text with Try again (never "No reflections yet", since
/// the fetch has not answered). Try again restarts the timer and re-fetches. The composer stays
/// usable throughout.
private struct FeedLoadingView: View {
    let lang: AppLang

    @Environment(GroupStore.self) private var group

    private enum Wait { case loading, slow, gaveUp }
    @State private var wait: Wait = .loading
    @State private var attempt = 0

    var body: some View {
        Group {
            switch wait {
            case .loading, .slow:
                VStack(spacing: 12) {
                    ProgressView()
                    Text(ShellStrings.t(wait == .slow ? .stillWorking : .loading, lang))
                        .font(.subheadline)
                        .foregroundStyle(ValleyTheme.metaText)
                        .contentTransition(.opacity)
                }
                .frame(maxWidth: .infinity, minHeight: 44)
                .accessibilityElement(children: .combine)
            case .gaveUp:
                ContentUnavailableView {
                    Label(ShellStrings.failure(lang), systemImage: "wifi.exclamationmark")
                } actions: {
                    RetryButton(lang: lang) {
                        wait = .loading
                        attempt += 1
                        Task { await group.refresh() }
                    }
                }
            }
        }
        .task(id: attempt) {
            try? await Task.sleep(for: .seconds(VerseTiming.slowAfter))
            guard !Task.isCancelled else { return }
            wait = .slow
            try? await Task.sleep(for: .seconds(VerseTiming.deadline - VerseTiming.slowAfter))
            guard !Task.isCancelled else { return }
            wait = .gaveUp
        }
    }
}
