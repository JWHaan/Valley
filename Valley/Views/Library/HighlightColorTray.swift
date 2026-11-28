import SwiftUI
import UIKit

// PLAN 2.11.5 (W1-10). Shown as the first item of the verse sheet, above the action tiles.
// Grey pill like YouVersion's: the three tray colours, then a cluster of the other three that
// expands the row in place, then Remove while the verse is highlighted.

struct HighlightColorTray: View {
    private let ref: PassageRef
    private let versionId: Int

    @Environment(LibraryStore.self) private var library
    @Environment(LanguageProfileStore.self) private var languages
    @State private var expanded = false

    private static let swatchSize: CGFloat = 32
    private static let hitSize: CGFloat = 44
    private static let extraColors: [HighlightColor] = HighlightColor.allCases.filter { !HighlightColor.trayDefaults.contains($0) }

    init(ref: PassageRef, versionId: Int) {
        self.ref = ref
        self.versionId = versionId
    }

    private var lang: AppLang { languages.profile.primary }
    private var current: HighlightColor? { library.highlightColor(for: ref, versionId: versionId) }
    private var visibleColors: [HighlightColor] { expanded ? HighlightColor.trayDefaults + Self.extraColors : HighlightColor.trayDefaults }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 2) {
                ForEach(visibleColors) { color in
                    swatch(color)
                }
                expandToggle
                if current != nil {
                    removeButton
                        .transition(.opacity.combined(with: .scale(scale: 0.8)))
                }
            }
            .padding(.horizontal, 5)
            .frame(minHeight: ValleyTheme.actionTileHeight)
        }
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        .background(ValleyTheme.chipFill, in: RoundedRectangle(cornerRadius: ValleyTheme.actionTileRadius, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: ValleyTheme.actionTileRadius, style: .continuous))
        .animation(.snappy(duration: 0.22), value: expanded)
        .animation(.snappy(duration: 0.22), value: current)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(LibraryActionStrings.t(.trayLabel, lang))
        .onAppear { revealCurrentIfHidden() }
        .onChange(of: ref) { _, _ in
            expanded = false
            revealCurrentIfHidden()
        }
    }

    // MARK: Pieces

    private func swatch(_ color: HighlightColor) -> some View {
        let isCurrent = color == current
        return Button {
            choose(color)
        } label: {
            ZStack {
                if isCurrent {
                    Circle()
                        .strokeBorder(ValleyTheme.ink, lineWidth: 2)
                        .frame(width: Self.swatchSize + 8, height: Self.swatchSize + 8)
                }
                Circle()
                    .fill(color.trayFill)
                    .overlay(Circle().strokeBorder(.black.opacity(0.08), lineWidth: 1))
                    .frame(width: Self.swatchSize, height: Self.swatchSize)
                if isCurrent {
                    Image(systemName: "checkmark")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(.black.opacity(0.75))
                }
            }
            .frame(width: Self.hitSize, height: Self.hitSize)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(LibraryActionStrings.t(color.trayNameKey, lang))
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }

    /// Collapsed: the three hidden colours stacked like YouVersion's "more" cluster.
    /// Expanded: a chevron that folds the row back to the three tray colours.
    private var expandToggle: some View {
        Button {
            expanded.toggle()
        } label: {
            Group {
                if expanded {
                    Image(systemName: "chevron.backward.circle")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                } else {
                    ZStack {
                        ForEach(Array(Self.extraColors.enumerated()), id: \.element) { index, color in
                            Circle()
                                .fill(color.trayFill)
                                .overlay(Circle().strokeBorder(ValleyTheme.chipFill, lineWidth: 2))
                                .frame(width: 22, height: 22)
                                .offset(x: CGFloat(index - 1) * 8)
                                .zIndex(index == 0 ? 2 : (index == 1 ? 1 : 0))
                        }
                    }
                }
            }
            .frame(width: Self.hitSize, height: Self.hitSize)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(expanded
                            ? LibraryActionStrings.t(.fewerColors, lang)
                            : VerseActionStrings.t(.moreColors, lang))
    }

    private var removeButton: some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            library.setHighlight(ref, versionId: versionId, color: nil)
        } label: {
            Image(systemName: "xmark.circle")
                .font(.title2)
                .foregroundStyle(.secondary)
                .frame(width: Self.hitSize, height: Self.hitSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(VerseActionStrings.t(.removeHighlight, lang))
    }

    // MARK: Actions

    private func choose(_ color: HighlightColor) {
        guard color != current else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        library.setHighlight(ref, versionId: versionId, color: color)
    }

    /// A verse highlighted in green, pink or purple opens with all six showing, so its colour is visible.
    private func revealCurrentIfHidden() {
        if let current, !HighlightColor.trayDefaults.contains(current) { expanded = true }
    }
}

// MARK: - Colour helpers

extension HighlightColor {
    /// The stored hex value as a colour. Highlights are pastel on purpose, in light and dark mode.
    var trayFill: Color {
        let value = Int(rawValue, radix: 16) ?? 0xFFEC5B
        return Color(red: Double((value >> 16) & 0xFF) / 255,
                     green: Double((value >> 8) & 0xFF) / 255,
                     blue: Double(value & 0xFF) / 255)
    }

    /// The colour's name, for VoiceOver.
    var trayNameKey: LibraryActionStrings.Key {
        switch self {
        case .yellow: .cYellow
        case .green: .cGreen
        case .blue: .cBlue
        case .orange: .cOrange
        case .pink: .cPink
        case .purple: .cPurple
        }
    }
}

#Preview {
    HighlightColorTray(ref: .demoPassage, versionId: BibleService.versionId(for: .en))
        .padding(23)
        .environment(LibraryStore())
        .environment(LanguageProfileStore(defaults: UserDefaults(suiteName: "preview") ?? .standard))
}
