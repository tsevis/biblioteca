import AppKit
import SwiftUI

/// The app's artwork and identity: the TVD mark, the splash key art and the version.
enum Brand {
    static let name = "biblioteca"
    static var tagline: String { String(localized: "Converts books between PDF, EPUB, DjVu and more.") }
    static let website = URL(string: "https://tsevis.com")
    static let github = URL(string: "https://github.com/tsevis")

    /// Loaded by URL so a missing file shows up as an empty image here, not as a
    /// silently blank asset lookup somewhere in a view.
    static let logo = resource("TVDLogo", "pdf")
    static let splashArt = resource("SplashArt", "jpg")
    /// Books on a shelf, along the top of the first page and of Settings; made with Scripts/art.
    static let shelfArt = resource("ShelfArt", "jpg")
    static let accent = Color("AccentColor")
    /// The same dark green in dark windows too, under white letters.
    static let deepAccent = Color(.sRGB, red: 0.094, green: 0.463, blue: 0.420)

    /// The typeface of the headings, as in Zetesis and AnaZetesis.
    static func serif(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }

    static var version: String {
        let info = Bundle.main.infoDictionary ?? [:]
        let short = info["CFBundleShortVersionString"] as? String ?? "?"
        let build = info["CFBundleVersion"] as? String ?? "?"
        return String(localized: "Version \(short) (\(build))")
    }

    private static func resource(_ name: String, _ ext: String) -> NSImage {
        Bundle.main.url(forResource: name, withExtension: ext)
            .flatMap(NSImage.init(contentsOf:)) ?? NSImage()
    }
}
