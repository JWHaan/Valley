import SwiftUI

// Home > Today: the newest reflection on the open group's plan, in the reader's language and by
// the same rule Community uses (TranslationService.incoming): a trusted stored translation, else
// the phone's own, else the original with a "Written in …" note. Someone else's newest reflection
// comes first; the reader's own shows only while nobody else has written. Hidden when the plan has
// no reflections. Tap opens Community. Expects AppRouter, LanguageProfileStore, GroupStore and
// ContentTranslator in the environment.

struct HomeLatestReflectionCard: View {
    @Environment(AppRouter.self) private var router
    @Environment(LanguageProfileStore.self) private var languages
    @Environment(GroupStore.self) private var group
    @Environment(ContentTranslator.self) private var translator
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @ScaledMetric(relativeTo: .body) private var avatarMetric: CGFloat = 36

    /// The phone's translation of one reflection into one reader language (TranslationService, rule 4).
    @State private var deviceTranslation: DeviceTranslation?
    /// The key of the phone translation in flight. A key rather than a flag, so a cancelled task
    /// that finishes late cannot clear the flag its successor set.
    @State private var translatingKey: String?

    private struct DeviceTranslation: Equatable {
        let commentId: UUID
        let lang: AppLang
        let text: String
    }

    private var lang: AppLang { languages.profile.primary }
    private var me: UUID { languages.currentMemberId }

    /// Someone else's newest reflection on the open group's plan, else the reader's own newest.
    /// Unsent ones and ones by people no longer in the group are left out.
    private var reflection: GroupComment? {
        let me = self.me
        return group.comments
            .filter { c in
                c.groupId == group.groupId && c.planId == group.plan.id && !group.isFailed(c)
                    && !c.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    && (c.authorId == me || group.member(c.authorId) != nil)
            }
            .max { ($0.authorId != me ? 1 : 0, $0.createdAt) < ($1.authorId != me ? 1 : 0, $1.createdAt) }
    }

    var body: some View {
        if let comment = reflection {
            card(comment)
        }
    }

