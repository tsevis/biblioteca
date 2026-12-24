import CoreGraphics
import Foundation
import PDFKit
import Testing

/// Books come from anywhere, so their contents must not steer the app.
@Suite("Untrusted books")
struct UntrustedBookTests {
    private static let title = BookMetadata(title: "Νέος τίτλος")

    /// Zips an EPUB whose container points at `opfPath`, with `extra` files at its top level.
    private func makeEPUB(in workspace: URL, opfPath: String = "content.opf", opf: String? = nil,
                          package: String = "content.opf", extra: [String] = [],
                          linkToSelf: String? = nil) async throws -> URL {
        let root = workspace.appendingPathComponent("source", isDirectory: true)
        try FileManager.default.createDirectory(at: root.appendingPathComponent("META-INF"),
                                                withIntermediateDirectories: true)
        let packageXML = opf ?? Self.opf(title: "Παλιός τίτλος")
        let files = [("mimetype", "application/epub+zip"),
                     ("META-INF/container.xml", "<container><rootfiles><rootfile full-path=\"\(opfPath)\"/></rootfiles></container>"),
                     (package, packageXML)] + extra.map { ($0, "x") }
        for (name, contents) in files {
            // Foundation would take the accents in the name apart; EPUBs come with them composed.
            let file = try #require(fopen("\(root.path)/\(name)", "w"))
            fputs(contents, file)
            fclose(file)
        }
        if let linkToSelf {
            try FileManager.default.createSymbolicLink(atPath: root.appendingPathComponent(linkToSelf).path,
                                                       withDestinationPath: ".")
        }
        let epub = workspace.appendingPathComponent("book.epub")
        try await ProcessRunner.run(URL(fileURLWithPath: "/usr/bin/zip"), arguments: ["-Xryq", epub.path, "."],
                                    workingDirectory: root)
        return epub
    }

    private static func opf(title: String, doctype: String = "") -> String {
        "\(doctype)<package xmlns=\"http://www.idpf.org/2007/opf\"><metadata xmlns:dc=\"http://purl.org/dc/elements/1.1/\">"
            + "<dc:title>\(title)</dc:title></metadata><manifest/></package>"
    }

    @Test("Files in an EPUB named like zip options are packed, not obeyed")
    func optionLikeFileNames() async throws {
        let workspace = try TemporaryDirectory()
        defer { workspace.remove() }
        let epub = try await makeEPUB(in: workspace.url, extra: ["-T", "-TTtouch PWNED;true"])

        try await EPUBMetadata.write(Self.title, to: epub)

        #expect(try await EPUBMetadata.read(epub).title == "Νέος τίτλος")
        let files = try await ProcessRunner.lines(of: URL(fileURLWithPath: "/usr/bin/unzip"), arguments: ["-Z1", epub.path])
        #expect(files.contains("-T"))
    }

    @Test("A package document with an accented Greek name is found")
    func greekPackageName() async throws {
        let workspace = try TemporaryDirectory()
        defer { workspace.remove() }
        let name = "βιβλίο.opf".precomposedStringWithCanonicalMapping
        let epub = try await makeEPUB(in: workspace.url, opfPath: name, package: name)
        #expect(try await EPUBMetadata.read(epub).title == "Παλιός τίτλος")
    }

    @Test("A link to its own folder inside an EPUB does not multiply its files")
    func linkLoop() async throws {
        let workspace = try TemporaryDirectory()
        defer { workspace.remove() }
        let epub = try await makeEPUB(in: workspace.url, linkToSelf: "loop")
        try await EPUBMetadata.write(Self.title, to: epub)
        let files = try await ProcessRunner.lines(of: URL(fileURLWithPath: "/usr/bin/unzip"), arguments: ["-Z1", epub.path])
        #expect(files.filter { $0.hasSuffix("content.opf") } == ["content.opf"])
    }

    @Test("An EPUB cannot name a package document outside itself")
    func packageOutsideTheBook() async throws {
        let workspace = try TemporaryDirectory()
        defer { workspace.remove() }
        let victim = workspace.url.appendingPathComponent("victim.opf")
        let original = Self.opf(title: "Ξένο αρχείο")
        try Data(original.utf8).write(to: victim)
        // Enough steps up to reach the root from any scratch folder.
        let climb = String(repeating: "../", count: 30) + victim.resolvingSymlinksInPath().path.dropFirst()
        let epub = try await makeEPUB(in: workspace.url, opfPath: climb)

        await #expect(throws: ConversionError.self) { _ = try await EPUBMetadata.read(epub) }
        await #expect(throws: ConversionError.self) { try await EPUBMetadata.write(Self.title, to: epub) }
        #expect(try String(contentsOf: victim, encoding: .utf8) == original)
    }

    @Test("An EPUB's XML cannot pull in other files on this Mac")
    func externalEntities() async throws {
        let workspace = try TemporaryDirectory()
        defer { workspace.remove() }
        let secret = workspace.url.appendingPathComponent("secret.txt")
        try Data("μυστικό".utf8).write(to: secret)
        let doctype = "<!DOCTYPE package [<!ENTITY s SYSTEM \"\(secret.absoluteString)\">]>"
        let epub = try await makeEPUB(in: workspace.url, opf: Self.opf(title: "&s;", doctype: doctype))

        let title = (try? await EPUBMetadata.read(epub).title) ?? ""
        #expect(!title.contains("μυστικό"))
    }

    @Test("A password-protected PDF is refused, not turned into blank pages")
    func lockedPDF() async throws {
        let workspace = try TemporaryDirectory()
        defer { workspace.remove() }
        let pdf = workspace.url.appendingPathComponent("locked.pdf")
        var box = CGRect(x: 0, y: 0, width: 200, height: 200)
        let options = [kCGPDFContextUserPassword: "x", kCGPDFContextOwnerPassword: "x"] as CFDictionary
        let context = try #require(CGContext(pdf as CFURL, mediaBox: &box, options))
        context.beginPDFPage(nil)
        context.endPDFPage()
        context.closePDF()

        await #expect(throws: ConversionError.self) {
            _ = try await Converter(engines: [AnyEngine()]).convert(pdf, to: .djvu, in: workspace.url) { _ in }
        }
    }

    @Test("Characters XML forbids are left out of the EPUB")
    func forbiddenCharacters() {
        #expect(EPUBWriter.escape("α\u{FFFE}β\u{FFFF}γ\u{0002}&") == "αβγ&amp;")
    }
}

/// Always succeeds, as an encoder does with the blank pages of a locked PDF.
private struct AnyEngine: ConversionEngine {
    let id = EngineID.djvulibre
    func canConvert(from source: BookFormat, to target: BookFormat) -> Bool { true }
    func convert(_ input: URL, to output: URL, from source: BookFormat, target: BookFormat,
                 progress: @escaping ProgressHandler) async throws {
        try Data("blank".utf8).write(to: output)
    }
}
