import Foundation
import Testing

@Suite("Tool sandbox")
struct ToolSandboxTests {
    /// A folder outside biblioteca's scratch folders, as the user's own are,
    /// with accents composed and signs that mean something in a sandbox profile.
    private func makeUserFolder() throws -> URL {
        let path = NSTemporaryDirectory() + "user-\(UUID().uuidString) βιβλία \"(1)\""
        try #require(mkdir(path.precomposedStringWithCanonicalMapping, 0o700) == 0)
        return URL(fileURLWithPath: path, isDirectory: true)
    }

    @Test("A tool reads the book it is given and no other file")
    func readsOnlyItsBook() async throws {
        let folder = try makeUserFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let book = folder.appendingPathComponent("Οδύσσεια.txt")
        let other = folder.appendingPathComponent("private.txt")
        try Data("book".utf8).write(to: book)
        try Data("private".utf8).write(to: other)
        let cat = URL(fileURLWithPath: "/bin/cat")

        #expect(try await ProcessRunner.lines(of: cat, arguments: [book.path], reading: book) == ["book"])
        #expect(try await ProcessRunner.lines(of: cat, arguments: [other.path], reading: folder) == ["private"])
        await #expect(throws: ConversionError.self) {
            try await ProcessRunner.run(cat, arguments: [other.path], reading: book)
        }
    }

    @Test("A tool cannot write outside the scratch folders, nor start another program")
    func cannotWriteOrLaunch() async throws {
        let folder = try makeUserFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("new.txt")

        await #expect(throws: ConversionError.self) {
            try await ProcessRunner.run(URL(fileURLWithPath: "/usr/bin/touch"), arguments: [file.path], reading: folder)
        }
        #expect(!FileManager.default.fileExists(atPath: file.path))
        await #expect(throws: ConversionError.self) {
            try await ProcessRunner.run(URL(fileURLWithPath: "/usr/bin/env"), arguments: ["/usr/bin/true"])
        }
    }
}
