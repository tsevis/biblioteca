import Foundation

/// Runs a command-line tool and waits for it without blocking a thread.
enum ProcessRunner {
    /// How much of the tool's output to keep for error messages.
    fileprivate static let logTailLength = 600

    /// Runs `executable` with `arguments`; throws `ConversionError.toolFailed` on a
    /// non-zero exit. Cancelling the calling task terminates the process, or
    /// keeps it from launching. The tool runs in `ToolSandbox`: outside the scratch
    /// folders it can read only `input`, a book or a folder. `onOutputLine` receives each line the tool prints.
    static func run(
        _ executable: URL,
        arguments: [String],
        reading input: URL? = nil,
        workingDirectory: URL? = nil,
        onOutputLine: (@Sendable (String) -> Void)? = nil
    ) async throws {
        let process = Process()
        process.executableURL = ToolSandbox.launcher
        process.arguments = ToolSandbox.arguments(for: executable, reading: input) + arguments
        // Some tools ask where they are, which the sandbox allows only in a folder they may read.
        process.currentDirectoryURL = workingDirectory ?? URL(fileURLWithPath: "/")
        process.standardInput = FileHandle.nullDevice

        let log = OutputLog(onLine: onOutputLine)
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        pipe.fileHandleForReading.readabilityHandler = { handle in
            // Nothing left means end of file; the handler would be called again for ever.
            if !log.read({ handle.availableData }) { handle.readabilityHandler = nil }
        }
        defer { pipe.fileHandleForReading.readabilityHandler = nil }

        let box = ProcessBox(process)
        let (status, reason) = try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                process.terminationHandler = { finished in
                    continuation.resume(returning: (finished.terminationStatus, finished.terminationReason))
                }
                do {
                    try box.launch()
                } catch {
                    process.terminationHandler = nil
                    continuation.resume(throwing: error)
                }
            }
        } onCancel: {
            box.terminate()
        }

        pipe.fileHandleForReading.readabilityHandler = nil
        log.read { pipe.fileHandleForReading.readDataToEndOfFile() }
        log.finish()
        try Task.checkCancellation()

        let detail = log.tail
        if reason == .uncaughtSignal {
            throw ConversionError.toolCrashed(tool: executable.lastPathComponent, signal: status, detail: detail)
        }
        guard status == 0 else {
            throw ConversionError.toolFailed(tool: executable.lastPathComponent, status: status, detail: detail)
        }
    }

    /// Runs the tool and returns the lines it printed.
    static func lines(of executable: URL, arguments: [String],
                      reading input: URL? = nil) async throws -> [String] {
        let collector = LineCollector()
        try await run(executable, arguments: arguments, reading: input) { collector.append($0) }
        return collector.lines
    }
}

/// Lets the cancellation handler reach the process from another thread.
private final class ProcessBox: @unchecked Sendable {
    private let lock = NSLock()
    private let process: Process
    private var isCancelled = false

    init(_ process: Process) { self.process = process }

    /// The task may be cancelled before the process exists, so launching and
    /// terminating take turns and a cancelled process is never launched.
    func launch() throws {
        try lock.withLock {
            if isCancelled { throw CancellationError() }
            try process.run()
        }
    }

    func terminate() {
        lock.withLock {
            isCancelled = true
            if process.isRunning { process.terminate() }
        }
    }
}

/// Collects a tool's output from the pipe's background queue: its end, for
/// error messages, and whole lines for `onLine`.
private final class OutputLog: @unchecked Sendable {
    private static let newline = UInt8(ascii: "\n")
    /// Bytes kept: enough for the tail in any script, however much a tool prints.
    private static let keptBytes = ProcessRunner.logTailLength * 4

    /// Held from reading a piece of output until it is logged: when the tool ends,
    /// the pipe's queue may still hold a piece that comes before the rest.
    private let readLock = NSLock()
    private let lock = NSLock()
    private var kept = Data()
    private var pendingLine = Data()
    private let onLine: (@Sendable (String) -> Void)?

    init(onLine: (@Sendable (String) -> Void)?) { self.onLine = onLine }

    var tail: String {
        lock.withLock { String(String(decoding: kept, as: UTF8.self).suffix(ProcessRunner.logTailLength)) }
    }

    /// Logs what `source` reads; false when that was nothing.
    @discardableResult
    func read(_ source: () -> Data) -> Bool {
        readLock.withLock {
            let data = source()
            append(data)
            return !data.isEmpty
        }
    }

    private func append(_ data: Data) {
        guard !data.isEmpty else { return }
        let lines: [Data] = lock.withLock {
            kept = Data((kept + data).suffix(Self.keptBytes))
            guard onLine != nil else { return [] }
            let parts = (pendingLine + data).split(separator: Self.newline, omittingEmptySubsequences: false)
            pendingLine = Data(parts.last ?? Data())
            return Array(parts.dropLast())
        }
        lines.forEach { onLine?(String(decoding: $0, as: UTF8.self)) }
    }

    /// Reports a last line that had no newline after it.
    func finish() {
        let last = lock.withLock {
            defer { pendingLine = Data() }
            return pendingLine
        }
        if !last.isEmpty { onLine?(String(decoding: last, as: UTF8.self)) }
    }
}

private final class LineCollector: @unchecked Sendable {
    private let lock = NSLock()
    private var collected: [String] = []

    var lines: [String] { lock.withLock { collected } }

    func append(_ line: String) {
        lock.withLock { collected.append(line) }
    }
}