    private func card(_ comment: GroupComment) -> some View {
        let isMine = comment.authorId == me
        let incoming = TranslationService.incoming(text: comment.text, tagged: comment.lang,
                                                   translations: comment.translations,
                                                   isMine: isMine, reader: lang)
        let phone = deviceTranslation.flatMap { $0.commentId == comment.id && $0.lang == lang ? $0.text : nil }
        let translated = incoming.needsTranslation ? (phone ?? incoming.stored) : nil
        let text = translated ?? comment.text
        let author = group.member(comment.authorId)
        let name = isMine ? PlanStrings.t(.you, lang) : (author?.name ?? "")
        let verse = comment.localizedVerseRef(lang)
        // Restarts when the reflection, the reader's language or the stored translation changes.
        let taskKey = "\(comment.id)|\(lang.rawValue)|\(incoming.stored == nil)"

        return Button {
            withValleyAnimation(ValleyMotion.quick) { router.homeSegment = .community }
        } label: {
            VStack(alignment: .leading, spacing: ValleyTheme.Space.s) {
                header

                authorRow(name: name,
                          initials: author?.initials ?? languages.currentPersona?.initials ?? "?",
                          flag: author?.flag ?? "",
                          date: comment.createdAt)

                if let verse {
                    verseChip(verse)
                }

                Text(text)
                    .font(.body)
                    .foregroundStyle(ValleyTheme.ink)
                    .multilineTextAlignment(.leading)
                    // A preview: the whole reflection is in Community and in the VoiceOver label.
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 6)
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.opacity)

                footer(comment, incoming: incoming, isTranslated: translated != nil, taskKey: taskKey)
            }
            .padding(ValleyTheme.margin)
            .frame(maxWidth: .infinity, alignment: .leading)
            .valleyCard()
            .contentShape(RoundedRectangle(cornerRadius: ValleyTheme.cardRadius, style: .continuous))
            // A translation landing, or a newer reflection, cross-fades in place.
            .valleyAnimation(ValleyMotion.gentle, value: text)
        }
        .buttonStyle(.valleyPress)
        .accessibilityLabel(accessibilityText(name: name, date: comment.createdAt, verse: verse, text: text,
                                              incoming: incoming, isTranslated: translated != nil))
        .accessibilityHint(HomeStrings.t(.opensCommunity, lang))
        .accessibilityIdentifier("home.latestReflection")
        .task(id: taskKey) {
            await translateOnDevice(comment, incoming: incoming, key: taskKey)
        }
    }

    // MARK: Parts

    private var header: some View {
        HStack(spacing: ValleyTheme.Space.xs) {
            Image(systemName: "quote.opening")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(ValleyTheme.accent)
                .accessibilityHidden(true)
            Text(HomeStrings.t(.latestReflection, lang))
                .font(.caption.weight(.semibold))
                .foregroundStyle(ValleyTheme.metaText)
            Spacer(minLength: ValleyTheme.Space.xs)
            Image(systemName: "chevron.forward")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
    }

    private func authorRow(name: String, initials: String, flag: String, date: Date) -> some View {
        let size = min(avatarMetric, 56)
        // Side by side normally; stacked at accessibility sizes so the name keeps the full width.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: ValleyTheme.Space.xs))
            : AnyLayout(HStackLayout(spacing: 10))
        return layout {
            Circle()
                .fill(ValleyTheme.accentSoft)
                .frame(width: size, height: size)
                .overlay {
                    Text(initials)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(ValleyTheme.accentText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .padding(3)
                }
                .overlay(alignment: .bottomTrailing) {
                    if !flag.isEmpty {
                        Text(flag)
                            .font(.system(size: size * 0.36))
                            .offset(x: 3, y: 3)
                    }
                }
            Text("\(Text(name).fontWeight(.semibold).foregroundStyle(ValleyTheme.ink)) · \(Text(relative: date))")
                .font(.subheadline)
                .foregroundStyle(ValleyTheme.metaText)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func verseChip(_ verse: String) -> some View {
        Label(verse, systemImage: "book.closed")
            .font(.caption.weight(.medium))
            .foregroundStyle(ValleyTheme.accentText)
            .padding(.horizontal, ValleyTheme.Space.xs)
            .padding(.vertical, 3)
            .background(ValleyTheme.accentSoft, in: .capsule)
    }

    @ViewBuilder
    private func footer(_ comment: GroupComment, incoming: TranslationService.IncomingText,
                        isTranslated: Bool, taskKey: String) -> some View {
        if isTranslated {
            Label(PlanStrings.t(.translatedFrom, lang, incoming.source.displayName), systemImage: "translate")
                .font(.caption)
                .foregroundStyle(ValleyTheme.metaText)
                .transition(.opacity)
        } else if incoming.needsTranslation {
            // Someone else's words with no translation yet: say which language they are in.
            VStack(alignment: .leading, spacing: 6) {
                Text(PlanStrings.t(.writtenIn, lang, incoming.source.displayName))
                if translatingKey == taskKey {
                    pendingCaption
                } else if group.isAwaitingTranslation(comment) {
                    // Re-checked periodically: on a receiver the wait is time-based (240 s).
                    TimelineView(.periodic(from: .now, by: 15)) { _ in
                        if group.isAwaitingTranslation(comment) {
                            pendingCaption
                        }
                    }
                }
            }
            .font(.caption)
            .foregroundStyle(ValleyTheme.metaText)
            .transition(.opacity)
        }
    }

    private var pendingCaption: some View {
        HStack(spacing: 6) {
            ProgressView()
                .controlSize(.mini)
            Text(CommunityStrings.t(.translationPending, lang))
        }
    }

    // MARK: Translation

    /// No trusted stored translation: translate on the phone, as Community does (CommentRowView).
    private func translateOnDevice(_ comment: GroupComment, incoming: TranslationService.IncomingText,
                                   key: String) async {
        let lang = self.lang
        let alreadyTranslated = deviceTranslation.map { $0.commentId == comment.id && $0.lang == lang } ?? false
        guard incoming.needsTranslation, incoming.stored == nil, !alreadyTranslated else { return }
        translatingKey = key
        let out = await translator.translate([comment.text], from: incoming.source.translationLanguage, to: lang)
        if translatingKey == key { translatingKey = nil }
        // Cancelled means a stored translation landed, or the reflection or language changed:
        // show that instead of a second version.
        guard !Task.isCancelled else { return }
        if let text = out.first ?? nil, !text.isEmpty {
            deviceTranslation = DeviceTranslation(commentId: comment.id, lang: lang, text: text)
        }
    }

    // MARK: Accessibility

    /// "Latest reflection. Ah Ma, 5 minutes ago. Romans 8:28. <text>. Translated from 简体中文"
    private func accessibilityText(name: String, date: Date, verse: String?, text: String,
                                   incoming: TranslationService.IncomingText, isTranslated: Bool) -> String {
        let now = Date.now
        let style = Date.RelativeFormatStyle(presentation: now.timeIntervalSince(date) < 60 ? .named : .numeric)
            .locale(lang.locale)
        var parts = [HomeStrings.t(.latestReflection, lang), "\(name), \(min(date, now).formatted(style))"]
        if let verse { parts.append(verse) }
        parts.append(text)
        if isTranslated {
            parts.append(PlanStrings.t(.translatedFrom, lang, incoming.source.displayName))
        } else if incoming.needsTranslation {
            parts.append(PlanStrings.t(.writtenIn, lang, incoming.source.displayName))
        }
        return parts.joined(separator: ". ")
    }
}
