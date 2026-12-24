import SwiftUI

/// The headings, cards and rows of Zetesis and AnaZetesis.
struct PageTitle: View {
    let title: String
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(Brand.serif(28))
            Text(text).font(.title3).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.bottom, 20)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

struct Card<Content: View>: View {
    var isMarked = false
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 10)
                .fill(isMarked ? AnyShapeStyle(Brand.accent.opacity(0.10)) : AnyShapeStyle(.background.secondary)))
            .overlay(RoundedRectangle(cornerRadius: 10)
                .strokeBorder(isMarked ? Brand.accent.opacity(0.45) : Color.primary.opacity(0.08)))
    }
}

/// An icon, a line in bold and one under it, with something to press at the end.
struct CardRow<Trailing: View>: View {
    let icon: String
    let title: String
    let text: String
    @ViewBuilder let trailing: Trailing

    var body: some View {
        Card {
            HStack(spacing: 14) {
                Image(systemName: icon).font(.title2).foregroundStyle(Brand.accent).frame(width: 30)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline)
                    Text(text).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 12)
                trailing
            }
        }
    }
}

/// Books on a shelf along the top of a page.
struct ShelfBanner: View {
    var height: CGFloat = 132

    var body: some View {
        Color.clear
            .frame(height: height)
            .overlay(alignment: .bottom) { Image(nsImage: Brand.shelfArt).resizable().scaledToFill() }
            .clipped()
            .accessibilityHidden(true)
    }
}
