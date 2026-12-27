import CoreGraphics
import CoreText
import Foundation
import PDFKit
import Testing

@Suite("PDF pages")
struct PDFPagesTests {
    /// A PDF with one page per width, each carrying `text(page)` near its top left.
    private func makePDF(widths: [CGFloat], text: (Int) -> String?) throws -> PDFDocument {
        let data = NSMutableData()
        let context = try #require(CGDataConsumer(data: data).flatMap { CGContext(consumer: $0, mediaBox: nil, nil) })
        let font = CTFontCreateWithName("Helvetica" as CFString, 14, nil)
        for (index, width) in widths.enumerated() {
            var box = CGRect(x: 0, y: 0, width: width, height: 600)
            let boxData = Data(bytes: &box, count: MemoryLayout<CGRect>.size)
            context.beginPDFPage([kCGPDFContextMediaBox: boxData] as CFDictionary)
            if let text = text(index) {
                context.textPosition = CGPoint(x: 50, y: 500)
                CTLineDraw(CTLineCreateWithAttributedString(NSAttributedString(
                    string: text, attributes: [.init(kCTFontAttributeName as String): font])), context)
            }
            context.endPDFPage()
        }
        context.closePDF()
        return try #require(PDFDocument(data: data as Data))
    }

    @Test("Two bookmarks on one page do not repeat its text")
    func bookmarksOnTheSamePage() throws {
        let document = try makePDF(widths: [400, 400]) { "Text of page \($0 + 1)" }
        let root = PDFOutline()
        for (label, index) in [("Part One", 0), ("Chapter 1", 0), ("Chapter 2", 1)] {
            let node = PDFOutline()
            node.label = label
            node.destination = PDFDestination(page: try #require(document.page(at: index)), at: .zero)
            root.insertChild(node, at: root.numberOfChildren)
        }
        document.outlineRoot = root

        let chapters = try PDFTextExtractor.chapters(of: document)

        #expect(chapters == [EPUBChapter(title: "Part One · Chapter 1", paragraphs: ["Text of page 1"]),
                             EPUBChapter(title: "Chapter 2", paragraphs: ["Text of page 2"])])
    }

    @Test("Recognising a scan keeps its table of contents, title and text")
    func searchableCopyKeepsBookmarks() throws {
        let workspace = try TemporaryDirectory()
        defer { workspace.remove() }
        let output = workspace.url.appendingPathComponent("searchable.pdf")
        let document = try makePDF(widths: [400, 400]) { _ in nil }
        document.documentAttributes = [PDFDocumentAttribute.titleAttribute: "Οδύσσεια"]
        let root = PDFOutline(), part = PDFOutline(), chapter = PDFOutline()
        part.label = "Μέρος Α"
        chapter.label = "Κεφάλαιο 1"
        chapter.destination = PDFDestination(page: try #require(document.page(at: 1)), at: CGPoint(x: 0, y: 600))
        part.insertChild(chapter, at: 0)
        root.insertChild(part, at: 0)
        document.outlineRoot = root

        let line = TextLine(text: "Recognised", frame: CGRect(x: 40, y: 500, width: 200, height: 16))
        try SearchablePDF.write(document, adding: [1: [line]], to: output)

        let result = try #require(PDFDocument(url: output))
        let kept = try #require(result.outlineRoot?.child(at: 0))
        #expect(kept.label == "Μέρος Α")
        #expect(kept.child(at: 0)?.label == "Κεφάλαιο 1")
        #expect(kept.child(at: 0)?.destination?.page.map(result.index(for:)) == 1)
        #expect(result.documentAttributes?[PDFDocumentAttribute.titleAttribute] as? String == "Οδύσσεια")
        #expect(result.page(at: 1)?.string?.contains("Recognised") == true)
    }

    @Test("A bookmark without a name still names its chapter")
    func namelessBookmark() throws {
        let document = try makePDF(widths: [400]) { _ in "Some text" }
        let root = PDFOutline(), node = PDFOutline()
        node.label = " "
        node.destination = PDFDestination(page: try #require(document.page(at: 0)), at: .zero)
        root.insertChild(node, at: 0)
        document.outlineRoot = root
        #expect(try PDFTextExtractor.chapters(of: document).map(\.title) == ["Chapter 1"])
    }

    @Test("A poster-sized page is drawn for DjVu at a resolution that fits in memory; a book page is not touched")
    func hugePagesLowerTheirResolution() {
        let poster = PDFPage(), book = PDFPage()
        poster.setBounds(CGRect(x: 0, y: 0, width: 14_400, height: 14_400), for: .mediaBox)
        book.setBounds(CGRect(x: 0, y: 0, width: 595, height: 842), for: .mediaBox)
        let dpi = PageRasterizer.dpi(for: poster, wanted: 600)
        #expect(dpi >= 25 && dpi <= 45)
        #expect(PageRasterizer.dpi(for: book, wanted: 600) == 600)
    }

    @Test("Lines on a turned page sit where the reader sees them")
    func rotatedPageLines() throws {
        let document = try makePDF(widths: [400]) { _ in "Turned text" }
        let page = try #require(document.page(at: 0))
        page.rotation = 90
        // Turned a quarter clockwise, the 400×600 page shows as 600×400 and its text runs downwards.
        let frame = try #require(PDFTextExtractor.lines(of: page).first).frame
        #expect(frame.height > frame.width)
        #expect(abs(frame.minX - 500) < 10 && abs(frame.maxY - 350) < 10)
    }

    @Test("Scanned pages are recognised together, and each keeps its own text")
    func pagesRecognisedConcurrently() async throws {
        let workspace = try TemporaryDirectory()
        defer { workspace.remove() }
        let input = workspace.url.appendingPathComponent("scan.pdf")
        let output = workspace.url.appendingPathComponent("searchable.pdf")
        #expect(try makePDF(widths: [300, 310, 320, 330]) { _ in nil }.write(to: input))
        let recognizer = WidthRecognizer()

        #expect(try await OCRProcessor(recognizer: recognizer, dpi: 72).makeSearchable(input, to: output) { _ in })

        let result = try #require(PDFDocument(url: output))
        let texts = (0..<result.pageCount).map { result.page(at: $0)?.string?.trimmingCharacters(in: .whitespacesAndNewlines) }
        #expect(texts == ["Page width 300", "Page width 310", "Page width 320", "Page width 330"])
        #expect(recognizer.peak > 1)
    }
}

/// Reads a page's width as its text; earlier pages take longer, so they finish out of order.
private final class WidthRecognizer: TextRecognizer, @unchecked Sendable {
    let name = "fake"
    private let lock = NSLock()
    private var running = 0
    private var highest = 0

    var peak: Int { lock.withLock { highest } }

    func recognize(_ image: CGImage, pageSize: CGSize) async throws -> [TextLine] {
        lock.withLock { running += 1; highest = max(highest, running) }
        defer { lock.withLock { running -= 1 } }
        try await Task.sleep(for: .milliseconds(Int(340 - pageSize.width) * 10))
        return [TextLine(text: "Page width \(Int(pageSize.width))", frame: CGRect(x: 40, y: 500, width: 200, height: 16))]
    }
}
