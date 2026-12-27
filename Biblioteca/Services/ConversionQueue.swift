import Foundation
import Observation
import os

/// The list of books to convert, the chosen target, and the running batch.
///
/// The Convert tab (`.quick`) saves each result beside its original or into
/// one chosen folder. The Batch tab (`.batch`) always writes into an output
/// folder, recreating the folder structure the books came from, and can skip
/// books that were already converted by an earlier run.
@MainActor
@Observable
final class ConversionQueue {
    enum Mode: Sendable {
        case quick, batch
    }

    private static let log = Logger(subsystem: "com.tsevis.biblioteca", category: "queue")

    let mode: Mode
    let settings: AppSettings
    private(set) var jobs: [ConversionJob] = []
    private(set) var isRunning = false
    /// The books the running (or last) Convert took on, so its count ignores the rest.
    private(set) var runIDs: Set<ConversionJob.ID> = []

    /// Folders being searched for books right now.
    private var activeScans = 0
    /// Counts Clear All, so a search begun before it does not bring books back.
    private var clearCount = 0
    var isScanning: Bool { activeScans > 0 }

    /// Narrows the list, and Convert then takes only the books it finds.
    var searchText = ""

    var targetFormat: BookFormat {
        didSet { preferences.targetFormat = targetFormat }
    }
    /// In the Convert tab, nil means "next to each original". The Batch tab needs one.
    var outputDirectory: URL? {
        didSet { preferences.outputDirectory = outputDirectory }
    }
    /// Batch only: leave a book alone when its converted file is already in place.
    var skipExisting: Bool {
        didSet { preferences.skipExisting = skipExisting }
    }

    /// Recognise text on scanned PDF and DjVu pages before converting.
    var recognizeScans: Bool {
        didSet { preferences.recognizeScans = recognizeScans }
    }

    private let preferences: Preferences
    private var batch: Task<Void, Never>?

    init(mode: Mode, settings: AppSettings, preferences: Preferences) {
        self.mode = mode
        self.settings = settings
        self.preferences = preferences
        targetFormat = preferences.targetFormat
        outputDirectory = preferences.outputDirectory
        skipExisting = preferences.skipExisting
        recognizeScans = preferences.recognizeScans
    }

    private var converter: Converter {
        settings.converter(recognizingScans: recognizeScans && settings.ocr != nil)
    }

    // MARK: Queue editing

    /// Adds books and every book inside the given folders. The folders are
    /// searched in the background: a large library or a network disk takes a while.
    @discardableResult
    func add(_ urls: [URL]) -> Task<Void, Never> {
        activeScans += 1
        let clearCount = clearCount
        return Task {
            let found = await Task.detached { BookScanner.books(in: urls) }.value
            if clearCount == self.clearCount { append(found) }
            activeScans -= 1
        }
    }

    /// Leaves out books already listed, and ones found twice, such as a folder dropped with a book inside it.
    private func append(_ books: [ScannedBook]) {
        var known = Set(jobs.map(\.source.standardizedFileURL))
        jobs += books
            .filter { known.insert($0.url.standardizedFileURL).inserted }
            .map { ConversionJob(source: $0.url, relativeFolder: mode == .batch ? $0.relativeFolder : "") }
    }

    func remove(_ ids: Set<ConversionJob.ID>) {
        jobs = jobs.filter { !ids.contains($0.id) || $0.isActive }
    }

    /// Removes converted and skipped books; failed ones stay so their errors can be read.
    func clearFinished() {
        jobs = jobs.filter {
            switch $0.status {
            case .finished, .skipped: false
            default: true
            }
        }
    }

    /// Sets the title, author and cover a waiting book is converted with.
    func setMetadata(_ metadata: BookMetadata, for id: ConversionJob.ID) {
        jobs = jobs.map { $0.id == id && $0.isPending ? $0.with(metadata: metadata) : $0 }
    }

    /// What the original book already says about its title and author.
    func originalMetadata(of job: ConversionJob) async -> BookMetadata {
        guard let format = job.format else { return .empty }
        return await settings.converter.metadataWriter.read(job.source, format: format)
    }

    /// Fields the user set that the target format cannot hold, or no tool here can write.
    func unwritableFields(for job: ConversionJob) -> [BookMetadata.Field] {
        let supported = settings.converter.metadataWriter.supportedFields(for: targetFormat)
        return BookMetadata.Field.allCases.filter { job.metadata.fields.contains($0) && !supported.contains($0) }
    }

    func clearAll() {
        guard !isRunning else { return }
        clearCount += 1
        jobs = []
    }

    // MARK: Routing

    /// The engines a job would pass through, e.g. "DjVuLibre → biblioteca", or nil if none can.
    func routeDescription(for job: ConversionJob) -> String? {
        guard let format = job.format else { return nil }
        return converter.routeDescription(from: format, to: targetFormat)
    }

    /// The books that match the search, or all of them.
    var visibleJobs: [ConversionJob] { BookSearch.filter(jobs, query: searchText) }

