import CoreGraphics
import Foundation

/// Makes the covers on the shelves as they come into view, a few at a time, and keeps the recent ones.
@MainActor
final class CoverDesk {
    private static let atOnce = 3
    /// Covers kept, in bytes: some hundreds, however long the list.
    private static let keptBytes = 200_000_000

    /// What was found for a book; `picture` is nil when it has none to show.
    private final class Cover {
        let picture: CGImage?
        init(_ picture: CGImage?) { self.picture = picture }
    }

    private let maker: CoverMaker
    private let kept = NSCache<NSURL, Cover>()
    private var making: [URL: Task<CGImage?, Never>] = [:]
    private var free = atOnce
    private var waiting: [CheckedContinuation<Void, Never>] = []
    private var isClosed = false

    init(tools: ToolLocator) {
        maker = CoverMaker(tools: tools)
        kept.totalCostLimit = Self.keptBytes
    }

    /// The cover chosen for the book, or else its first page.
    func picture(for job: ConversionJob) async -> CGImage? {
        guard !isClosed else { return nil }
        let url = job.metadata.cover ?? job.source
        if let known = kept.object(forKey: url as NSURL) { return known.picture }
        let task = making[url] ?? start(url, chosen: job.metadata.cover != nil, format: job.format)
        return await task.value
    }

    private func start(_ url: URL, chosen: Bool, format: BookFormat?) -> Task<CGImage?, Never> {
        let maker = maker
        let task = Task { () -> CGImage? in
            await takeTurn()
            defer {
                giveTurn()
                making[url] = nil
            }
            guard !Task.isCancelled else { return nil }
            let picture = chosen
                ? await Task.detached { CoverMaker.picture(at: url) }.value
                : await Self.firstPage(of: url, format, maker)
            guard !Task.isCancelled else { return nil }
            kept.setObject(Cover(picture), forKey: url as NSURL, cost: picture.map { $0.bytesPerRow * $0.height } ?? 1)
            return picture
        }
        making[url] = task
        return task
    }

    private nonisolated static func firstPage(of url: URL, _ format: BookFormat?, _ maker: CoverMaker) async -> CGImage? {
        guard let format else { return nil }
        return await maker.cover(of: url, format: format)
    }

    /// Stops making covers, and waits until their scratch files are gone.
    func close() async {
        isClosed = true
        let tasks = Array(making.values)
        tasks.forEach { $0.cancel() }
        for task in tasks { _ = await task.value }
    }

    // MARK: Turns

    private func takeTurn() async {
        if free > 0 {
            free -= 1
        } else {
            await withCheckedContinuation { waiting.append($0) }
        }
    }

    /// The cover asked for last goes first: it is the one on screen.
    private func giveTurn() {
        if let next = waiting.popLast() { next.resume() } else { free += 1 }
    }
}
