import SwiftUI

// OWNER: Kynaston (Lane D).
// The day's translated group reflections, live via Supabase Realtime.
// Expects LanguageProfileStore, GroupStore and AppRouter in the environment.
// W1-7: `prefilledRef` carries a verse from the verse sheet's Reflect action (CommunityView binds
// it). While it is set, the composer shows a removable "Reflecting on …" chip, focuses the text
// field, and tags the post with that verse; it is cleared once the post is stored.

struct GroupFeedView: View {
    @Environment(LanguageProfileStore.self) private var languages
    @Environment(GroupStore.self) private var group

    @Binding private var prefilledRef: PassageRef?

    @State private var draft = ""
    @State private var tagsVerse = true
    @State private var sendTrigger = 0
    @FocusState private var isComposing: Bool

    private var lang: AppLang { languages.profile.primary }
    private var me: UUID { languages.currentMemberId }

    init(prefilledRef: Binding<PassageRef?> = .constant(nil)) {
        _prefilledRef = prefilledRef
    }

    var body: some View {
        let day = group.plan.day(group.currentDay) ?? group.plan.days[0]
        let comments = group.comments(forDay: day.day)

        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 10) {
                    GroupStatusBanner(lang: lang)
                    if comments.isEmpty {
                        if !group.hasLoaded && group.lastError == nil {
                            FeedLoadingView(lang: lang)
                                .padding(.top, 60)
                        } else {
                            ContentUnavailableView(
                                PlanStrings.t(.noComments, lang),
                                systemImage: "bubble.left.and.bubble.right"
                            )
                            .padding(.top, 60)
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
                        .transition(.asymmetric(insertion: .move(edge: .bottom).combined(with: .opacity),
                                                removal: .opacity))
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .animation(.spring(duration: 0.35), value: comments)
                .animation(.spring(duration: 0.35), value: group.lastError)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: comments.last?.id) { _, lastId in
                guard let lastId else { return }
                withAnimation(.spring(duration: 0.35)) { proxy.scrollTo(lastId, anchor: .bottom) }
            }
            .onAppear {
                if let lastId = comments.last?.id { proxy.scrollTo(lastId, anchor: .bottom) }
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

    private func composer(day: PlanDay) -> some View {
        let verseRef = "\(day.passage.bookId) \(day.passage.chapter):\(day.passage.verseStart ?? 1)"
        let verseLabel = PassageRef(bookId: day.passage.bookId, chapter: day.passage.chapter,
                                    verseStart: day.passage.verseStart, verseEnd: nil).label(in: lang)
        let canSend = !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        return VStack(alignment: .leading, spacing: 8) {
            if let reflectingOn = prefilledRef {
                reflectionChip(reflectingOn)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            } else {
                Button {
                    withAnimation(.snappy) { tagsVerse.toggle() }
                } label: {
                    Label(verseLabel, systemImage: tagsVerse ? "checkmark.circle.fill" : "plus.circle")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(tagsVerse ? Color.accentColor : .secondary)
                }
                .buttonStyle(.plain)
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
                    sendTrigger += 1
                    Task {
                        // A failed post stays in the feed as "Not sent · Tap to retry", so the text isn't lost.
                        // postComment returns once the comment is stored; translation follows in the background.
                        let posted = await group.postComment(text: text, verseRef: taggedRef,
                                                             authorId: me, lang: writtenIn, day: day.day)
                        // Clear the Reflect verse only after a successful post, and only if the
                        // reader hasn't since picked a different verse.
                        if posted, let reflectingOn, prefilledRef == reflectingOn {
                            withAnimation(.snappy) { prefilledRef = nil }
                        }
                    }
                } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 32))
                        .symbolRenderingMode(.hierarchical)
                }
                .disabled(!canSend)
                .accessibilityLabel(PlanStrings.t(.send, lang))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.bar)
        .animation(.snappy, value: prefilledRef)
    }

    /// "Reflecting on Romans 8:28" with an xmark that drops the verse (back to the day's toggle).
    private func reflectionChip(_ ref: PassageRef) -> some View {
        HStack(spacing: 2) {
            Label(CommunityStrings.t(.reflectingOn, lang, ref.label(in: lang)), systemImage: "book.closed")
                .font(.caption.weight(.medium))
                .foregroundStyle(Color.accentColor)
                .padding(.leading, 10)
                .padding(.vertical, 6)

            Button {
                withAnimation(.snappy) { prefilledRef = nil }
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.footnote)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(Color.accentColor)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(CommunityStrings.t(.removeVerse, lang))
        }
        .background(Color.accentColor.opacity(0.1), in: .capsule)
    }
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
                        .foregroundStyle(.secondary)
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
