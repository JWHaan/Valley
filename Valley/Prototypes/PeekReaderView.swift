//
//  PeekReaderView.swift
//
//  Tap a verse → "Peek LSG" → that verse drops down underneath in another language.
//  The peek language (and the reading language) can be changed at any time; open
//  peeks update in place and you stay on the same verse.
//
//  Drop-in SwiftUI file. Requires iOS 17+.
//  Usage:  PeekReaderView()   (e.g. as a tab, or pushed from your Bible screen)
//
//  Scripture: World English Bible, Reina-Valera 1909, Louis Segond 1910,
//  Luther 1912 — all public domain. Replace `PeekSampleBible` with your real data source.
//

import SwiftUI

// MARK: - Model

struct BibleTranslation: Identifiable, Hashable {
    let id: String          // short code, e.g. "LSG"
    let name: String        // "Louis Segond 1910"
    let language: String    // "Français"
    let bookName: String    // "1 Jean"
    let heading: String     // section heading for the sample passage
    let verses: [Int: String]

    func text(_ verse: Int) -> String { verses[verse] ?? "" }
}

enum PeekSampleBible {
    static let chapter = 4
    static let verseNumbers = Array(7...16)
    static let all: [BibleTranslation] = [web, rvr1909, lsg, lut1912]

    static func translation(_ id: String) -> BibleTranslation {
        all.first { $0.id == id } ?? web
    }

    static let web = BibleTranslation(
        id: "WEB", name: "World English Bible", language: "English",
        bookName: "1 John", heading: "God Is Love",
        verses: [
            7: "Beloved, let's love one another, for love is of God; and everyone who loves has been born of God, and knows God.",
            8: "He who doesn't love doesn't know God, for God is love.",
            9: "By this God's love was revealed in us, that God has sent his one and only Son into the world that we might live through him.",
            10: "In this is love, not that we loved God, but that he loved us, and sent his Son as the atoning sacrifice for our sins.",
            11: "Beloved, if God loved us in this way, we also ought to love one another.",
            12: "No one has seen God at any time. If we love one another, God remains in us, and his love has been perfected in us.",
            13: "By this we know that we remain in him and he in us, because he has given us of his Spirit.",
            14: "We have seen and testify that the Father has sent the Son as the Savior of the world.",
            15: "Whoever confesses that Jesus is the Son of God, God remains in him, and he in God.",
            16: "We know and have believed the love which God has for us. God is love, and he who remains in love remains in God, and God remains in him.",
        ])

    static let rvr1909 = BibleTranslation(
        id: "RVR1909", name: "Reina-Valera 1909", language: "Español",
        bookName: "1 Juan", heading: "Dios es amor",
        verses: [
            7: "Carísimos, amémonos unos á otros; porque el amor es de Dios. Cualquiera que ama, es nacido de Dios, y conoce á Dios.",
            8: "El que no ama, no conoce á Dios; porque Dios es amor.",
            9: "En esto se mostró el amor de Dios para con nosotros, en que Dios envió su Hijo unigénito al mundo, para que vivamos por él.",
            10: "En esto consiste el amor: no que nosotros hayamos amado á Dios, sino que él nos amó á nosotros, y ha enviado á su Hijo en propiciación por nuestros pecados.",
            11: "Amados, si Dios así nos ha amado, debemos también nosotros amarnos unos á otros.",
            12: "Ninguno vió jamás á Dios. Si nos amamos unos á otros, Dios está en nosotros, y su amor es perfecto en nosotros.",
            13: "En esto conocemos que estamos en él, y él en nosotros, en que nos ha dado de su Espíritu.",
            14: "Y nosotros hemos visto y testificamos que el Padre ha enviado al Hijo para ser Salvador del mundo.",
            15: "Cualquiera que confesare que Jesús es el Hijo de Dios, Dios está en él, y él en Dios.",
            16: "Y nosotros hemos conocido y creído el amor que Dios tiene para con nosotros. Dios es amor; y el que vive en amor, vive en Dios, y Dios en él.",
        ])

