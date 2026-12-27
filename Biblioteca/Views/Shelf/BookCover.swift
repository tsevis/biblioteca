import SwiftUI

/// A book facing out: its first page, or a cloth binding with the title stamped on it.
struct BookCover: View {
    @Environment(CoverDeskBox.self) private var covers
    let job: ConversionJob
    let size: CGSize
    @State private var picture: CGImage?

    private var chosenOrOwn: URL { job.metadata.cover ?? job.source }

    var body: some View {
        Group {
            if let picture {
                Image(decorative: picture, scale: 1)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            } else {
                ClothCover(title: title, seed: job.name)
                    .frame(width: min(size.width, size.height * 0.7), height: min(size.height, size.width / 0.7) * 0.92)
            }
        }
        .overlay(alignment: .leading) { groove }
        .clipShape(RoundedRectangle(cornerRadius: 1.5))
        .shadow(color: .black.opacity(0.34), radius: 5, y: 2.5)
        .frame(width: size.width, height: size.height, alignment: .bottom)
        .task(id: chosenOrOwn) { picture = await covers.desk.picture(for: job) }
        .onDisappear { picture = nil }
        .accessibilityHidden(true)
    }

    private var title: String {
        job.metadata.title.isEmpty ? job.source.deletingPathExtension().lastPathComponent : job.metadata.title
    }

    /// The groove where the cover folds.
    private var groove: some View {
        LinearGradient(colors: [.white.opacity(0.18), .black.opacity(0.20), .clear], startPoint: .leading, endPoint: .trailing)
            .frame(width: size.width * 0.05)
    }
}

/// Hands the covers' desk to the views.
@MainActor @Observable
final class CoverDeskBox {
    @ObservationIgnored let desk: CoverDesk
    init(_ desk: CoverDesk) { self.desk = desk }
}

/// A plain cloth binding, in one of the colours of the books on the shelf of the splash screen.
private struct ClothCover: View {
    let title: String
    let seed: String

    private static let gilt = Color(.sRGB, red: 0.93, green: 0.83, blue: 0.60)
    private static let narrowestTitled: CGFloat = 60
    private static let cloths = [
        Color(.sRGB, red: 0.60, green: 0.24, blue: 0.17), Color(.sRGB, red: 0.10, green: 0.38, blue: 0.35),
        Color(.sRGB, red: 0.43, green: 0.12, blue: 0.22), Color(.sRGB, red: 0.17, green: 0.29, blue: 0.48),
        Color(.sRGB, red: 0.52, green: 0.37, blue: 0.13), Color(.sRGB, red: 0.13, green: 0.17, blue: 0.29),
    ]

    var body: some View {
        GeometryReader { place in
            let width = place.size.width
            ZStack(alignment: .topLeading) {
                cloth
                LinearGradient(colors: [.white.opacity(0.10), .clear, .black.opacity(0.14)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                Rectangle().strokeBorder(Self.gilt.opacity(0.55), lineWidth: 0.8).padding(width * 0.06)
                // In the list the cover is too small to read, and the name is beside it.
                Text(width < Self.narrowestTitled ? "" : title)
                    .font(font(size: max(9, width * 0.105)))
                    .foregroundStyle(Self.gilt)
                    .lineLimit(6)
                    .padding(.horizontal, width * 0.13)
                    .padding(.top, place.size.height * 0.15)
            }
        }
    }

    /// The same for a book every time, which `hashValue` is not.
    private var cloth: Color {
        let sum = seed.utf8.reduce(UInt64(14_695_981_039_346_656_037)) { ($0 ^ UInt64($1)) &* 1_099_511_628_211 }
        return Self.cloths[Int((sum >> 32) % UInt64(Self.cloths.count))]
    }

    /// Didot has no Greek or Cyrillic letters to match; those titles get the system's serif.
    private func font(size: CGFloat) -> Font {
        let isLatin = title.unicodeScalars.allSatisfy { $0.value < 0x250 || (0x2000..<0x2070).contains($0.value) }
        return isLatin ? .custom("Didot-Bold", fixedSize: size) : .system(size: size, weight: .semibold, design: .serif)
    }
}
