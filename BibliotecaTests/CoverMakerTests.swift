import CoreGraphics
import Foundation
import Testing

@Suite("Covers")
struct CoverMakerTests {
    @Test("The sandboxed tools draw the first page of an EPUB and of a DjVu with a Greek name",
          arguments: [BookFormat.epub, .djvu])
    func firstPage(format: BookFormat) async throws {
        let workspace = try TemporaryDirectory()
        defer { workspace.remove() }
        let tools = ToolLocator()
        let book = workspace.url.appendingPathComponent("Οδύσσεια.\(format.fileExtension)")
        if format == .epub {
            try await EPUBWriter.write(title: "Τ", author: nil, language: "el",
                                       chapters: [EPUBChapter(title: "Α", paragraphs: ["Κείμενο."])], to: book)
        } else {
            let page = workspace.url.appendingPathComponent("page.pbm"), staged = workspace.url.appendingPathComponent("p.djvu")
            try Data(("P1\n8 8\n" + String(repeating: "1 0 ", count: 32)).utf8).write(to: page)
            try await ProcessRunner.run(try #require(tools.url(for: "cjb2")), arguments: [page.path, staged.path])
            try FileManager.default.moveItem(at: staged, to: book)
        }

        let cover = try #require(await CoverMaker(tools: tools).cover(of: book, format: format))

        #expect(cover.height > 300)
    }
}
