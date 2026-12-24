import SwiftUI

/// The two ways of working.
enum MainTab: String, CaseIterable, Identifiable {
    case convert, batch

    var id: String { rawValue }

    var title: String {
        switch self {
        case .convert: String(localized: "Convert")
        case .batch: String(localized: "Batch")
        }
    }

    var help: String {
        switch self {
        case .convert: String(localized: "Single books, saved beside their originals or in one folder")
        case .batch: String(localized: "Whole folders, converted into one output folder with the same subfolders")
        }
    }
}

/// What the sidebar has chosen: a list, and the part of it that is shown.
struct SidebarChoice: Hashable {
    let tab: MainTab
    let group: BookGroup
}

/// Both lists, each with its books by how far they are.
struct SidebarView: View {
    let quick: ConversionQueue
    let batch: ConversionQueue
    @Binding var choice: SidebarChoice
    let openSettings: () -> Void

    var body: some View {
        List(selection: selection) {
            section(.convert, quick)
            section(.batch, batch)
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                Text(status).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                HStack {
                    TsevisMark()
                    Spacer()
                    Button("Settings", systemImage: "gearshape", action: openSettings)
                        .buttonStyle(.bordered)
                        .help("Pages, scanned books, converters and language")
                }
            }
            .padding(10)
            // Opaque, so rows scrolled under it do not show through its text.
            .background(.bar)
            .overlay(alignment: .top) { Divider() }
        }
    }

    /// A click on empty space would choose nothing; there is always a list on screen.
    private var selection: Binding<SidebarChoice?> {
        Binding { choice } set: { if let new = $0 { choice = new } }
    }

    private func section(_ tab: MainTab, _ queue: ConversionQueue) -> some View {
        Section(tab.title) {
            ForEach(BookGroup.allCases) { group in
                Label(group.title, systemImage: group.systemImage)
                    .badge(queue.jobs.count(where: group.contains))
                    .help(tab.help)
                    .tag(SidebarChoice(tab: tab, group: group))
            }
        }
    }

    private var status: String {
        let running = [quick, batch].filter(\.isRunning)
        guard !running.isEmpty else { return String(localized: "Nothing leaves this Mac") }
        let done = running.map(\.runDoneCount).reduce(0, +), all = running.map(\.runIDs.count).reduce(0, +)
        return String(localized: "Converting: \(done) of \(all) done")
    }
}
