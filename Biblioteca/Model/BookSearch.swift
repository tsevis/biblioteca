import Foundation

/// The Batch tab's search: narrows a long list of books by name and folder.
enum BookSearch {
    /// Books whose name or folder contains every word of the query, ignoring case
    /// and accents ("σεφερης" finds "Σεφέρης"). An empty query keeps every book.
    static func filter(_ jobs: [ConversionJob], query: String) -> [ConversionJob] {
        let words = query.split(whereSeparator: \.isWhitespace).map { key(for: String($0)) }
        guard !words.isEmpty else { return jobs }
        return jobs.filter { job in
            words.allSatisfy { job.searchKey.range(of: $0, options: .literal) != nil }
        }
    }

    /// Text without case or accents. Each book keeps its own ready, since
    /// folding thousands of names at every keystroke makes typing stutter.
    static func key(for text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }
}
