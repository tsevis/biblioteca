import AppKit
import SwiftUI

/// The right-click menu of a book, on the shelves and in the list.
struct JobMenu: View {
    @Environment(ConversionQueue.self) private var queue
    let job: ConversionJob
    let edit: () -> Void

    var body: some View {
        Button("Edit Title, Author and Cover…", action: edit).disabled(!job.isPending)
        Button("Show Original in Finder") { Finder.show(job.source) }
        if case let .finished(url) = job.status {
            Button("Show Converted Book in Finder") { Finder.show(url) }
        }
        Divider()
        Button("Remove from List") { queue.remove([job.id]) }.disabled(job.isActive)
    }
}

@MainActor
enum Finder {
    static func show(_ url: URL) { NSWorkspace.shared.activateFileViewerSelecting([url]) }
}
