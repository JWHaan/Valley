import SwiftUI
import YouVersionPlatform

// OWNER: Kynaston.
//
// The bar that slides up when you tap a verse, rebuilt to match the YouVersion SDK's own
// `BibleReaderDrawer` (the one the standard YouVersion reader shows): a grabber, then a
// horizontally scrolling row of rounded tiles — the six YouVersion highlight colours, Copy and
// Share — plus one extra tile in the same style: Peek (the verse in your heart language).
//
// Sizes, colours and the checkmark image are taken from the SDK
// (YouVersionPlatformReader/Components/BibleReaderDrawer.swift and ReaderThemes.swift).
// The highlight palette is Valley's HighlightColor, and highlights are read and written through
// LibraryStore, so they match the verse sheet, You > Highlights and the standard reader.
// Copy / Share text comes from the parent, built with VerseShareText (same as VerseActionSheet).

struct VerseActionDrawer: View {
    let selection: Set<BibleReference>
    let uiLang: AppLang
    /// Peek tile: "Peek in 简体中文", or nil to hide it.
    let peekTitle: String?
    let isPeekOpen: Bool
    /// What Copy writes and Share sends; nil while the verse text is still loading.
    let copyText: String?
    let shareText: String?
    let onPeek: () -> Void
    let onCopy: () -> Void
    /// Called after a highlight colour is added or removed (the parent clears the selection).
    let onHighlightChanged: () -> Void
    /// Opens Valley's full verse sheet (Translate, Compare, Image, Note, Save, Pray).
    var onMore: (() -> Void)? = nil

    @Environment(\.colorScheme) private var colorScheme
    @Environment(LibraryStore.self) private var library

    private let buttonHeight: CGFloat = 55
    private let darkModeHighlightOpacity = 0.2

    private var isDark: Bool { colorScheme == .dark }
    // ReaderThemes.swift colours.
    private var canvas: Color { isDark ? Color(hex: "121212") : Color(hex: "ffffff") }
    private var surfaceTertiary: Color { isDark ? Color(hex: "353333") : Color(hex: "EDEBEB") }
    private var textPrimary: Color { isDark ? Color(hex: "ffffff") : Color(hex: "121212") }
    private var textMuted: Color { isDark ? Color(hex: "bfbdbd") : Color(hex: "636161") }

    var body: some View {
        VStack(spacing: 0) {
            Divider()
            Rectangle()
                .frame(width: 30, height: 2)
                .padding(.top, 4)
                .padding(.bottom, 8)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    if let peekTitle {
                        tile(imageName: isPeekOpen ? "eye.slash" : "eye",
                             text: isPeekOpen ? InlinePeekStrings.t(.hide, uiLang) : peekTitle,
                             action: onPeek)
                    }
                    highlightColorButtons
                    tile(imageName: "square.on.square", text: VerseActionStrings.t(.copy, uiLang), action: onCopy)
                        .disabled(copyText == nil)
                        .opacity(copyText == nil ? 0.5 : 1)
                        .accessibilityValue(copyText == nil ? ShellStrings.t(.loading, uiLang) : "")
                    shareTile
                    if let onMore {
                        tile(imageName: "ellipsis.circle", text: InlinePeekStrings.t(.more, uiLang), action: onMore)
                    }
                }
                .padding(.horizontal, 24)
            }
            .padding(.bottom, 16)
        }
        .foregroundStyle(textMuted)
        .background(canvas)
    }

    // MARK: Highlight colours

    private func color(of ref: BibleReference) -> HighlightColor? {
        library.highlightColor(for: PassageRef(ref), versionId: ref.versionId)
    }

    /// Like the SDK: colours on any selected verse can be removed; colours not on every selected
    /// verse can be added (to all of them).
    private var highlightColorButtons: some View {
        let used = Set(selection.compactMap(color(of:)))
        let toRemove = HighlightColor.allCases.filter(used.contains)
        let toAdd = HighlightColor.allCases.filter { c in !selection.allSatisfy { color(of: $0) == c } }
        return HStack(spacing: 0) {
            ForEach(toRemove, id: \.self) { highlight in
                Button {
                    for ref in selection where color(of: ref) == highlight {
                        library.setHighlight(PassageRef(ref), versionId: ref.versionId, color: nil)
                    }
                    onHighlightChanged()
                } label: {
                    circle(highlight.trayFill)
                        .overlay(
                            Image("highlight_checkmark", bundle: .YouVersionUIBundle)
                                .renderingMode(.template)
                                .foregroundStyle(isDark ? Color.white : Color(hex: "#121212"))
                        )
                }
                .buttonStyle(.valleyPress)
                .accessibilityLabel(VerseActionStrings.t(.removeHighlight, uiLang) + ", "
                                    + LibraryActionStrings.t(highlight.trayNameKey, uiLang))
            }
            ForEach(toAdd, id: \.self) { highlight in
                Button {
                    for ref in selection {
                        library.setHighlight(PassageRef(ref), versionId: ref.versionId, color: highlight)
                    }
                    onHighlightChanged()
                } label: { circle(highlight.trayFill) }
                    .buttonStyle(.valleyPress)
                    .accessibilityLabel(LibraryActionStrings.t(highlight.trayNameKey, uiLang))
                    .accessibilityHint(VerseActionStrings.t(.highlight, uiLang))
            }
        }
        .padding(.horizontal, ValleyTheme.Space.xs)
        .frame(height: buttonHeight)
        .background(RoundedRectangle(cornerRadius: 12).fill(surfaceTertiary))
        .foregroundStyle(textPrimary)
    }

    private func circle(_ color: Color) -> some View {
        Circle()
            .fill(color.opacity(isDark ? darkModeHighlightOpacity : 1))
            .overlay(
                Circle().strokeBorder(isDark ? Color.white.opacity(0.2) : Color(hex: "#121212").opacity(0.2), lineWidth: 1)
            )
            .frame(width: 36, height: 36)
            // 44 pt hit area around the 36 pt swatch (the row's pitch stays about the same).
            .frame(width: 44, height: buttonHeight)
            .contentShape(.rect)
    }

    // MARK: Tiles

    @ViewBuilder private var shareTile: some View {
        let title = VerseActionStrings.t(.share, uiLang)
        if let shareText {
            ShareLink(item: shareText) {
                tileLabel(imageName: "square.and.arrow.up", text: title)
            }
            .buttonStyle(.valleyPress)
        } else {
            Button {} label: { tileLabel(imageName: "square.and.arrow.up", text: title) }
                .disabled(true)
                .opacity(0.5)
                .accessibilityValue(ShellStrings.t(.loading, uiLang))
        }
    }

    private func tile(imageName: String, text: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { tileLabel(imageName: imageName, text: text) }
            .buttonStyle(.valleyPress)
    }

    private func tileLabel(imageName: String, text: String) -> some View {
        VStack(spacing: 0) {
            Image(systemName: imageName)
                .padding(.bottom, 6)
            Text(text)
                .lineLimit(1)
        }
        .padding(.horizontal, 12)
        .frame(height: buttonHeight)
        .background(RoundedRectangle(cornerRadius: 12).fill(surfaceTertiary))
        .foregroundStyle(textPrimary)
        .font(YouVersionFonts.labelMedium)
    }
}
