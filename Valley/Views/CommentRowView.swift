import SwiftUI

// OWNER: Kynaston (Lane D).
// One reflection bubble. Shows the reader's-language translation when there is one,
// with a quiet "Translated from X · View original" footer that toggles the original inline.
// W1-7: the verse chip opens ReflectionVerseSheet (licensed text in the reader's own Bible), and a
// reflection still waiting for the reader's translation says so ("Translation on its way").

struct CommentRowView: View {
    let comment: GroupComment
    let author: GroupMember?
    let readerLang: AppLang
    let isMine: Bool
    var isFailed: Bool = false
    var onRetry: (() -> Void)? = nil

    @Environment(GroupStore.self) private var group
    @Environment(AppRouter.self) private var router

    @State private var showsOriginal = false
    @State private var showVerse = false

    /// The tagged verse, when the stored string is one the parser understands.
    private var verseRef: PassageRef? {
        comment.verseRef.flatMap { PassageRef(verseRefString: $0) }
    }

    var body: some View {
        // Your own words are always shown as you wrote them, never machine-translated back to you.
        let display = isMine ? (text: comment.text, isTranslated: false) : comment.displayText(for: readerLang)
        // A comment in another language that has no translation yet (e.g. translate is down).
        let isUntranslatedForeign = !isMine && !display.isTranslated && comment.lang != readerLang

        HStack(alignment: .top, spacing: 10) {
            avatar

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text(isMine ? PlanStrings.t(.you, readerLang) : (author?.name ?? "—"))
                        .font(.subheadline.weight(.semibold))
                    Text(comment.createdAt, format: .relative(presentation: .numeric))
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }

                if let verse = comment.localizedVerseRef(readerLang) {
                    if verseRef != nil {
                        Button {
                            showVerse = true
                        } label: {
                            HStack(spacing: 4) {
                                verseChip(verse)
                                Image(systemName: "chevron.right")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(Color.accentColor)
                                    .accessibilityHidden(true)
                            }
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(CommunityStrings.t(.openVerse, readerLang, verse))
                    } else {
                        verseChip(verse)
                    }
                }

                Text(display.text)
                    .font(.body)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)

                if display.isTranslated {
                    if showsOriginal {
                        Text(comment.text)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .padding(.leading, 10)
                            .overlay(alignment: .leading) {
                                Capsule().fill(.quaternary).frame(width: 3)
                            }
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }

                    Button {
                        withAnimation(.spring(duration: 0.3)) { showsOriginal.toggle() }
                    } label: {
                        let source = PlanStrings.t(.translatedFrom, readerLang, comment.lang.displayName)
                        let toggle = Text(PlanStrings.t(showsOriginal ? .hideOriginal : .viewOriginal, readerLang))
                            .foregroundStyle(Color.accentColor)
                        Text("\(source) · \(toggle)")
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .buttonStyle(.plain)
                } else if isUntranslatedForeign {
                    Text(PlanStrings.t(.writtenIn, readerLang, comment.lang.displayName))
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    if group.isAwaitingTranslation(comment) {
                        // Re-checked periodically: on a receiver the wait is time-based (240 s).
                        TimelineView(.periodic(from: .now, by: 15)) { _ in
                            if group.isAwaitingTranslation(comment) {
                                translationPendingCaption
                            }
                        }
                    }
                }

                if isFailed {
                    Button {
                        onRetry?()
                    } label: {
                        Label(PlanStrings.t(.notSent, readerLang), systemImage: "exclamationmark.circle.fill")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.red)
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(12)
        .background(isMine ? Color.accentColor.opacity(0.07) : Color.secondary.opacity(0.06),
                    in: .rect(cornerRadius: 16))
        .opacity(isFailed ? 0.75 : 1)
        .sheet(isPresented: $showVerse) {
            if let verseRef {
                ReflectionVerseSheet(ref: verseRef, authorLang: comment.lang, authorName: author?.name ?? "")
            }
        }
        .onChange(of: router.dismissTransientSheets) { _, _ in
            showVerse = false
        }
    }

    private func verseChip(_ verse: String) -> some View {
        Label(verse, systemImage: "book.closed")
            .font(.caption.weight(.medium))
            .foregroundStyle(Color.accentColor)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Color.accentColor.opacity(0.1), in: .capsule)
    }

    private var translationPendingCaption: some View {
        HStack(spacing: 6) {
            ProgressView()
                .controlSize(.mini)
            Text(CommunityStrings.t(.translationPending, readerLang))
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .accessibilityElement(children: .combine)
    }

    private var avatar: some View {
        Circle()
            .fill(Color.secondary.opacity(0.15))
            .frame(width: 32, height: 32)
            .overlay {
                Text(author?.initials ?? "?")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
    }
}

#Preview {
    VStack {
        CommentRowView(comment: SeedPlanData.demoComments[1], author: SeedPlanData.demoMembers[1],
                       readerLang: .en, isMine: false)
        CommentRowView(comment: SeedPlanData.demoComments[0], author: SeedPlanData.demoMembers[0],
                       readerLang: .en, isMine: true)
    }
    .padding()
    .environment(GroupStore())
    .environment(AppRouter())
}
