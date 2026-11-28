import SwiftUI

// OWNER: Kynaston (Lane D).
// One reflection bubble. Shows the reader's-language translation when there is one,
// with a quiet "Translated from X · View original" footer that toggles the original inline.

struct CommentRowView: View {
    let comment: GroupComment
    let author: GroupMember?
    let readerLang: AppLang
    let isMine: Bool

    @State private var showsOriginal = false

    var body: some View {
        let display = comment.displayText(for: readerLang)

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
                    Label(verse, systemImage: "book.closed")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Color.accentColor)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.accentColor.opacity(0.1), in: .capsule)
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
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(12)
        .background(isMine ? Color.accentColor.opacity(0.07) : Color.secondary.opacity(0.06),
                    in: .rect(cornerRadius: 16))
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
}
