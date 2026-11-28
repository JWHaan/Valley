import SwiftUI

// OWNER: Kynaston (Lane D).
// One reflection bubble. Shows the reader's-language translation when there is one,
// with a quiet "Translated from X · View original" footer that toggles the original inline.
// W1-7: the verse chip opens ReflectionVerseSheet (licensed text in the reader's own Bible), and a
// reflection still waiting for the reader's translation says so ("Translation on its way").
// When the translation lands while the row is on screen, that is the signature moment: the words
// crossfade through a soft blur into the reader's language, the "Written in · Translation on its
// way" lines fade out, the "Translated from … · View original" label settles in, and a faint
// accent ring breathes once around the bubble. Under Reduce Motion it is a plain crossfade.
// Rows that appear already translated show no animation, and the honesty label never animates away.

struct CommentRowView: View {
    let comment: GroupComment
    let author: GroupMember?
    let readerLang: AppLang
    let isMine: Bool
    var isFailed: Bool = false
    var onRetry: (() -> Void)? = nil

    @Environment(GroupStore.self) private var group
    @Environment(AppRouter.self) private var router
    @Environment(ContentTranslator.self) private var translator

    @State private var showsOriginal = false
    @State private var showVerse = false
    /// On-device translation, with the reader language it was made for, when the stored one is missing.
    /// Kept with its language because the view can outlive a persona switch (Group Talk stays pushed).
    @State private var deviceTranslation: (lang: AppLang, text: String)?
    @State private var isTranslatingOnDevice = false
    /// Counts translations that landed while this row was on screen; drives the landing keyframes.
    @State private var landings = 0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The tagged verse, when the stored string is one the parser understands.
    private var verseRef: PassageRef? {
        comment.verseRef.flatMap { PassageRef(verseRefString: $0) }
    }

    /// Its real language, whether it needs translating for this reader, and the saved server
    /// translation. The precedence between that and the phone's is on `TranslationService.incoming`.
    private var incoming: TranslationService.IncomingText {
        TranslationService.incoming(text: comment.text, tagged: comment.lang, translations: comment.translations,
                                    isMine: isMine, reader: readerLang)
    }

