import Foundation

/// The part of a list that the sidebar shows.
enum BookGroup: String, CaseIterable, Identifiable, Sendable {
    case all, waiting, done, problems

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: String(localized: "All Books")
        case .waiting: String(localized: "To Convert")
        case .done: String(localized: "Done")
        case .problems: String(localized: "Not Converted")
        }
    }

    var systemImage: String {
        switch self {
        case .all: "books.vertical"
        case .waiting: "clock"
        case .done: "checkmark.circle"
        case .problems: "exclamationmark.triangle"
        }
    }

    /// A stopped or failed book is a problem, though the next Convert takes it on again.
    func contains(_ job: ConversionJob) -> Bool {
        switch (self, job.status) {
        case (.all, _), (.waiting, .waiting), (.waiting, .converting), (.done, .finished),
             (.done, .skipped), (.problems, .failed), (.problems, .cancelled): true
        default: false
        }
    }
}
