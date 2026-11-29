import SwiftUI

// Home > Today: the open group at a glance. Who is in it, who has read today's day (a green
// check: presence only, nobody is marked as behind), how many have read, and the languages the
// group reads in. Tap opens Community. Expects AppRouter, LanguageProfileStore and GroupStore in
// the environment. The day is GroupRhythm.todayDay, the same day TodayReadingCard shows.

struct HomeReadingTogetherCard: View {
    @Environment(AppRouter.self) private var router
    @Environment(LanguageProfileStore.self) private var languages
    @Environment(GroupStore.self) private var group

    @ScaledMetric(relativeTo: .body) private var avatarMetric: CGFloat = 40
    @ScaledMetric(relativeTo: .footnote) private var ringMetric: CGFloat = 18

    /// Past this many people, the rest collapse into one "+N" circle.
    private static let avatarLimit = 8

    private var lang: AppLang { languages.profile.primary }
    private var me: UUID { languages.currentMemberId }
    private var today: Int { GroupRhythm.todayDay(planLength: group.plan.days.count) }
    private var avatarSize: CGFloat { min(avatarMetric, 64) }

    /// This group's first fetch is still out and nothing has failed (GroupStatusBanner reports failures).
    private var isLoading: Bool { group.members.isEmpty && !group.hasLoaded && group.lastError == nil }

    /// The open group's name; the plan it reads until the group list has loaded.
    private var title: String {
        group.groupName.isEmpty ? group.plan.title(for: lang) : group.groupName
    }

    private var readers: [GroupMember] {
        let today = self.today
        return group.members.filter { group.isComplete(memberId: $0.id, day: today) }
    }

    /// Every language someone in the group reads in, in a stable order. Built from the loaded
    /// roster, not `groupLanguages`, which falls back to the seeded demo members.
    private var readingLanguages: [AppLang] {
        let spoken = Set(group.members.flatMap(\.languages))
        return AppLang.allCases.filter { spoken.contains($0) }
    }

    var body: some View {
        let readers = self.readers
        Button {
            withValleyAnimation(ValleyMotion.quick) { router.homeSegment = .community }
        } label: {
            VStack(alignment: .leading, spacing: ValleyTheme.Space.s) {
                header

                if isLoading {
                    loadingRow
                        .transition(.opacity)
                } else if !group.members.isEmpty {
                    avatarRow(readerIds: Set(readers.map(\.id)))
                    progressRow(read: readers.count, total: group.members.count)
                    // A one-language group shows no language tags at all (GroupStore.isGroupMultilingual).
                    if group.isGroupMultilingual {
                        languageRow
                    }
                }
            }
            .padding(ValleyTheme.margin)
            .frame(maxWidth: .infinity, alignment: .leading)
            .valleyCard()
            .contentShape(RoundedRectangle(cornerRadius: ValleyTheme.cardRadius, style: .continuous))
            .valleyAnimation(value: isLoading)
            .valleyAnimation(value: group.groupId)
        }
        .buttonStyle(.valleyPress)
        .accessibilityLabel(accessibilityText(readers: readers))
        .accessibilityHint(HomeStrings.t(.opensCommunity, lang))
        .accessibilityIdentifier("home.readingTogether")
    }

    // MARK: Parts

