import Foundation
import PDFKit

/// How PDF pages are compressed when making a DjVu.
enum DjVuEncoding: String, CaseIterable, Identifiable, Sendable {
    /// Bitonal JB2 (`cjb2`): small files, right for text and line art.
    case blackAndWhite
    /// Wavelet IW44 (`c44`): keeps colour and greys, much larger files.
    case color

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .blackAndWhite: String(localized: "Black & white (text)")
        case .color: String(localized: "Color (images)")
        }
    }
}

/// Paths of the DjVuLibre tools; any may be missing.
struct DjVuTools: Sendable {
    let ddjvu: URL?
    let djvutxt: URL?
    let c44: URL?
    let cjb2: URL?
    let djvm: URL?
    let djvused: URL?
}

/// Reads and writes DjVu with DjVuLibre.
///
/// PDF → DjVu renders every page natively, encodes each with `cjb2` or `c44`,
/// bundles them with `djvm`, then copies the PDF's text onto the pages with
/// `djvused` so the DjVu stays searchable.
struct DjVuEngine: ConversionEngine {
    let id = EngineID.djvulibre
    let tools: DjVuTools
    let dpi: Int
    let encoding: DjVuEncoding

    private var pageEncoder: URL? {
        encoding == .blackAndWhite ? tools.cjb2 : tools.c44
    }

    func canConvert(from source: BookFormat, to target: BookFormat) -> Bool {
        switch (source, target) {
        case (.djvu, .pdf): tools.ddjvu != nil
        case (.djvu, .txt): tools.djvutxt != nil
        case (.pdf, .djvu): pageEncoder != nil && tools.djvm != nil
        default: false
        }
    }

    func convert(_ input: URL, to output: URL, from source: BookFormat, target: BookFormat,
                 progress: @escaping ProgressHandler) async throws {
        switch (source, target, tools.ddjvu, tools.djvutxt, pageEncoder, tools.djvm) {
        case let (.djvu, .pdf, ddjvu?, _, _, _):
            progress(nil)
            try await ASCIIStaging.run(input: input, output: output) { input, output in
                try await ProcessRunner.run(ddjvu, arguments: ["-format=pdf", "-quality=85", input.path, output.path])
            }
        case let (.djvu, .txt, _, djvutxt?, _, _):
            progress(nil)
            try await ASCIIStaging.run(input: input, output: output) { input, output in
                try await ProcessRunner.run(djvutxt, arguments: [input.path, output.path])
            }
        case let (.pdf, .djvu, _, _, encoder?, djvm?):
            try await ASCIIStaging.run(input: input, output: output) { input, output in
                try await encodePDF(input, to: output, encoder: encoder, djvm: djvm, progress: progress)
            }
        default:
            throw ConversionError.unsupportedRoute(from: source, to: target)
        }
    }

    private func encodePDF(_ input: URL, to output: URL, encoder: URL, djvm: URL,
                           progress: @escaping ProgressHandler) async throws {
        guard let document = PDFDocument(url: input), document.pageCount > 0 else {
            throw ConversionError.unreadableDocument(input.lastPathComponent)
        }
        let workspace = try TemporaryDirectory()
        defer { workspace.remove() }
        let folder = workspace.url

        // Pages are drawn one by one; encoding them is what runs side by side.
        let encoded = try await PageWork.map(
            pages: document.pageCount,
            progress: { fraction in progress(fraction.map { $0 * Self.encodingShare }) }
        ) { index -> DrawnPage? in
            guard let page = document.page(at: index) else { return nil }
            return try draw(page, to: folder.appendingPathComponent(String(format: "p%05d.%@", index, imageExtension)))
        } work: { index, page in
            let name = String(format: "p%05d.djvu", index)
            try await encode(page.image, dpi: page.dpi, to: folder.appendingPathComponent(name), with: encoder)
            return EncodedPage(name: name, dpi: page.dpi, size: page.size, lines: page.lines)
        }
        let pages = encoded.sorted { $0.key < $1.key }.map(\.value)

        // Bare names from inside the folder: thousands of full paths would not fit on a command line.
        try await ProcessRunner.run(djvm, arguments: ["-c", output.path] + pages.map(\.name), workingDirectory: folder)

        let script = pages.enumerated().filter { !$0.element.lines.isEmpty }.map { index, page in
            DjVuTextLayer.script(page: index + 1, lines: page.lines, pageSize: page.size, dpi: page.dpi)
        }.joined()
        if let djvused = tools.djvused, !script.isEmpty {
            let file = folder.appendingPathComponent("text.djvused")
            try Data((script + "save\n").utf8).write(to: file)
            try await ProcessRunner.run(djvused, arguments: ["-f", file.path, output.path])
        }
        progress(1)
    }

    /// Progress share of encoding the pages; bundling them takes the rest.
    private static let encodingShare = 0.95

    private struct DrawnPage: Sendable {
        let image: URL
        let dpi: Int
        let size: CGSize
        let lines: [TextLine]
    }

    private struct EncodedPage: Sendable {
        let name: String
        let dpi: Int
        let size: CGSize
        let lines: [TextLine]
    }

    private var imageExtension: String { encoding == .blackAndWhite ? "pbm" : "ppm" }

    private func draw(_ page: PDFPage, to image: URL) throws -> DrawnPage {
        let dpi = PageRasterizer.dpi(for: page, wanted: dpi)
        switch encoding {
        case .blackAndWhite: try PageRasterizer.writePBM(of: page, dpi: dpi, to: image)
        case .color: try PageRasterizer.writePPM(of: page, dpi: dpi, to: image)
        }
        return DrawnPage(image: image, dpi: dpi, size: SearchablePDF.displaySize(of: page),
                         lines: PDFTextExtractor.lines(of: page))
    }

    private func encode(_ image: URL, dpi: Int, to encoded: URL, with encoder: URL) async throws {
        defer { try? FileManager.default.removeItem(at: image) }
        let lossy = encoding == .blackAndWhite ? ["-lossy"] : []
        try await ProcessRunner.run(encoder, arguments: ["-dpi", String(dpi)] + lossy + [image.path, encoded.path])
    }
}
