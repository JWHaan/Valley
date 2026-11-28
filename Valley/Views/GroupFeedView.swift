import SwiftUI

// OWNER: Kynaston (Lane D).
// The day's translated group reflections, live via Supabase Realtime.
// Expects LanguageProfileStore and GroupStore in the environment.

struct GroupFeedView: View {
    @Environment(LanguageProfileStore.self) private var languages
    @Environment(GroupStore.self) private var group

    @State private var draft = ""
    @State private var tagsVerse = true
    @State private var sendTrigger = 0
    @FocusState private var isComposing: Bool

    private var lang: AppLang { languages.profile.primary }
    private var me: UUID { languages.currentMemberId }

    var body: some View {
        let day = group.plan.day(group.currentDay) ?? group.plan.days[0]
        let comments = group.comments(forDay: day.day)

        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 10) {
                    GroupStatusBanner(lang: lang)
                    if comments.isEmpty {
                        ContentUnavailableView(
                            PlanStrings.t(.noComments, lang),
                            systemImage: "bubble.left.and.bubble.right"
                        )
                        .padding(.top, 60)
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
    }

    private func composer(day: PlanDay) -> some View {
        let verseRef = "\(day.passage.bookId) \(day.passage.chapter):\(day.passage.verseStart ?? 1)"
        let verseLabel = PassageRef(bookId: day.passage.bookId, chapter: day.passage.chapter,
                                    verseStart: day.passage.verseStart, verseEnd: nil).label(in: lang)
        let canSend = !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        return VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.snappy) { tagsVerse.toggle() }
            } label: {
                Label(verseLabel, systemImage: tagsVerse ? "checkmark.circle.fill" : "plus.circle")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(tagsVerse ? Color.accentColor : .secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(PlanStrings.t(.tagVerse, lang))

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
                    draft = ""
                    sendTrigger += 1
                    Task {
                        // A failed post stays in the feed as "Not sent · Tap to retry", so the text isn't lost.
                        await group.postComment(text: text, verseRef: tagsVerse ? verseRef : nil,
                                                authorId: me, lang: writtenIn, day: day.day)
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
    }
}