    /// How many books the next Convert would take on.
    var pendingVisibleCount: Int { visibleJobs.filter(\.isPending).count }

    /// Those of them that will change: not already in the chosen format, and with a converter.
    var convertibleVisibleCount: Int {
        let formats = Dictionary(grouping: visibleJobs.filter(\.isPending), by: \.format)
        return formats.values.reduce(0) { sum, jobs in
            sum + (jobs.first.flatMap(routeDescription) == nil ? 0 : jobs.count)
        }
    }

    var canStart: Bool {
        guard !isRunning, pendingVisibleCount > 0 else { return false }
        return mode == .quick || outputDirectory != nil
    }

    var doneCount: Int { jobs.filter(\.isDone).count }

    /// The book being converted now.
    var activeJob: ConversionJob? { jobs.first(where: \.isActive) }

    /// Books of the running Convert that are done.
    var runDoneCount: Int { jobs.filter { runIDs.contains($0.id) && $0.isDone }.count }

    /// How far the running Convert has come, 0...1.
    var runProgress: Double {
        ConversionJob.overallProgress(of: jobs.filter { runIDs.contains($0.id) })
    }

    // MARK: Running

    func start() {
        guard canStart else { return }
        isRunning = true
        let target = targetFormat
        let converter = converter
        let pending = visibleJobs.filter(\.isPending).map(\.id)
        runIDs = Set(pending)
        batch = Task {
            for id in pending {
                if Task.isCancelled { break }
                await run(id, to: target, with: converter)
            }
            isRunning = false
            batch = nil
        }
    }

    func cancel() {
        batch?.cancel()
    }

    /// Waits for the running Convert to end, stopped or not.
    func finishRunning() async {
        await batch?.value
    }

    private func isAlreadyConverted(_ job: ConversionJob, to target: BookFormat, in directory: URL) -> Bool {
        let expected = Converter.numberedURL(1, in: directory,
                                             baseName: job.source.deletingPathExtension().lastPathComponent,
                                             fileExtension: target.fileExtension)
        // Two folders of one name may each hold a "Book.pdf": the second needs two results in place.
        let twinsBefore = jobs.prefix { $0.id != job.id }.filter {
            $0.relativeFolder == job.relativeFolder && ConvertedBooks.isSameName($0.name, job.name)
        }
        return ConvertedBooks.contains(job.source, copies: twinsBefore.count + 1, in: directory,
                                       fileExtension: target.fileExtension)
            && !wasMadeInThisRun(expected)
    }

    /// Whether another book of this run was just written to `url`: two books
    /// with one name are two books, not one converted earlier. Case is ignored,
    /// as Mac disks do.
    private func wasMadeInThisRun(_ url: URL) -> Bool {
        jobs.contains { job in
            guard runIDs.contains(job.id), case let .finished(made) = job.status else { return false }
            return made.path.caseInsensitiveCompare(url.path) == .orderedSame
        }
    }

    private func directory(for job: ConversionJob) -> URL {
        let base = outputDirectory ?? job.source.deletingLastPathComponent()
        return job.relativeFolder.isEmpty
            ? base
            : base.appendingPathComponent(job.relativeFolder, isDirectory: true)
    }

    private func run(_ id: ConversionJob.ID, to target: BookFormat, with converter: Converter) async {
        guard let job = jobs.first(where: { $0.id == id }) else { return }
        // A scan made searchable stays in its own format, so OCR allows PDF → PDF and DjVu → DjVu.
        let recognizes = converter.ocr != nil && OCRRoute.recognizes(target)
        guard job.format != target || recognizes else {
            update(id, .skipped(String(localized: "Already \(target.displayName)")))
            return
        }
        let directory = directory(for: job)
        if mode == .batch, skipExisting, isAlreadyConverted(job, to: target, in: directory) {
            update(id, .skipped(String(localized: "Already converted")))
            return
        }

        update(id, .converting(progress: nil))
        do {
            let result = try await converter.convert(job.source, to: target, in: directory,
                                                     metadata: job.metadata) { [weak self] fraction in
                Task { @MainActor in self?.reportProgress(id, fraction) }
            }
            if mode == .batch { ConvertedBooks.mark(result, madeFrom: job.source) }
            update(id, .finished(result))
        } catch is CancellationError {
            update(id, .cancelled)
        } catch ConversionError.alreadySearchable {
            update(id, .skipped(String(localized: "Already searchable")))
        } catch {
            Self.log.error("Converting \(job.source.path, privacy: .private) failed: \(error, privacy: .private)")
            update(id, Task.isCancelled ? .cancelled : .failed(error.localizedDescription))
        }
    }

    private func reportProgress(_ id: ConversionJob.ID, _ fraction: Double?) {
        guard let job = jobs.first(where: { $0.id == id }), job.isActive else { return }
        update(id, .converting(progress: fraction))
    }

    private func update(_ id: ConversionJob.ID, _ status: ConversionJob.Status) {
        jobs = jobs.map { $0.id == id ? $0.with(status: status) : $0 }
    }
}
