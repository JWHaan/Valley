//
//  PeekSheetView.swift
//  BridgeWord
//
//  Owner: Jiawei
//
//  The same verse in the user's heart language, in a native sheet, without
//  touching the reader behind it. Present with:
//
//      .sheet(item: $peekedRef) { PeekSheetView(ref: $0) }
//
//  - Header: localized reference + version abbreviation, e.g. "罗马书 8:28 · CSBS"
//  - Body: heart-language verse (large), primary-language verse (small, below)
//  - Prev / Next (buttons or horizontal swipe), ±2 verses context, Copy both
//  - Copyright caption for the heart-language version
//

import SwiftUI
import UIKit
import YouVersionPlatform

struct PeekSheetView: View {
    /// The verse that was tapped in the reader.
    let ref: PassageRef

    @Environment(LanguageProfileStore.self) private var profileStore
    @Environment(\.dismiss) private var dismiss

    /// Current single verse (moves with Prev / Next, independent of the reader).
    @State private var current: PassageRef
    @State private var showsContext = false
    @State private var verseCount: Int?
    @State private var headerTitle: String = ""
    @State private var versionAbbreviation: String?
    @State private var copyrightCaption: String?
    @State private var didCopy = false
    @State private var stepDirection: Edge = .trailing

    private static let contextVerses = 2

    init(ref: PassageRef) {
        self.ref = ref
        // Peek always works on one verse at a time.
        let start = ref.verseStart ?? 1
        _current = State(initialValue: PassageRef(bookId: ref.bookId, chapter: ref.chapter, verse: start))
    }

    private var primary: AppLang { profileStore.profile.primary }
    private var heart: AppLang { profileStore.profile.heart ?? profileStore.profile.primary }

    /// What we actually render: the current verse, or ±2 verses around it.
    private var displayedRef: PassageRef {
        showsContext ? current.expanded(by: Self.contextVerses, maxVerse: verseCount) : current
    }

    private var canGoBack: Bool { (current.verseStart ?? 1) > 1 }
    private var canGoForward: Bool {
        guard let verseCount, let verse = current.verseStart else { return true }
        return verse < verseCount
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    heartText
                    Divider()
                    primaryText
                    if let copyrightCaption {
                        Text(copyrightCaption)
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, 4)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
                .id(displayedRef) // drives the slide transition between verses
                .transition(.asymmetric(
                    insertion: .move(edge: stepDirection).combined(with: .opacity),
                    removal: .opacity
                ))
            }
            .contentShape(Rectangle())
            .gesture(swipeGesture)
            .safeAreaInset(edge: .bottom) { controls }
            .navigationTitle(headerTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(.secondary)
                            .font(.title3)
                    }
                    .accessibilityLabel("Close")
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .onAppear {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
        .task(id: heart) {
            async let abbreviation = BibleService.abbreviation(for: heart)
            async let caption = BibleService.copyrightCaption(for: heart)
            async let count = BibleService.verseCount(bookId: ref.bookId, chapter: ref.chapter, lang: heart)
            (versionAbbreviation, copyrightCaption, verseCount) = await (abbreviation, caption, count)
        }
        .task(id: [displayedRef.id, heart.rawValue, versionAbbreviation ?? ""]) {
            await updateHeader()
        }
    }

    // MARK: Text

