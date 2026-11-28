import SwiftUI
import UIKit
import YouVersionPlatform

// PLAN 2.11.5 (W1-10). Pushed inside the verse sheet (.image). A square verse card on YouVersion
// verse art (or a plain gradient when the verse has none) that can be shared as a picture.
// The card only ever carries licensed text from VerseText, with "label · ABBR" and the copyright.

struct VerseImageSheet: View {
    private let ref: PassageRef
    private let lang: AppLang
    private let onDone: () -> Void

    @Environment(LibraryStore.self) private var library
    @State private var phase: Phase = .loading
    @State private var reload = 0

    private static let cardSide: CGFloat = 360

    private enum Phase: Equatable {
        case loading
        case ready(card: VerseCardContent, rendered: UIImage)
        case failed
        case notPermitted
    }

    init(ref: PassageRef, lang: AppLang, onDone: @escaping () -> Void) {
        self.ref = ref
        self.lang = lang
        self.onDone = onDone
    }

    /// Malay has no licensed Bible, so its card carries BSB (and says so above the card).
    private var textLang: AppLang { BibleService.hasNativeVersion(for: lang) ? lang : .en }
    private var versionId: Int { BibleService.versionId(for: textLang) }
    private var abbreviationForNotice: String {
        if case .ready(let card, _) = phase { return card.verse.abbreviation }
        return LicensedVerseLoader.knownAbbreviation(versionId) ?? "BSB"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if !BibleService.hasNativeVersion(for: lang) {
                    Label(VerseActionStrings.t(.noLicensed, lang, lang.displayName, abbreviationForNotice),
                          systemImage: "info.circle")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                content

                if library.syncState == .phoneOnly {
                    PhoneOnlyFootnote(lang: lang)
                }
            }
            .padding(ValleyTheme.margin)
        }
        .background(ValleyTheme.canvas)
        .navigationTitle(VerseActionStrings.t(.image, lang))
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(ShellStrings.t(.done, lang)) { onDone() }
            }
        }
        .task(id: "\(ref.id)|\(lang.rawValue)|\(reload)") { await load() }
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .loading:
            placeholderSquare {
                VersePlaceholder(phase: .loading, versionLabel: abbreviationForNotice, lang: lang, onRetry: retry)
            }
        case .failed:
            placeholderSquare {
                VersePlaceholder(phase: .failed, versionLabel: abbreviationForNotice, lang: lang, onRetry: retry)
            }
        case .notPermitted:
            placeholderSquare {
                VersePlaceholder(phase: .notPermitted, versionLabel: abbreviationForNotice, lang: lang, onRetry: retry)
            }
        case .ready(let card, let rendered):
            readyContent(card: card, rendered: rendered)
        }
    }

    private func readyContent(card: VerseCardContent, rendered: UIImage) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            // The on-screen card is the exact picture that will be shared.
            Image(uiImage: rendered)
                .resizable()
                .scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: ValleyTheme.cardRadius, style: .continuous))
                .shadow(color: .black.opacity(0.12), radius: 10, y: 3)
                .accessibilityElement()
                .accessibilityAddTraits(.isImage)
                .accessibilityLabel(card.accessibilityText)

            switch card.art {
            case .picture:
                EmptyView()
            case .noPicture:
                Label(LibraryActionStrings.t(.noImage, lang), systemImage: "photo")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            case .pictureFailed:
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Label(LibraryActionStrings.t(.imageFailed, lang), systemImage: "photo")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    RetryButton(lang: lang, action: retry)
                }
            }

            ShareLink(item: Image(uiImage: rendered),
                      preview: SharePreview(card.verse.attribution, image: Image(uiImage: rendered))) {
                Label(LibraryActionStrings.t(.shareImage, lang), systemImage: "square.and.arrow.up")
                    .font(.body.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
            .tint(ValleyTheme.accent)
            .controlSize(.large)
        }
    }

    private func placeholderSquare<Inner: View>(@ViewBuilder _ inner: () -> Inner) -> some View {
        inner()
            .padding(ValleyTheme.margin)
            .frame(maxWidth: .infinity, alignment: .leading)
            .aspectRatio(1, contentMode: .fit)
            .background(ValleyTheme.tileFill, in: RoundedRectangle(cornerRadius: ValleyTheme.cardRadius, style: .continuous))
    }

    private func retry() { reload += 1 }

    // MARK: Loading

    private func load() async {
        let startRef = ref
        let versionId = versionId
        let artTag = textLang.apiLanguageTag
        phase = .loading

        async let verse = LicensedVerseLoader.load(startRef, versionId: versionId)
        async let art = Self.loadArt(passageId: BibleService.restPassageId(startRef), languageTag: artTag)
        let (verseLoad, artOutcome) = await (verse, art)

        guard !Task.isCancelled, ref == startRef else { return }
        switch verseLoad {
        case .loading, .failed:
            phase = .failed
        case .notPermitted:
            phase = .notPermitted
        case .loaded(let licensed):
            let cardArt: VerseCardContent.Art
            switch artOutcome {
            case .picture(let data, let attribution):
                if let image = UIImage(data: data) {
                    cardArt = .picture(image, attribution: attribution)
                } else {
                    cardArt = .pictureFailed
                }
            case .noPicture:
                cardArt = .noPicture
            case nil:
                cardArt = .pictureFailed
            }
            let card = VerseCardContent(verse: licensed, art: cardArt, lang: lang)
            guard let rendered = Self.render(card) else {
                phase = .failed
                return
            }
            phase = .ready(card: card, rendered: rendered)
        }
    }

    private enum ArtOutcome: Sendable {
        case picture(Data, attribution: String)
        case noPicture
    }

    /// Verse art for this passage, bytes included, all inside one 10 s deadline. nil means the
    /// request failed or ran out of time; `.noPicture` means YouVersion has no picture for the verse.
    private nonisolated static func loadArt(passageId: String, languageTag: String) async -> ArtOutcome? {
        await withDeadline(VerseTiming.deadline) { () async -> ArtOutcome? in
            do {
                var images = try await YouVersionAPI.Images.images(passageID: passageId,
                                                                   languageRanges: [languageTag],
                                                                   pageSize: 10,
                                                                   pageToken: nil).images
                if images.isEmpty {
                    images = try await YouVersionAPI.Images.images(passageID: passageId,
                                                                   languageRanges: [],
                                                                   pageSize: 10,
                                                                   pageToken: nil).images
                }
                guard let first = images.first else { return .noPicture }
                // `url` is the complete image URL (query parameters included), not a size template.
                let (data, response) = try await URLSession.shared.data(from: first.url)
                if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) { return nil }
                let attribution = first.attribution.trimmingCharacters(in: .whitespacesAndNewlines)
                return .picture(data, attribution: attribution)
            } catch {
                return nil
            }
        }
    }

    @MainActor private static func render(_ card: VerseCardContent) -> UIImage? {
        let renderer = ImageRenderer(content: VerseCard(content: card).frame(width: cardSide, height: cardSide))
        renderer.scale = 3
        return renderer.uiImage
    }
}