    static let lsg = BibleTranslation(
        id: "LSG", name: "Louis Segond 1910", language: "Français",
        bookName: "1 Jean", heading: "Dieu est amour",
        verses: [
            7: "Bien-aimés, aimons-nous les uns les autres; car l'amour est de Dieu, et quiconque aime est né de Dieu et connaît Dieu.",
            8: "Celui qui n'aime pas n'a pas connu Dieu, car Dieu est amour.",
            9: "L'amour de Dieu a été manifesté envers nous en ce que Dieu a envoyé son Fils unique dans le monde, afin que nous vivions par lui.",
            10: "Et cet amour consiste, non point en ce que nous avons aimé Dieu, mais en ce qu'il nous a aimés et a envoyé son Fils comme victime expiatoire pour nos péchés.",
            11: "Bien-aimés, si Dieu nous a ainsi aimés, nous devons aussi nous aimer les uns les autres.",
            12: "Personne n'a jamais vu Dieu; si nous nous aimons les uns les autres, Dieu demeure en nous, et son amour est parfait en nous.",
            13: "Nous connaissons que nous demeurons en lui, et qu'il demeure en nous, en ce qu'il nous a donné de son Esprit.",
            14: "Et nous, nous avons vu et nous attestons que le Père a envoyé le Fils comme Sauveur du monde.",
            15: "Celui qui confessera que Jésus est le Fils de Dieu, Dieu demeure en lui, et lui en Dieu.",
            16: "Et nous, nous avons connu l'amour que Dieu a pour nous, et nous y avons cru. Dieu est amour; et celui qui demeure dans l'amour demeure en Dieu, et Dieu demeure en lui.",
        ])

    static let lut1912 = BibleTranslation(
        id: "LUT1912", name: "Luther 1912", language: "Deutsch",
        bookName: "1. Johannes", heading: "Gott ist die Liebe",
        verses: [
            7: "Ihr Lieben, lasset uns untereinander liebhaben; denn die Liebe ist von Gott, und wer liebhat, der ist von Gott geboren und kennt Gott.",
            8: "Wer nicht liebhat, der kennt Gott nicht; denn Gott ist die Liebe.",
            9: "Daran ist erschienen die Liebe Gottes gegen uns, daß Gott seinen eingebornen Sohn gesandt hat in die Welt, daß wir durch ihn leben sollen.",
            10: "Darin steht die Liebe: nicht, daß wir Gott geliebt haben, sondern daß er uns geliebt hat und gesandt seinen Sohn zur Versöhnung für unsre Sünden.",
            11: "Ihr Lieben, hat uns Gott also geliebt, so sollen wir uns auch untereinander lieben.",
            12: "Niemand hat Gott jemals gesehen. So wir uns untereinander lieben, so bleibt Gott in uns, und seine Liebe ist völlig in uns.",
            13: "Daran erkennen wir, daß wir in ihm bleiben und er in uns, daß er uns von seinem Geist gegeben hat.",
            14: "Und wir haben gesehen und zeugen, daß der Vater den Sohn gesandt hat zum Heiland der Welt.",
            15: "Welcher nun bekennt, daß Jesus Gottes Sohn ist, in dem bleibt Gott und er in Gott.",
            16: "Und wir haben erkannt und geglaubt die Liebe, die Gott zu uns hat. Gott ist die Liebe; und wer in der Liebe bleibt, der bleibt in Gott und Gott in ihm.",
        ])
}

// MARK: - State

enum TranslationSlot: String, Identifiable {
    case reading, peek
    var id: String { rawValue }
}

@Observable
final class PeekReaderModel {
    /// Translation the chapter is read in.
    var readingID: String { didSet { defaults.set(readingID, forKey: Keys.reading) } }
    /// Translation that Peek drops down in.
    var peekID: String { didSet { defaults.set(peekID, forKey: Keys.peek) } }
    /// Verse number → highlight color (hex), shared across languages.
    var highlights: [Int: String] { didSet { saveHighlights() } }

    var openPeeks: Set<Int> = []
    var selectedVerse: Int?
    /// Verse currently at the top of the screen (tracked by the scroll view).
    var topVerse: Int?

    @ObservationIgnored private let defaults: UserDefaults
    private enum Keys {
        static let reading = "peekReader.reading"
        static let peek = "peekReader.peek"
        static let highlights = "peekReader.highlights"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        readingID = defaults.string(forKey: Keys.reading) ?? "WEB"
        peekID = defaults.string(forKey: Keys.peek) ?? "LSG"
        let stored = defaults.dictionary(forKey: Keys.highlights) as? [String: String] ?? ["11": "#FDE7A8"]
        highlights = Dictionary(uniqueKeysWithValues: stored.compactMap { k, v in Int(k).map { ($0, v) } })
    }

