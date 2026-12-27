import SwiftUI

enum SettingsPage: CaseIterable, Hashable {
    case pages, scans, converters, language, licences

    var icon: String {
        switch self {
        case .pages: "doc.richtext"
        case .scans: "text.viewfinder"
        case .converters: "shippingbox"
        case .language: "globe"
        case .licences: "text.book.closed"
        }
    }

    var title: String {
        switch self {
        case .pages: String(localized: "Pages")
        case .scans: String(localized: "Scanned Books")
        case .converters: String(localized: "Converters")
        case .language: String(localized: "Language")
        case .licences: String(localized: "Licences")
        }
    }
}

/// Settings in the main window, as in Zetesis: books along the top, the pages at the left.
struct SettingsView: View {
    let page: SettingsPage
    let show: (SettingsPage?) -> Void

    var body: some View {
        VStack(spacing: 0) {
            ShelfBanner()
            HStack(alignment: .top, spacing: 0) {
                pages
                Divider()
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        switch page {
                        case .pages: PageSettings()
                        case .scans: ScanSettings()
                        case .converters: ConverterSettings()
                        case .language: LanguageSettings()
                        case .licences: LicenceSettings()
                        }
                    }
                    .frame(maxWidth: 680, alignment: .leading)
                    .padding(32)
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .navigationTitle("Settings")
        .navigationSubtitle("")
        .onExitCommand { show(nil) }
    }

    private var pages: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Settings").font(Brand.serif(24)).padding(.bottom, 12)
            ForEach(SettingsPage.allCases, id: \.self) { item in
                Button { show(item) } label: { PageLabel(page: item, isChosen: item == page) }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(item == page ? .isSelected : [])
            }
            Spacer()
            Button { show(nil) } label: {
                Label("Back to the Books", systemImage: "books.vertical").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
        }
        .padding(20)
        .frame(width: 236, alignment: .leading)
        .frame(maxHeight: .infinity)
        .background(.background.secondary)
    }
}

private struct PageLabel: View {
    let page: SettingsPage
    let isChosen: Bool

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: page.icon)
                .frame(width: 30, height: 30)
                .foregroundStyle(isChosen ? .white : Brand.accent)
                .background(RoundedRectangle(cornerRadius: 7).fill(isChosen ? Brand.accent : Brand.accent.opacity(0.12)))
            Text(page.title).fontWeight(isChosen ? .semibold : .regular)
            Spacer(minLength: 0)
        }
        .padding(6)
        .background(RoundedRectangle(cornerRadius: 10).fill(isChosen ? Brand.accent.opacity(0.12) : .clear))
        .contentShape(Rectangle())
    }
}
