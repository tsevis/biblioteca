import Foundation

/// Works on several pages of a book at once.
///
/// PDFKit is not safe to use from several threads, so `prepare` runs for one
/// page at a time, in order; only `work`, on what it returned, runs alongside
/// other pages.
enum PageWork {
    /// Half the processors, so the Mac stays usable, and no more than eight
    /// page images in memory.
    static let defaultLimit = min(8, max(1, ProcessInfo.processInfo.activeProcessorCount / 2))

    /// The results by page index. Pages `prepare` returns nil for are left out.
    /// The first failure stops the rest. `progress` gets the share of pages done.
    static func map<Input: Sendable, Output: Sendable>(
        pages: Int,
        limit: Int = defaultLimit,
        progress: @escaping ProgressHandler,
        prepare: (Int) throws -> Input?,
        work: @escaping @Sendable (Int, Input) async throws -> Output
    ) async throws -> [Int: Output] {
        try await withThrowingTaskGroup(of: (Int, Output).self) { group in
            var results: [Int: Output] = [:]
            var running = 0
            var done = 0

            func collectOne() async throws {
                guard let (index, output) = try await group.next() else { return }
                results[index] = output
                running -= 1
                done += 1
                progress(Double(done) / Double(pages))
            }

            for index in 0..<pages {
                try Task.checkCancellation()
                if running >= limit { try await collectOne() }
                // Rendering leaves large autoreleased objects behind on every page.
                guard let input = try autoreleasepool(invoking: { try prepare(index) }) else {
                    done += 1
                    progress(Double(done) / Double(pages))
                    continue
                }
                running += 1
                group.addTask { (index, try await work(index, input)) }
            }
            while running > 0 { try await collectOne() }
            return results
        }
    }
}