    var reading: BibleTranslation { PeekSampleBible.translation(readingID) }
    var peek: BibleTranslation { PeekSampleBible.translation(peekID) }

    func currentID(for slot: TranslationSlot) -> String {
        slot == .reading ? readingID : peekID
    }

    func tap(_ verse: Int) {
        selectedVerse = (selectedVerse == verse) ? nil : verse
    }

    func togglePeek(_ verse: Int) {
        if openPeeks.contains(verse) { openPeeks.remove(verse) } else { openPeeks.insert(verse) }
        selectedVerse = nil
    }

    func closePeek(_ verse: Int) { openPeeks.remove(verse) }

    func setHighlight(_ hex: String?, for verse: Int) {
        highlights[verse] = hex
        selectedVerse = nil
    }

    /// Choosing the language the other slot already uses swaps the two.
    func choose(_ id: String, for slot: TranslationSlot) {
        switch slot {
        case .reading:
            if id == peekID { peekID = readingID }
            readingID = id
        case .peek:
            if id == readingID { readingID = peekID }
            peekID = id
        }
    }

    private func saveHighlights() {
        defaults.set(Dictionary(uniqueKeysWithValues: highlights.map { (String($0.key), $0.value) }),
                     forKey: Keys.highlights)
    }
}

// MARK: - Reader screen

struct PeekReaderView: View {
    @State private var model = PeekReaderModel()
    @State private var pickingSlot: TranslationSlot?

    private let accent = Color(red: 0.91, green: 0.26, blue: 0.23)

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        chapterHeader
                        LazyVStack(alignment: .leading, spacing: 14) {
                            ForEach(PeekSampleBible.verseNumbers, id: \.self) { n in
                                verseBlock(n).id(n)
                            }
                        }
                        .scrollTargetLayout()
                    }
                    .padding(.horizontal, 22)
                    .padding(.bottom, 140)
                }
                .scrollPosition(id: $model.topVerse, anchor: .top)
                .sheet(item: $pickingSlot) { slot in
                    TranslationPickerSheet(slot: slot, currentID: model.currentID(for: slot), accent: accent) { id in
                        let anchor = model.topVerse
                        withAnimation(.snappy) { model.choose(id, for: slot) }
                        // Keep the reader on the same verse after the text re-flows.
                        if let anchor {
                            DispatchQueue.main.async { proxy.scrollTo(anchor, anchor: .top) }
                        }
                    }
                    .presentationDetents([.medium])
                }
            }
            .safeAreaInset(edge: .bottom) {
                if let verse = model.selectedVerse {
                    actionBar(for: verse)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.snappy, value: model.selectedVerse)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
        }
    }

    // MARK: Pieces

    private var chapterHeader: some View {
        VStack(spacing: 4) {
            Text(model.reading.bookName.uppercased())
                .font(.footnote.weight(.semibold))
                .tracking(2)
                .foregroundStyle(.secondary)
            Text("\(PeekSampleBible.chapter)")
                .font(.system(size: 56, design: .serif))
            Text(model.reading.heading)
                .font(.subheadline.weight(.bold))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 14)
                .padding(.bottom, 6)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 16)
    }

    @ViewBuilder
    private func verseBlock(_ n: Int) -> some View {
        let isSelected = model.selectedVerse == n
        VStack(alignment: .leading, spacing: 8) {
            Text("\(Text("\(n)").font(.caption2.weight(.semibold)).foregroundStyle(.secondary).baselineOffset(8)) \(model.reading.text(n))")
                .font(.system(size: 20, design: .serif))
                .lineSpacing(7)
                .padding(.horizontal, 4)
                .padding(.vertical, 2)
                .background(highlightColor(for: n), in: RoundedRectangle(cornerRadius: 4))
                .underline(isSelected, pattern: .dot, color: .secondary)
                .contentShape(Rectangle())
                .onTapGesture { model.tap(n) }
                .accessibilityAddTraits(.isButton)
                .accessibilityHint("Double-tap for highlight and peek options")

            if model.openPeeks.contains(n) {
                PeekCard(
                    verse: n,
                    translation: model.peek,
                    accent: accent,
                    onChange: { pickingSlot = .peek },
                    onClose: { withAnimation(.snappy) { model.closePeek(n) } }
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .top).combined(with: .opacity),
                    removal: .opacity))
            }
        }
    }

    private func actionBar(for verse: Int) -> some View {
        HStack(spacing: 10) {
            ForEach(Self.swatches, id: \.self) { hex in
                Button {
                    model.setHighlight(hex.isEmpty ? nil : hex, for: verse)
                } label: {
                    Circle()
                        .fill(hex.isEmpty ? Color.white : Color(peekHex: hex))
                        .frame(width: 28, height: 28)
                        .overlay(Circle().stroke(Color.black.opacity(0.12)))
                        .overlay {
                            if hex.isEmpty { Image(systemName: "xmark").font(.caption2.bold()).foregroundStyle(.secondary) }
                        }
                }
                .accessibilityLabel(hex.isEmpty ? "Remove highlight" : "Highlight")
            }
            Spacer(minLength: 4)
            Button {
                withAnimation(.snappy) { model.togglePeek(verse) }
            } label: {
                Label(model.openPeeks.contains(verse) ? "Hide" : "Peek \(model.peek.id)", systemImage: "eye")
                    .font(.subheadline.weight(.semibold))
            }
            .buttonStyle(.borderedProminent)
            .tint(accent)
        }
        .padding(12)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
        .shadow(color: .black.opacity(0.15), radius: 14, y: 6)
        .padding(.horizontal, 14)
        .padding(.bottom, 8)
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Text("\(model.reading.bookName) \(PeekSampleBible.chapter)")
                .font(.headline)
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button { pickingSlot = .reading } label: {
                Text("\(model.reading.id) ▾").font(.footnote.weight(.bold))
            }
            .accessibilityLabel("Reading translation, \(model.reading.name)")

            Button { pickingSlot = .peek } label: {
                Label("\(model.peek.id) ▾", systemImage: "eye")
                    .labelStyle(.titleAndIcon)
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(accent)
            }
            .accessibilityLabel("Peek language, \(model.peek.name)")
        }
    }

    private func highlightColor(for verse: Int) -> Color {
        model.highlights[verse].map { Color(peekHex: $0) } ?? .clear
    }

    private static let swatches = ["#FDE7A8", "#CDECCD", "#CFE3FB", "#F9D2DC", ""]
}

