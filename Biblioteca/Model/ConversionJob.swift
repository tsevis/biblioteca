import Foundation

/// One file in the queue and where its conversion stands.
struct ConversionJob: Identifiable, Sendable, Equatable {
    enum Status: Sendable, Equatable {
        case waiting
        case converting(progress: Double?)
        case finished(URL)
        case failed(String)
        case cancelled
        /// Not converted, on purpose: already in the target format, or already converted.
        case skipped(String)
    }

    let id: UUID
    let source: URL
    let format: BookFormat?
    /// The folder, relative to the output folder, that a batch writes this book into.
    let relativeFolder: String
    /// Title, author and cover to write into the converted book.
    let metadata: BookMetadata
    let status: Status
    /// The folder and name as `BookSearch` compares them.
    let searchKey: String

    init(source: URL, relativeFolder: String = "") {
        id = UUID()
        self.source = source
        format = BookFormat(url: source)
        self.relativeFolder = relativeFolder
        metadata = .empty
        status = .waiting
        searchKey = BookSearch.key(for: relativeFolder + " " + source.lastPathComponent)
    }

    private init(id: UUID, source: URL, format: BookFormat?, relativeFolder: String,
                 metadata: BookMetadata, status: Status, searchKey: String) {
        self.id = id
        self.source = source
        self.format = format
        self.relativeFolder = relativeFolder
        self.metadata = metadata
        self.status = status
        self.searchKey = searchKey
    }

    func with(status: Status) -> ConversionJob {
        ConversionJob(id: id, source: source, format: format, relativeFolder: relativeFolder,
                      metadata: metadata, status: status, searchKey: searchKey)
    }

    func with(metadata: BookMetadata) -> ConversionJob {
        ConversionJob(id: id, source: source, format: format, relativeFolder: relativeFolder,
                      metadata: metadata, status: status, searchKey: searchKey)
    }

    var name: String { source.lastPathComponent }

    var isDone: Bool {
        switch status {
        case .finished, .failed, .skipped, .cancelled: true
        case .waiting, .converting: false
        }
    }

    var isActive: Bool {
        if case .converting = status { return true }
        return false
    }

    /// Waiting, failed and cancelled jobs are run (again) by the next Convert.
    var isPending: Bool {
        switch status {
        case .waiting, .failed, .cancelled: true
        case .converting, .finished, .skipped: false
        }
    }
}

extension ConversionJob {
    /// How far a run of books has come, 0...1: done books count whole, the
    /// one converting by its own fraction.
    static func overallProgress(of jobs: [ConversionJob]) -> Double {
        guard !jobs.isEmpty else { return 0 }
        let done = jobs.reduce(0.0) { total, job in
            if job.isDone { return total + 1 }
            if case let .converting(progress?) = job.status { return total + progress }
            return total
        }
        return done / Double(jobs.count)
    }
}
