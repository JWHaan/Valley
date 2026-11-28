import SwiftUI

// Moved from PlanDayView.swift (PLAN 2.8). Today (W1-4), Community and the plan day reuse it.
// Expects LanguageProfileStore and GroupStore in the environment.

// MARK: - Progress strip

/// Today's readers, presence only: the members who have read this day, never who hasn't
/// (DESIGN_RATIONALE). It renders nothing until someone reads. A new reader's avatar arrives on
/// the celebrate spring, and a quiet caption names the latest check-in.
struct GroupProgressStrip: View {
    @Environment(LanguageProfileStore.self) private var languages
    @Environment(GroupStore.self) private var group
    let day: Int

    private var lang: AppLang { languages.profile.primary }

    private var readers: [GroupMember] {
        group.members.filter { group.isComplete(memberId: $0.id, day: day) }
    }

    var body: some View {
        let readers = self.readers
        VStack(alignment: .leading, spacing: 10) {
            if !readers.isEmpty {
                HStack(spacing: 14) {
                    ForEach(readers) { member in
                        avatar(member)
                            .transition(.opacity.combined(with: .scale(scale: 0.6)))
                    }
                }
            }

            if let checkIn = group.latestCheckIn, checkIn.day == day,
               let member = group.member(checkIn.memberId) {
                Text(caption(member: member, checkIn: checkIn))
                    .font(.footnote)
                    .foregroundStyle(ValleyTheme.metaText)
                    .transition(.opacity)
                    .id(checkIn.memberId)
            }
        }
        .valleyAnimation(ValleyMotion.celebrate, value: readers.map(\.id))
        .valleyAnimation(value: group.latestCheckIn)
    }

    private func avatar(_ member: GroupMember) -> some View {
        let name = member.id == languages.currentMemberId ? PlanStrings.t(.you, lang) : member.name
        return VStack(spacing: 4) {
            ZStack(alignment: .bottomTrailing) {
                Circle()
                    .fill(ValleyTheme.accentSoft)
                    .frame(width: 44, height: 44)
                    .overlay {
                        Text(member.initials)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(ValleyTheme.accentText)
                    }
                Image(systemName: "checkmark.circle.fill")
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, .green)
                    .font(.system(size: 16))
            }
            Text(name)
                .font(.caption2)
                .foregroundStyle(ValleyTheme.metaText)
                .lineLimit(1)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(PlanStrings.t(.finishedDay, lang, name, day))
    }

    private func caption(member: GroupMember, checkIn: MemberProgress) -> String {
        let finished = PlanStrings.t(.finishedDay, lang, member.name, checkIn.day)
        // Hide the language tag entirely for a monolingual group.
        guard group.isGroupMultilingual else { return finished }
        return finished + " · " + PlanStrings.t(.readIn, lang, checkIn.readLang.displayName)
    }
}
