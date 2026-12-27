import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Reads and writes an EPUB's title, authors and cover by editing its package
/// document (the OPF), with the `zip` and `unzip` every Mac has.
enum EPUBMetadata {
    private static let zip = URL(fileURLWithPath: "/usr/bin/zip")
    private static let unzip = URL(fileURLWithPath: "/usr/bin/unzip")
    private static let dublinCore = "http://purl.org/dc/elements/1.1/"
    private static let container = "META-INF/container.xml"
    private static let coverID = "biblioteca-cover"
    /// The picture formats every EPUB reader must show; a cover in another becomes a JPEG.
    private static let coreImageTypes: [UTType] = [.jpeg, .png, .gif, .svg, .webP]
    private static let coverQuality = 0.9
    /// Longest side of a converted cover, in pixels: larger than any reader's screen shows it.
    private static let coverPixels = 2560
    /// Several authors are written as one `dc:creator` each and read back joined with this.
    static let authorSeparator = " & "

    static func read(_ epub: URL) async throws -> BookMetadata {
        let workspace = try TemporaryDirectory()
        defer { workspace.remove() }
        let package = try await Package(opening: epub, into: workspace.url)
        let title = package.metadataElements(named: "title").first?.stringValue ?? ""
        let authors = package.metadataElements(named: "creator").compactMap(\.stringValue)
        return BookMetadata(title: title, author: authors.joined(separator: authorSeparator))
    }

    static func write(_ metadata: BookMetadata, to epub: URL) async throws {
        let workspace = try TemporaryDirectory()
        defer { workspace.remove() }
        let root = workspace.url.appendingPathComponent("book", isDirectory: true)
        let package = try await Package(unpacking: epub, into: root)

        if !metadata.title.isEmpty {
            package.replaceMetadata(named: "title", with: [metadata.title])
        }
        if !metadata.author.isEmpty {
            let authors = metadata.author.components(separatedBy: "&")
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
            package.replaceMetadata(named: "creator", with: authors)
        }
        if let cover = metadata.cover {
            try package.setCover(cover)
        }
        try package.save()
        try await repack(root, to: epub, in: workspace.url)
    }

    /// The EPUB spec requires `mimetype` first and uncompressed.
    private static func repack(_ root: URL, to epub: URL, in workspace: URL) async throws {
        let staged = workspace.appendingPathComponent("repacked.epub")
        try await ProcessRunner.run(zip, arguments: ["-X0q", staged.path, "mimetype"], workingDirectory: root)
        // The names come from the book: after "--" none of them can pass for an option.
        // Links are packed as links (-y): followed, one to its own folder would multiply the files.
        let rest = try FileManager.default.contentsOfDirectory(atPath: root.path).filter { $0 != "mimetype" }
        try await ProcessRunner.run(zip, arguments: ["-Xry9Dq", staged.path, "--"] + rest, workingDirectory: root)
        _ = try FileManager.default.replaceItemAt(epub, withItemAt: staged)
    }

    /// Extracts the whole EPUB, or only `member`, into `folder`.
    private static func extract(_ epub: URL, member: String? = nil, into folder: URL) async throws {
        let members = member.map { [literalPattern($0)] } ?? []
        try await ProcessRunner.run(unzip, arguments: ["-qo", epub.path] + members + ["-d", folder.path],
                                    reading: epub)
    }

