import SwiftUI
import YouVersionPlatform

struct CardView: View {
    @ScaledMetric(relativeTo: .body) private var scriptureSize: CGFloat = 18

    var body: some View {
        BibleCardView(
            reference: BibleReference(
                versionId: 3034, bookId: "2CO", chapter: 1, verseStart: 3, verseEnd: 4
            ),
            fontSize: scriptureSize,
            showVersionPicker: true
        )
    }
}

#Preview {
    VStack {
        Divider()
        CardView()
        Divider()
        Spacer()
    }
    .padding(.vertical, 8)
}