    private var heartText: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(heart.displayName, systemImage: "heart.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .labelStyle(.titleAndIcon)

            BibleTextView(
                BibleService.bibleReference(displayedRef, lang: heart),
                // Note: SDK lineSpacing is a multiplier of fontSize (default 0.4), not points.
                textOptions: BibleTextOptions(fontSize: 21, lineSpacing: 0.5, renderHeadlines: false),
                selectedVerses: .constant([]),
                // With context on, dim the surrounding verses (iOS 18+) so the tapped one stands out.
                focusedReference: showsContext ? BibleService.bibleReference(current, lang: heart) : nil
            )
        }
    }

    private var primaryText: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(primary.displayName)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            BibleTextView(
                BibleService.bibleReference(displayedRef, lang: primary),
                textOptions: BibleTextOptions(
                    fontSize: 15,
                    textColor: .secondary,
                    renderHeadlines: false
                ),
                selectedVerses: .constant([]),
                focusedReference: showsContext ? BibleService.bibleReference(current, lang: primary) : nil
            )
        }
    }

    // MARK: Controls

    private var controls: some View {
        HStack(spacing: 12) {
            Button {
                step(-1)
            } label: {
                Image(systemName: "chevron.left")
                    .frame(width: 22, height: 22)
            }
            .disabled(!canGoBack)
            .accessibilityLabel("Previous verse")

            Button {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                    showsContext.toggle()
                }
                UISelectionFeedbackGenerator().selectionChanged()
            } label: {
                Label("±\(Self.contextVerses)", systemImage: "text.alignleft")
                    .font(.subheadline.weight(.medium))
                    .fixedSize()
            }
            .accessibilityLabel(showsContext ? "Hide surrounding verses" : "Show \(Self.contextVerses) verses either side")
            .tint(showsContext ? .accentColor : .secondary)

            Spacer(minLength: 0)

            Button {
                Task { await copyBoth() }
            } label: {
                Label(didCopy ? "Copied" : "Copy both", systemImage: didCopy ? "checkmark" : "doc.on.doc")
                    .font(.subheadline.weight(.medium))
                    .contentTransition(.symbolEffect(.replace))
            }

            Button {
                step(1)
            } label: {
                Image(systemName: "chevron.right")
                    .frame(width: 22, height: 22)
            }
            .disabled(!canGoForward)
            .accessibilityLabel("Next verse")
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .controlSize(.regular)
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(.bar)
    }

    private var swipeGesture: some Gesture {
        DragGesture(minimumDistance: 24)
            .onEnded { value in
                let dx = value.translation.width
                // Only react to clearly horizontal swipes so vertical sheet drags still work.
                guard abs(dx) > 60, abs(dx) > abs(value.translation.height) * 1.5 else { return }
                if dx < 0, canGoForward { step(1) }
                if dx > 0, canGoBack { step(-1) }
            }
    }

    private func step(_ offset: Int) {
        stepDirection = offset > 0 ? .trailing : .leading
        withAnimation(.spring(response: 0.32, dampingFraction: 0.9)) {
            current = current.stepped(by: offset, maxVerse: verseCount)
        }
        UISelectionFeedbackGenerator().selectionChanged()
    }

    // MARK: Header + copy

    private func updateHeader() async {
        let label = await BibleService.localizedLabel(for: displayedRef, lang: heart)
        if let versionAbbreviation {
            headerTitle = "\(label) · \(versionAbbreviation)"
        } else {
            headerTitle = label
        }
    }

    /// Copies e.g.
    ///   罗马书 8:28 (CSBS)
    ///   我们也知道……
    ///
    ///   Romans 8:28 (BSB)
    ///   And we know that……
    private func copyBoth() async {
        let shownRef = displayedRef
        async let heartPassage = try? BibleService.passageText(shownRef, lang: heart)
        async let primaryPassage = try? BibleService.passageText(shownRef, lang: primary)
        async let heartAbbr = BibleService.abbreviation(for: heart)
        async let primaryAbbr = BibleService.abbreviation(for: primary)
        let (h, p, ha, pa) = await (heartPassage, primaryPassage, heartAbbr, primaryAbbr)

        func block(_ passage: BibleService.PassageText?, _ abbr: String?) -> String? {
            guard let passage else { return nil }
            let version = abbr.map { " (\($0))" } ?? ""
            return "\(passage.reference)\(version)\n\(passage.content.trimmingCharacters(in: .whitespacesAndNewlines))"
        }

        let text = [block(h, ha), block(p, pa)].compactMap { $0 }.joined(separator: "\n\n")
        guard !text.isEmpty else {
            UINotificationFeedbackGenerator().notificationOccurred(.error)
            return
        }

        UIPasteboard.general.string = text
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        withAnimation { didCopy = true }
        try? await Task.sleep(for: .seconds(1.5))
        withAnimation { didCopy = false }
    }
}
