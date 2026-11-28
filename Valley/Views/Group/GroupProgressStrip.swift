import SwiftUI

// Moved unchanged from PlanDayView.swift (PLAN 2.8). W0 owns the move; Today (W1-4) reuses it.
// Expects LanguageProfileStore and GroupStore in the environment.

// MARK: - Progress strip

/// Avatars for every member with live checkmarks, plus a quiet caption when someone checks in.
struct GroupProgressStrip: View {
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
