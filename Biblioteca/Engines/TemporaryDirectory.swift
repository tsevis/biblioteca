import Foundation

/// A scratch folder for intermediate files, removed by the caller when done.
struct TemporaryDirectory: Sendable {
    /// Starts every scratch folder's name; `ToolSandbox` lets tools write only there.
    static let prefix = "biblioteca-"

    let url: URL

    init() throws {
        url = FileManager.default.temporaryDirectory
            .appendingPathComponent(Self.prefix + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    func remove() {
        try? FileManager.default.removeItem(at: url)
    }
}