    private var header: some View {
        HStack(spacing: ValleyTheme.Space.xs) {
            VStack(alignment: .leading, spacing: 2) {
                Text(HomeStrings.t(.readingTogether, lang))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ValleyTheme.metaText)
                Text(title)
                    .font(.headline)
                    .foregroundStyle(ValleyTheme.ink)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.opacity)
            }
            Spacer(minLength: ValleyTheme.Space.xs)
            Image(systemName: "chevron.forward")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
    }

    private var loadingRow: some View {
        HStack(spacing: ValleyTheme.Space.xs) {
            ProgressView()
                .controlSize(.small)
            Text(ShellStrings.t(.loading, lang))
                .font(.subheadline)
                .foregroundStyle(ValleyTheme.metaText)
        }
    }

    private func avatarRow(readerIds: Set<UUID>) -> some View {
        let shown = Array(group.members.prefix(Self.avatarLimit))
        let more = group.members.count - shown.count
        return HomeFlowLayout(spacing: ValleyTheme.Space.s, lineSpacing: 10) {
            ForEach(shown) { member in
                avatar(member, hasRead: readerIds.contains(member.id))
            }
            if more > 0 {
                VStack(spacing: 4) {
                    Text(verbatim: "+\(more)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ValleyTheme.metaText)
                        .minimumScaleFactor(0.5)
                        .frame(width: avatarSize, height: avatarSize)
                        .background(ValleyTheme.tileFill, in: Circle())
                    // Keeps the circle level with the avatars, which have a name underneath.
                    Text(verbatim: " ")
                        .font(.caption2)
                        .hidden()
                }
            }
        }
        // A new check lands on the one bounce the app allows: someone has read.
        .valleyAnimation(ValleyMotion.celebrate, value: readerIds)
    }

    private func avatar(_ member: GroupMember, hasRead: Bool) -> some View {
        let isMe = member.id == me
        let size = avatarSize
        return VStack(spacing: 4) {
            Circle()
                .fill(ValleyTheme.accentSoft)
                .frame(width: size, height: size)
                .overlay {
                    Text(member.initials)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ValleyTheme.accentText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .padding(4)
                }
                .overlay {
                    // The reader finds themselves at a glance.
                    if isMe {
                        Circle().strokeBorder(ValleyTheme.accent.opacity(0.45), lineWidth: 1.5)
                    }
                }
                .overlay(alignment: .bottomTrailing) {
                    if !member.flag.isEmpty {
                        Text(member.flag)
                            .font(.system(size: size * 0.36))
                            .offset(x: 3, y: 3)
                    }
                }
                .overlay(alignment: .topTrailing) {
                    if hasRead {
                        Image(systemName: "checkmark.circle.fill")
                            .symbolRenderingMode(.palette)
                            .foregroundStyle(.white, .green)
                            .font(.system(size: size * 0.4))
                            .background(Circle().fill(ValleyTheme.card).padding(-1.5))
                            .offset(x: 4, y: -4)
                            .transition(.scale(scale: 0.6).combined(with: .opacity))
                    }
                }
            Text(isMe ? PlanStrings.t(.you, lang) : member.name)
                .font(.caption2)
                .foregroundStyle(ValleyTheme.metaText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func progressRow(read: Int, total: Int) -> some View {
        let ring = min(ringMetric, 32)
        return HStack(spacing: ValleyTheme.Space.xs) {
            ReadingRing(fraction: total > 0 ? Double(read) / Double(total) : 0)
                .frame(width: ring, height: ring)
            Text(HomeStrings.t(.readOfTotal, lang, read, total))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(ValleyTheme.ink)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .contentTransition(.numericText())
        }
        .valleyAnimation(value: read)
    }

    private var languageRow: some View {
        HomeFlowLayout(spacing: 6, lineSpacing: 6) {
            Image(systemName: "globe")
                .font(.footnote)
                .foregroundStyle(ValleyTheme.metaText)
            ForEach(readingLanguages) { language in
                Text(language.displayName)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(ValleyTheme.ink)
                    .padding(.horizontal, ValleyTheme.Space.xs)
                    .padding(.vertical, ValleyTheme.Space.xxs)
                    .background(ValleyTheme.tileFill, in: .capsule)
            }
        }
    }

    // MARK: Accessibility

    /// "Reading together. Tan Family Cell Group. 2 of 3 read today. Read today: You, Wei. Reads in …"
    private func accessibilityText(readers: [GroupMember]) -> String {
        var parts = [HomeStrings.t(.readingTogether, lang), title]
        if isLoading {
            parts.append(ShellStrings.t(.loading, lang))
        } else if !group.members.isEmpty {
            parts.append(HomeStrings.t(.readOfTotal, lang, readers.count, group.members.count))
            if !readers.isEmpty {
                let names = readers.map { $0.id == me ? PlanStrings.t(.you, lang) : $0.name }
                parts.append(HomeStrings.t(.readersNames, lang, names.joined(separator: lang == .zhHans ? "、" : ", ")))
            }
            if group.isGroupMultilingual {
                parts.append(HomeStrings.t(.readsIn, lang, readingLanguages.map(\.displayName).joined(separator: ", ")))
            }
        }
        return parts.joined(separator: ". ")
    }
}

/// How many of the group have read today: a quiet track and an accent arc.
private struct ReadingRing: View {
    let fraction: Double

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.secondary.opacity(0.2), lineWidth: 3)
            Circle()
                .trim(from: 0, to: min(max(fraction, 0), 1))
                .stroke(ValleyTheme.accent, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        // The stroke is centred on the path; keep all of it inside the frame.
        .padding(1.5)
        .accessibilityHidden(true)
    }
}
