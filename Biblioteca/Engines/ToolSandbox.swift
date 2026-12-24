import Foundation

/// Runs a converter walled off from the rest of the Mac.
///
/// The converters parse books from anywhere, in C, so one crafted to exploit
/// them must gain nothing. A tool may read the system, its own files and the one
/// book it is given, and write only to biblioteca's scratch folders. It
/// has no network and cannot start other programs. Without `sandbox-exec`
/// nothing is converted, rather than converted unprotected.
enum ToolSandbox {
    static let launcher = URL(fileURLWithPath: "/usr/bin/sandbox-exec")

    /// What the launcher is given to run `tool`, which may read `input`: a book, or a folder.
    static func arguments(for tool: URL, reading input: URL?) -> [String] {
        let path = realPath(of: tool)
        return ["-p", profile(tool: path, input: input.map(realPath(of:))), path]
    }

    private static func profile(tool: String, input: String?) -> String {
        let folders = ["/usr", "/System", "/opt/homebrew", realPath(of: Bundle.main.bundleURL)] + (input.map { [$0] } ?? [])
        let readable = folders.map { "(subpath \(quoted($0)))" }.joined(separator: " ")
        let scratch = realPath(of: FileManager.default.temporaryDirectory) + "/" + TemporaryDirectory.prefix
        return """
        (version 1)
        (deny default)
        (import "bsd.sb")
        (allow file-read-metadata)
        (allow file-read* (literal "/") \(readable))
        (allow file-read* file-write* (prefix \(quoted(scratch))))
        (allow process-exec (literal \(quoted(tool))))
        """
    }

    /// The path as the disk spells it, which is what the sandbox compares with:
    /// links followed, and accents composed or not as they were saved.
    private static func realPath(of url: URL) -> String {
        guard let resolved = realpath(url.path, nil) else { return url.path }
        defer { free(resolved) }
        return String(cString: resolved)
    }

    /// Everything but plain ASCII is written as bytes: Foundation would take
    /// accents apart on the command line, and a quote would end the string.
    private static func quoted(_ path: String) -> String {
        let plain = Set("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789/._- ".utf8)
        return "\"" + path.utf8.map { plain.contains($0) ? String(UnicodeScalar($0)) : String(format: "\\x%02x", $0) }
            .joined() + "\""
    }
}
