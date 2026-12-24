import CoreGraphics
import Foundation
import ImageIO
import QuickLookThumbnailing

/// Makes a small picture of a book's first page. Books come from anywhere, so none is
/// opened in the app itself: Quick Look and the sandboxed tools draw the page.
struct CoverMaker: Sendable {
    /// The longest a tool may take; laying out a very long book is not worth a picture.
    private static let patience = Duration.seconds(20)
    /// Twice the largest size a cover is shown at, for Retina screens.
    static let size = CGSize(width: 520, height: 720)

    let mutool: URL?
    let ddjvu: URL?

    init(tools: ToolLocator) {
        mutool = tools.url(for: "mutool")
        ddjvu = tools.url(for: "ddjvu")
    }

    /// The first page, or nil for a book that has none to show.
    func cover(of book: URL, format: BookFormat) async -> CGImage? {
        switch format {
        case .pdf: await quickLook(book)
        case .epub, .mobi, .fb2, .cbz, .xps: await drawn(book, as: "png", with: mutool) { page in
            ["draw", "-q", "-F", "png", "-w", Self.width, "-h", Self.height, "-o", page.path, book.path, "1"]
        }
        case .djvu: await drawnDjVu(book)
        case .txt, .docx, .rtf, .html: nil
        }
    }

    /// An image file at the size of a cover.
    static func picture(at url: URL) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                        kCGImageSourceCreateThumbnailWithTransform: true,
                                        kCGImageSourceThumbnailMaxPixelSize: size.height]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    private static let width = String(Int(size.width))
    private static let height = String(Int(size.height))

    private func quickLook(_ book: URL) async -> CGImage? {
        let request = QLThumbnailGenerator.Request(fileAt: book, size: Self.size, scale: 1,
                                                   representationTypes: .thumbnail)
        return await withCheckedContinuation { continuation in
            QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { made, _ in
                continuation.resume(returning: made?.cgImage)
            }
        }
    }

    private func drawnDjVu(_ book: URL) async -> CGImage? {
        guard let workspace = try? TemporaryDirectory() else { return nil }
        defer { workspace.remove() }
        // DjVuLibre reads only ASCII paths; see ASCIIStaging.
        let staged = workspace.url.appendingPathComponent("book.djvu")
        guard (try? FileManager.default.copyItem(at: book, to: staged)) != nil else { return nil }
        return await drawn(staged, as: "ppm", with: ddjvu) { page in
            ["-format=ppm", "-page=1", "-size=\(Self.width)x\(Self.height)", staged.path, page.path]
        }
    }

    private func drawn(_ book: URL, as type: String, with tool: URL?,
                       arguments: (URL) -> [String]) async -> CGImage? {
        guard let tool, let workspace = try? TemporaryDirectory() else { return nil }
        defer { workspace.remove() }
        let page = workspace.url.appendingPathComponent("page.\(type)")
        let arguments = arguments(page)
        await withTaskGroup(of: Void.self) { group in
            group.addTask { try? await ProcessRunner.run(tool, arguments: arguments, reading: book) }
            group.addTask { try? await Task.sleep(for: Self.patience) }
            await group.next()
            group.cancelAll()
        }
        return Self.picture(at: page)
    }
}