    /// A JPEG of a picture such as the HEIC photos of an iPhone, turned upright.
    private static func writeJPEG(of image: URL, to output: URL) throws {
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                        kCGImageSourceCreateThumbnailWithTransform: true,
                                        kCGImageSourceThumbnailMaxPixelSize: coverPixels]
        guard let source = CGImageSourceCreateWithURL(image as CFURL, nil),
              let picture = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
              let destination = CGImageDestinationCreateWithURL(output as CFURL, UTType.jpeg.identifier as CFString, 1, nil)
        else { throw MetadataError.unreadableCover(image.lastPathComponent) }
        CGImageDestinationAddImage(destination, picture,
                                   [kCGImageDestinationLossyCompressionQuality: coverQuality] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            throw MetadataError.unreadableCover(image.lastPathComponent)
        }
    }

    /// `unzip` reads member names as patterns, and a leading "-" as an option.
    private static func literalPattern(_ name: String) -> String {
        name.map { "[*?-".contains($0) ? "[\($0)]" : String($0) }.joined()
    }

    /// An EPUB's package document, parsed, in the folder the book was unpacked into.
    private final class Package {
        let opf: URL
        let document: XMLDocument

        /// Unpacks the whole book, to change it.
        convenience init(unpacking epub: URL, into folder: URL) async throws {
            try await EPUBMetadata.extract(epub, into: folder)
            let opf = try Self.packagePath(in: folder, of: epub)
            try self.init(opf: Self.contained(opf, in: folder, of: epub))
        }

        /// Unpacks only the package document, to read it.
        convenience init(opening epub: URL, into folder: URL) async throws {
            try await EPUBMetadata.extract(epub, member: EPUBMetadata.container, into: folder)
            let opf = try Self.packagePath(in: folder, of: epub)
            // Checked first too: a path leading outside is refused, not looked up.
            _ = try Self.contained(opf, in: folder, of: epub)
            do {
                try await EPUBMetadata.extract(epub, member: opf, into: folder)
            } catch is ConversionError {
                // Accents on a command line are always taken apart, so `unzip`
                // may not find a name stored with them composed.
                try await EPUBMetadata.extract(epub, into: folder)
            }
            try self.init(opf: Self.contained(opf, in: folder, of: epub))
        }

        private init(opf: URL) throws {
            self.opf = opf
            document = try Self.parse(opf)
        }

        private static func packagePath(in folder: URL, of epub: URL) throws -> String {
            let container = try parse(contained(EPUBMetadata.container, in: folder, of: epub))
            guard let path = try container.nodes(forXPath: "//*[local-name()='rootfile']/@full-path").first?.stringValue
            else { throw ConversionError.unreadableDocument(epub.lastPathComponent) }
            return path
        }

        /// `path` inside `folder`. The book chooses the path and may hold
        /// symbolic links, so anything that leads outside is refused.
        private static func contained(_ path: String, in folder: URL, of epub: URL) throws -> URL {
            let root = folder.resolvingSymlinksInPath().standardizedFileURL.path
            let file = folder.appendingPathComponent(path).resolvingSymlinksInPath().standardizedFileURL
            guard file.path.hasPrefix(root + "/") else {
                throw ConversionError.unreadableDocument(epub.lastPathComponent)
            }
            return file
        }

        /// Entities that point at other files or addresses are not followed.
        private static func parse(_ url: URL) throws -> XMLDocument {
            try XMLDocument(contentsOf: url, options: .nodeLoadExternalEntitiesNever)
        }

        private func element(_ localName: String) -> XMLElement? {
            try? document.nodes(forXPath: "//*[local-name()='\(localName)']").first as? XMLElement
        }

        func metadataElements(named name: String) -> [XMLElement] {
            (element("metadata")?.children ?? []).compactMap { $0 as? XMLElement }
                .filter { $0.localName == name && $0.uri == EPUBMetadata.dublinCore }
        }

        func replaceMetadata(named name: String, with values: [String]) {
            guard let metadata = element("metadata") else { return }
            let existing = metadataElements(named: name)
            let position = existing.first?.index ?? metadata.childCount
            existing.reversed().forEach { metadata.removeChild(at: $0.index) }
            for (offset, value) in values.enumerated() {
                let element = XMLElement(name: "dc:\(name)", uri: EPUBMetadata.dublinCore)
                element.stringValue = value
                metadata.insertChild(element, at: min(position + offset, metadata.childCount))
            }
        }

        /// Copies the image next to the OPF and marks it as the cover, the
        /// EPUB 3 way (`cover-image`) and the EPUB 2 way (`<meta name="cover">`).
        func setCover(_ image: URL) throws {
            guard let manifest = element("manifest"), let metadata = element("metadata") else { return }
            let isCore = UTType(filenameExtension: image.pathExtension).map(EPUBMetadata.coreImageTypes.contains) ?? false
            let ext = isCore ? image.pathExtension.lowercased() : "jpg"
            let fileName = "\(EPUBMetadata.coverID).\(ext)"
            let destination = opf.deletingLastPathComponent().appendingPathComponent(fileName)
            try? FileManager.default.removeItem(at: destination)
            if isCore {
                try FileManager.default.copyItem(at: image, to: destination)
            } else {
                try EPUBMetadata.writeJPEG(of: image, to: destination)
            }

            for item in manifest.children?.compactMap({ $0 as? XMLElement }) ?? [] {
                if item.attribute(forName: "id")?.stringValue == EPUBMetadata.coverID {
                    manifest.removeChild(at: item.index)
                } else if let properties = item.attribute(forName: "properties") {
                    let kept = (properties.stringValue ?? "").split(separator: " ")
                        .filter { $0 != "cover-image" }.joined(separator: " ")
                    if kept.isEmpty { item.removeAttribute(forName: "properties") } else { properties.stringValue = kept }
                }
            }
            let mediaType = UTType(filenameExtension: ext)?.preferredMIMEType ?? "image/jpeg"
            manifest.addChild(Self.element("item", ["id": EPUBMetadata.coverID, "href": fileName,
                                                     "media-type": mediaType, "properties": "cover-image"]))

            let oldMeta = metadata.children?.compactMap { $0 as? XMLElement }
                .filter { $0.localName == "meta" && $0.attribute(forName: "name")?.stringValue == "cover" } ?? []
            oldMeta.reversed().forEach { metadata.removeChild(at: $0.index) }
            metadata.addChild(Self.element("meta", ["name": "cover", "content": EPUBMetadata.coverID]))
        }

        private static func element(_ name: String, _ attributes: [String: String]) -> XMLElement {
            let element = XMLElement(name: name)
            element.setAttributesWith(attributes)
            return element
        }

        func save() throws {
            try document.xmlData(options: [.nodeCompactEmptyElement]).write(to: opf)
        }
    }
}
