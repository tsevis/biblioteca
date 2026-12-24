import SwiftUI

/// The language of the interface, chosen as in Zetesis.
struct LanguageSettings: View {
    @State private var chosen = AppLanguage.chosen
    private static let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 3)

    var body: some View {
        PageTitle(title: String(localized: "Language"),
                  text: String(localized: "The language of the buttons and menus. Books are converted in every language."))
        LazyVGrid(columns: Self.columns, spacing: 10) {
            ForEach(AppLanguage.allCases) { language in
                Button {
                    AppLanguage.chosen = language
                    chosen = language
                } label: {
                    Card(isMarked: language == chosen) {
                        HStack {
                            Text(verbatim: language.name).font(.headline)
                            Spacer()
                            if language == chosen { Image(systemName: "checkmark.circle.fill").foregroundStyle(Brand.accent) }
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(language == chosen ? .isSelected : [])
            }
        }
        if chosen != AppLanguage.shown {
            CardRow(icon: "arrow.clockwise", title: String(localized: "Open biblioteca again to see it"),
                    text: String(localized: "The new language appears at the next launch.")) {
                Button("Reopen Now", action: AppLanguage.reopen).fixedSize()
            }
        }
    }
}
