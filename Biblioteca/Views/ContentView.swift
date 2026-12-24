import SwiftUI

/// The layout of Zetesis: a sidebar, and the books on shelves or in a list with the chosen one beside them.
struct ContentView: View {
    let quick: ConversionQueue
    let batch: ConversionQueue
    @Binding var settingsPage: SettingsPage?
    @AppStorage("selectedTab") private var tab: MainTab = .convert
    @State private var group = BookGroup.all

    var body: some View {
        if let page = settingsPage {
            SettingsView(page: page) { settingsPage = $0 }
        } else {
            NavigationSplitView {
                SidebarView(quick: quick, batch: batch, choice: choice) { settingsPage = .pages }
                    .navigationSplitViewColumnWidth(min: 190, ideal: 210, max: 280)
            } detail: {
                QueueView(group: group)
                    .environment(tab == .convert ? quick : batch)
                    .id(tab)
                    .navigationTitle(tab.title)
            }
        }
    }

    private var choice: Binding<SidebarChoice> {
        Binding { SidebarChoice(tab: tab, group: group) } set: { (tab, group) = ($0.tab, $0.group) }
    }
}

/// One list: its books, or the first page when it has none, over its bar.
private struct QueueView: View {
    @Environment(ConversionQueue.self) private var queue
    let group: BookGroup
    @AppStorage("showsShelves") private var showsShelves = true
    @State private var selection = Set<ConversionJob.ID>()
    @State private var isTargeted = false
    @State private var isConfirmingClear = false
    @State private var edited: ConversionJob?

    var body: some View {
        @Bindable var queue = queue
        let shown = queue.visibleJobs.filter(group.contains)
        VStack(spacing: 0) {
            if queue.jobs.isEmpty {
                WelcomeView(mode: queue.mode, isTargeted: isTargeted, isScanning: queue.isScanning) {
                    FilePanels.chooseBooks { queue.add($0) }
                }
            } else {
                HStack(spacing: 0) {
                    books(shown)
                        .overlay { emptyMessage(isEmpty: shown.isEmpty) }
                        .overlay { if isTargeted { dropFrame } }
                    if selection.count == 1, let job = shown.first(where: { selection.contains($0.id) }) {
                        Divider()
                        BookDetailView(job: job, edit: { edited = job }, close: { selection = [] })
                    }
                }
                ConversionBar()
            }
        }
        .navigationSubtitle(subtitle(shown.count))
        .searchable(text: $queue.searchText, placement: .toolbar, prompt: "Search books and folders")
        .dropDestination(for: URL.self) { urls, _ in
            queue.add(urls)
            return !urls.isEmpty
        } isTargeted: { isTargeted = $0 }
        .sheet(item: $edited) { MetadataEditor(job: $0) }
        .toolbar { toolbar }
        .onChange(of: group) { selection = [] }
        .confirmationDialog("Remove all \(queue.jobs.count) books from the list?", isPresented: $isConfirmingClear) {
            Button("Clear All", role: .destructive) {
                queue.clearAll()
                selection = []
            }
        } message: {
            Text("The books themselves and anything already converted stay where they are.")
        }
    }

    @ViewBuilder
    private func books(_ shown: [ConversionJob]) -> some View {
        if showsShelves {
            ShelfView(jobs: shown, selection: $selection, edit: { edited = $0 }, remove: queue.remove)
        } else {
            List(shown, selection: $selection) { job in
                JobRowView(job: job) { edited = job }
            }
            .onDeleteCommand { queue.remove(selection) }
        }
    }

    @ViewBuilder
    private func emptyMessage(isEmpty: Bool) -> some View {
        if isEmpty {
            if queue.visibleJobs.isEmpty {
                ContentUnavailableView.search(text: queue.searchText)
            } else {
                ContentUnavailableView("No Books Here", systemImage: group.systemImage)
            }
        }
    }

    private var dropFrame: some View {
        RoundedRectangle(cornerRadius: 10).strokeBorder(Brand.accent, lineWidth: 3).padding(4).allowsHitTesting(false)
    }

    private func subtitle(_ shown: Int) -> String {
        let total = queue.jobs.count
        guard total > 0 else { return "" }
        return shown == total ? String(localized: "\(total) books") : String(localized: "\(shown) of \(total)")
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            Picker("View", selection: $showsShelves) {
                Label("List", systemImage: "list.bullet").tag(false)
                Label("Shelves", systemImage: "books.vertical").tag(true)
            }
            .pickerStyle(.segmented)
            .help("Show the books as a list or on shelves")

            Button("Add Books or Folders", systemImage: "plus") {
                FilePanels.chooseBooks { queue.add($0) }
            }
            .help("Add books or folders")

            Button("Clear Finished", systemImage: "checkmark.circle.badge.xmark") { queue.clearFinished() }
                .help("Take the converted books off the list")
                .disabled(queue.doneCount == 0)

            Button("Clear All", systemImage: "trash") { isConfirmingClear = true }
                .keyboardShortcut(.delete, modifiers: [.command, .shift])
                .help(queue.isRunning ? "Stop converting to clear the list" : "Remove every book from the list")
                .disabled(queue.jobs.isEmpty || queue.isRunning)
        }
    }
}