    var body: some View {
        let incoming = self.incoming
        // Your own words are always shown as you wrote them, never machine-translated back to you.
        // A phone translation already on screen wins, so the text never swaps under the reader.
        let phone = deviceTranslation.flatMap { $0.lang == readerLang ? $0.text : nil }
        let translated = incoming.needsTranslation ? (phone ?? incoming.stored) : nil
        let display = (text: translated ?? comment.text, isTranslated: translated != nil)
        // A comment in another language that has no translation yet (e.g. translate is down).
        let isUntranslatedForeign = incoming.needsTranslation && translated == nil
        // The caption lines enter with a 4 pt settle; under Reduce Motion they only fade.
        let captionIn: AnyTransition = reduceMotion ? .opacity : .opacity.combined(with: .offset(y: 4))

        HStack(alignment: .top, spacing: 10) {
            avatar

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text(isMine ? PlanStrings.t(.you, readerLang) : (author?.name ?? "—"))
                        .font(.subheadline.weight(.semibold))
                    Text(comment.createdAt, format: .relative(presentation: .numeric))
                        .font(.caption)
                        .foregroundStyle(ValleyTheme.metaText)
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
                                    .foregroundStyle(ValleyTheme.accentText)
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
                    .contentTransition(.opacity)
                    // The two languages blend through a 3 pt blur instead of overlapping as two texts.
                    .keyframeAnimator(initialValue: 0.0, trigger: landings) { content, blur in
                        content.blur(radius: blur)
                    } keyframes: { _ in
                        CubicKeyframe(reduceMotion ? 0 : 3, duration: 0.14)
                        CubicKeyframe(0, duration: 0.32)
                    }

                if display.isTranslated {
                    VStack(alignment: .leading, spacing: 6) {
                        if showsOriginal {
                            Text(comment.text)
                                .font(.callout)
                                .foregroundStyle(ValleyTheme.metaText)
                                .textSelection(.enabled)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.leading, 10)
                                .overlay(alignment: .leading) {
                                    Capsule().fill(.quaternary).frame(width: 3)
                                }
                                .transition(.opacity)
                        }

                        Button {
                            withValleyAnimation { showsOriginal.toggle() }
                        } label: {
                            let source = PlanStrings.t(.translatedFrom, readerLang, incoming.source.displayName)
                            let toggle = Text(PlanStrings.t(showsOriginal ? .hideOriginal : .viewOriginal, readerLang))
                                .foregroundStyle(ValleyTheme.accentText)
                            Text("\(source) · \(toggle)")
                                .contentTransition(.opacity)
                                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                .contentShape(.rect)
                        }
                        .font(.caption)
                        .foregroundStyle(ValleyTheme.metaText)
                        .buttonStyle(.plain)
                        // A 44 pt target without making every translated bubble 28 pt taller.
                        .padding(.vertical, -10)
                    }
                    .transition(captionIn)
                } else if isUntranslatedForeign {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(PlanStrings.t(.writtenIn, readerLang, incoming.source.displayName))
                            .font(.caption)
                            .foregroundStyle(ValleyTheme.metaText)

                        if isTranslatingOnDevice {
                            translationPendingCaption
                        } else if group.isAwaitingTranslation(comment) {
                            // Re-checked periodically: on a receiver the wait is time-based (240 s).
                            TimelineView(.periodic(from: .now, by: 15)) { _ in
                                if group.isAwaitingTranslation(comment) {
                                    translationPendingCaption
                                }
                            }
                        }
                    }
                    .transition(.opacity)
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
            // One calm spring for the whole landing: text crossfade, captions and the height change.
            .valleyAnimation(ValleyMotion.gentle, value: display.isTranslated)
        }
        .padding(12)
        .background(isMine ? ValleyTheme.accentSoft : ValleyTheme.tileFill,
                    in: .rect(cornerRadius: 16, style: .continuous))
        // The translation just arrived: a faint accent ring breathes once (opacity only).
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(ValleyTheme.accent, lineWidth: 1.5)
                .keyframeAnimator(initialValue: 0.0, trigger: landings) { ring, glow in
                    ring.opacity(glow)
                } keyframes: { _ in
                    CubicKeyframe(0.45, duration: 0.3)
                    CubicKeyframe(0.45, duration: 0.5)
                    CubicKeyframe(0, duration: 0.9)
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .opacity(isFailed ? 0.75 : 1)
        .onChange(of: display.isTranslated) { wasTranslated, isTranslated in
            if !wasTranslated && isTranslated { landings += 1 }
        }
        .sheet(isPresented: $showVerse) {
            if let verseRef {
                ReflectionVerseSheet(ref: verseRef, authorLang: comment.lang, authorName: author?.name ?? "")
            }
        }
        .onChange(of: router.dismissTransientSheets) { _, _ in
            showVerse = false
        }
        // No saved translation (e.g. the server translator is down, or the tag was wrong):
        // translate on the phone, like plans do.
        .task(id: "\(comment.id)|\(readerLang.rawValue)|\(incoming.stored == nil)") {
            let start = incoming
            let lang = readerLang
            guard start.needsTranslation, start.stored == nil, deviceTranslation?.lang != lang else { return }
            isTranslatingOnDevice = true
            let out = await translator.translate([comment.text], from: start.source.translationLanguage, to: lang)
            isTranslatingOnDevice = false
            // The task id changes when a server translation lands or the reader language changes, so a
            // cancelled task means its result is stale: show the server one, not a second version.
            // (`incoming` here would read the comment as it was when the task started.)
            guard !Task.isCancelled else { return }
            if let text = out.first ?? nil, !text.isEmpty { deviceTranslation = (lang, text) }
        }
    }

    private func verseChip(_ verse: String) -> some View {
        Label(verse, systemImage: "book.closed")
            .font(.caption.weight(.medium))
            .foregroundStyle(ValleyTheme.accentText)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(ValleyTheme.accentSoft, in: .capsule)
    }

    private var translationPendingCaption: some View {
        HStack(spacing: 6) {
            ProgressView()
                .controlSize(.mini)
            Text(CommunityStrings.t(.translationPending, readerLang))
        }
        .font(.caption)
        .foregroundStyle(ValleyTheme.metaText)
        .accessibilityElement(children: .combine)
    }

    private var avatar: some View {
        Circle()
            .fill(isMine ? ValleyTheme.accentSoft : Color.secondary.opacity(0.12))
            .frame(width: 32, height: 32)
            .overlay {
                Text(author?.initials ?? "?")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(isMine ? ValleyTheme.accentText : ValleyTheme.metaText)
            }
            .accessibilityHidden(true)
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
    .environment(ContentTranslator())
}
