import AppKit
import Foundation
import Testing

@Suite("ConversionQueue")
@MainActor
struct ConversionQueueTests {
    private func makeQueue(_ mode: ConversionQueue.Mode) throws -> (queue: ConversionQueue, forget: () -> Void) {
        let name = "biblioteca-tests-\(UUID().uuidString)"
        let preferences = Preferences(defaults: try #require(UserDefaults(suiteName: name)))
        let queue = ConversionQueue(mode: mode, settings: AppSettings(preferences: preferences), preferences: preferences)
        return (queue, { UserDefaults.standard.removePersistentDomain(forName: name) })
    }

    @Test("A folder dropped together with a book inside it lists the book once")
    func overlappingDrop() async throws {
        let workspace = try TemporaryDirectory()
        defer { workspace.remove() }
        let book = workspace.url.appendingPathComponent("a.txt")
        try Data("x".utf8).write(to: book)
        let (queue, forget) = try makeQueue(.quick)
        defer { forget() }

        await queue.add([workspace.url, book]).value

        #expect(queue.jobs.count == 1)
    }

    @Test("Two books that share a name are both converted; a second run skips them")
    func sameNameInOneRun() async throws {
        let workspace = try TemporaryDirectory()
        defer { workspace.remove() }
        let library = workspace.url.appendingPathComponent("Library", isDirectory: true)
        try FileManager.default.createDirectory(at: library, withIntermediateDirectories: true)
        let text = NSAttributedString(string: "Κείμενο")
        for (name, type) in [("Book.rtf", NSAttributedString.DocumentType.rtf), ("book.docx", .officeOpenXML)] {
            try text.data(from: NSRange(location: 0, length: text.length), documentAttributes: [.documentType: type])
                .write(to: library.appendingPathComponent(name))
        }
        let (queue, forget) = try makeQueue(.batch)
        defer { forget() }
        queue.targetFormat = .pdf
        queue.outputDirectory = workspace.url.appendingPathComponent("out", isDirectory: true)
        let output = workspace.url.appendingPathComponent("out/Library")

        await queue.add([library]).value
        queue.start()
        await queue.finishRunning()
        #expect(try FileManager.default.contentsOfDirectory(atPath: output.path).count == 2)

        // As after a run stopped between the two, or complete: only what is missing is made.
        for missing in ["Book 2.pdf", nil] {
            if let missing { try FileManager.default.removeItem(at: output.appendingPathComponent(missing)) }
            queue.clearAll()
            await queue.add([library]).value
            queue.start()
            await queue.finishRunning()
            #expect(try FileManager.default.contentsOfDirectory(atPath: output.path).count == 2)
        }
    }
}
