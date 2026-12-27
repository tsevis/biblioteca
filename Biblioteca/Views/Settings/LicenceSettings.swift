import AppKit
import SwiftUI

/// The licences of biblioteca and of everything inside it, with the source code of each.
struct LicenceSettings: View {
    @Environment(\.openURL) private var openURL
    private static let ownLicence = Bundle.main.url(forResource: "LICENSE", withExtension: nil)
    private static let ownSource = URL(string: "https://github.com/tsevis/biblioteca")

    var body: some View {
        PageTitle(title: String(localized: "Licences"),
                  text: String(localized: "biblioteca is free and open source. The tools inside it are the work of others, under their own licences, and the source code of each is one click away."))
        row(name: Brand.name, licence: "MIT", text: Self.ownLicence, source: Self.ownSource)
        ForEach(Component.all) { part in
            row(name: "\(part.name) \(part.version)", licence: part.licence, text: part.text, source: part.source)
        }
    }

    private func row(name: String, licence: String, text: URL?, source: URL?) -> some View {
        CardRow(icon: "doc.text", title: name, text: licence) {
            Button("Read Licence") { if let text { read(text) } }.disabled(text == nil)
            Button("Source Code") { if let source { openURL(source) } }.help(source?.absoluteString ?? "")
        }
    }

    /// In TextEdit: some of the files have no extension that says they are text.
    private func read(_ file: URL) {
        let editor = URL(fileURLWithPath: "/System/Applications/TextEdit.app")
        NSWorkspace.shared.open([file], withApplicationAt: editor, configuration: NSWorkspace.OpenConfiguration())
    }
}
