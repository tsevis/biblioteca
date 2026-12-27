import Foundation

/// A program or library by others that travels inside the app, as Scripts/bundle-tools.py lists it.
struct Component: Decodable, Identifiable, Sendable {
    let name: String
    let version: String
    let licence: String
    /// The source code of the very version that is inside.
    let source: URL
    /// The text of its licence, in the folder of the list.
    let file: String

    var id: String { name }

    static let folder = Bundle.main.bundleURL.appendingPathComponent("Contents/Resources/Licences", isDirectory: true)

    var text: URL { Self.folder.appendingPathComponent(file) }

    /// Empty in a build without the bundled tools, such as the tests.
    static let all: [Component] = {
        guard let data = try? Data(contentsOf: folder.appendingPathComponent("components.json")) else { return [] }
        return (try? JSONDecoder().decode([Component].self, from: data)) ?? []
    }()
}
