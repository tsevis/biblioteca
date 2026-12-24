import Foundation

/// Tells which book a converted file came from, by a note kept on the file
/// (an extended attribute). "Book.pdf" and "Book.docx" become "Book.epub" and
/// "Book 2.epub"; the names alone cannot say which of them is already done.
enum ConvertedBooks {
    private static let attribute = "com.tsevis.biblioteca.source"
    private static let maxLength = 1024

    /// Notes that `result` was made from `source`. Disks that keep no
    /// attributes are left as they are: such a file counts for any book of its name.
    static func mark(_ result: URL, madeFrom source: URL) {
        let name = Array(source.lastPathComponent.utf8)
        _ = setxattr(result.path, attribute, name, name.count, 0, 0)
    }

    /// Whether `directory` already holds `copies` books made from files named
    /// like `source`. A first file without a note, made by an older version or
    /// by hand, counts as this book.
    static func contains(_ source: URL, copies: Int, in directory: URL, fileExtension: String) -> Bool {
        let baseName = source.deletingPathExtension().lastPathComponent
        let existing = sequence(first: 1) { $0 + 1 }.lazy
            .map { Converter.numberedURL($0, in: directory, baseName: baseName, fileExtension: fileExtension) }
            .prefix { FileManager.default.fileExists(atPath: $0.path) }
        let origins: [String?] = existing.map { origin(of: $0) }
        if origins.isEmpty { return false }
        if origins[0] == nil { return true }
        return origins.filter { $0.map { isSameName($0, source.lastPathComponent) } == true }.count >= copies
    }

    /// Case is ignored, as Mac disks do.
    static func isSameName(_ first: String, _ second: String) -> Bool {
        first.caseInsensitiveCompare(second) == .orderedSame
    }

    private static func origin(of file: URL) -> String? {
        var buffer = [UInt8](repeating: 0, count: maxLength)
        let length = getxattr(file.path, attribute, &buffer, maxLength, 0, 0)
        return length > 0 ? String(decoding: buffer.prefix(length), as: UTF8.self) : nil
    }
}
