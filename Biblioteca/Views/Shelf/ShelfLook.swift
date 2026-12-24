import SwiftUI

/// The colours of the shelves, for light and dark windows, as in Zetesis.
struct ShelfLook {
    let wall: [Color]
    let ledge, lip: Color

    init(_ scheme: ColorScheme) { self = scheme == .dark ? Self.dark : Self.light }

    private init(wall: [Color], ledge: Color, lip: Color) {
        (self.wall, self.ledge, self.lip) = (wall, ledge, lip)
    }

    private static let light = ShelfLook(
        wall: [Color(.sRGB, red: 0.945, green: 0.93, blue: 0.905), Color(.sRGB, red: 0.89, green: 0.87, blue: 0.84)],
        ledge: Color(.sRGB, red: 0.985, green: 0.975, blue: 0.96), lip: Color(.sRGB, red: 0.80, green: 0.775, blue: 0.74))
    private static let dark = ShelfLook(
        wall: [Color(.sRGB, red: 0.135, green: 0.13, blue: 0.13), Color(.sRGB, red: 0.085, green: 0.08, blue: 0.08)],
        ledge: Color(.sRGB, red: 0.27, green: 0.255, blue: 0.245), lip: Color(.sRGB, red: 0.16, green: 0.15, blue: 0.145))
}

/// The board the books stand on, with its shadow on the wall.
struct Ledge: View {
    let look: ShelfLook
    static let height: CGFloat = 9
    private static let shade: CGFloat = 18

    var body: some View {
        VStack(spacing: 0) {
            look.ledge.frame(height: 3)
            look.lip.frame(height: 6)
        }
        .overlay(alignment: .bottom) {
            LinearGradient(colors: [.black.opacity(0.18), .clear], startPoint: .top, endPoint: .bottom)
                .frame(height: Self.shade)
                .offset(y: Self.shade)
        }
        .accessibilityHidden(true)
    }
}