// MARK: - Peek card (the drop-down)

private struct PeekCard: View {
    let verse: Int
    let translation: BibleTranslation
    let accent: Color
    let onChange: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 12) {
                Text("\(translation.id) · \(translation.language) · \(PeekSampleBible.chapter):\(verse)")
                    .font(.caption2.weight(.bold))
                    .tracking(0.5)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Change", action: onChange)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(accent)
                Button(action: onClose) {
                    Image(systemName: "xmark").font(.caption2.weight(.bold))
                }
                .foregroundStyle(.secondary)
                .accessibilityLabel("Close peek")
            }
            Text(translation.text(verse))
                .font(.system(size: 17, design: .serif))
                .lineSpacing(4)
                .contentTransition(.opacity)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground))
        .overlay(alignment: .leading) { Rectangle().fill(accent).frame(width: 3) }
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .animation(.snappy, value: translation.id)
    }
}

// MARK: - Translation picker

private struct TranslationPickerSheet: View {
    let slot: TranslationSlot
    let currentID: String
    let accent: Color
    let onPick: (String) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(PeekSampleBible.all) { t in
                Button {
                    onPick(t.id)
                    dismiss()
                } label: {
                    HStack(spacing: 12) {
                        Text(t.id)
                            .font(.system(size: 10, weight: .heavy))
                            .frame(width: 46, height: 46)
                            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(t.language).font(.body.weight(.semibold))
                            Text(t.name).font(.footnote).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if t.id == currentID {
                            Image(systemName: "checkmark").fontWeight(.bold).foregroundStyle(accent)
                        }
                    }
                }
                .foregroundStyle(.primary)
            }
            .listStyle(.plain)
            .navigationTitle(slot == .reading ? "Reading in" : "Peek language")
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .top) {
                Text(slot == .reading
                     ? "You'll stay on the same verse."
                     : "Verses you peek at will drop down in this language.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal)
                    .padding(.bottom, 4)
            }
        }
    }
}

// MARK: - Helpers

private extension Color {
    init(peekHex hex: String) {
        let value = UInt64(hex.drop(while: { $0 == "#" }), radix: 16) ?? 0
        self.init(red: Double((value >> 16) & 0xFF) / 255,
                  green: Double((value >> 8) & 0xFF) / 255,
                  blue: Double(value & 0xFF) / 255)
    }
}

#Preview {
    PeekReaderView()
}