// MARK: - Card

/// Everything the card draws. Rebuilt (and re-rendered) whenever the verse or its art changes.
private struct VerseCardContent: Equatable {
    enum Art: Equatable {
        case picture(UIImage, attribution: String)
        case noPicture
        case pictureFailed
    }

    let verse: LicensedVerse
    let art: Art
    let lang: AppLang   // the reader's language, for the "Image: …" credit

    var imageAttribution: String? {
        guard case .picture(_, let attribution) = art, !attribution.isEmpty else { return nil }
        return attribution
    }

    var accessibilityText: String {
        var parts = [verse.text, verse.attribution, verse.copyright]
        if let imageAttribution { parts.append(LibraryActionStrings.t(.imageBy, lang, imageAttribution)) }
        return parts.joined(separator: ". ")
    }
}

/// The square picture itself, drawn at 360 × 360 and rendered at 3×. Fixed light-on-dark colours
/// and a pinned Dynamic Type size, so the shared picture looks the same on every phone.
private struct VerseCard: View {
    let content: VerseCardContent

    private static let gradientTop = ValleyTheme.accent
    private static let gradientBottom = Color(red: 0x4A / 255, green: 0x17 / 255, blue: 0x2A / 255)

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            background
            LinearGradient(colors: [.clear, .black.opacity(0.35), .black.opacity(0.7)],
                           startPoint: .center, endPoint: .bottom)

            VStack(alignment: .leading, spacing: 10) {
                Spacer(minLength: 0)
                Text(content.verse.text)
                    .font(.title2.weight(.semibold))
                    .minimumScaleFactor(0.5)
                    .lineSpacing(2)
                    .shadow(color: .black.opacity(0.35), radius: 4, y: 1)
                VStack(alignment: .leading, spacing: 3) {
                    Text(content.verse.attribution)
                        .font(.subheadline.weight(.semibold))
                    Text(content.verse.copyright)
                        .font(.caption2)
                        .opacity(0.85)
                    if let attribution = content.imageAttribution {
                        Text(LibraryActionStrings.t(.imageBy, content.lang, attribution))
                            .font(.caption2)
                            .opacity(0.85)
                    }
                }
                .lineLimit(2)
            }
            .foregroundStyle(.white)
            .padding(24)
        }
        .environment(\.dynamicTypeSize, .large)
        .environment(\.colorScheme, .dark)
    }

    @ViewBuilder
    private var background: some View {
        if case .picture(let image, _) = content.art {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
                .clipped()
        } else {
            LinearGradient(colors: [Self.gradientTop, Self.gradientBottom],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }
}

#Preview {
    NavigationStack {
        VerseImageSheet(ref: .demoPassage, lang: .en, onDone: {})
    }
    .environment(LibraryStore())
}
