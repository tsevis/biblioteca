import AppKit

/// The language of the interface: English until another is chosen, whatever the Mac speaks.
enum AppLanguage: String, CaseIterable, Identifiable {
    case english = "en", greek = "el", italian = "it", german = "de", french = "fr"
    case spanish = "es", portuguese = "pt", dutch = "nl", ukrainian = "uk"

    /// Where macOS keeps an app's own choice, the one in System Settings included.
    private static let key = "AppleLanguages"

    var id: String { rawValue }

    /// Its name in the language itself, so whoever speaks it finds it.
    var name: String {
        let locale = Locale(identifier: rawValue)
        return (locale.localizedString(forLanguageCode: rawValue) ?? rawValue).capitalized(with: locale)
    }

    /// The language on screen now.
    static let shown = AppLanguage(rawValue: Bundle.main.preferredLocalizations.first ?? "") ?? .english

    /// Runs before anything else: the language is read once, when the first text is looked up.
    static func applyDefault() {
        let own = UserDefaults.standard.persistentDomain(forName: Bundle.main.bundleIdentifier ?? "")
        if own?[key] == nil { UserDefaults.standard.set([AppLanguage.english.rawValue], forKey: key) }
    }

    /// The language of the next launch.
    static var chosen: AppLanguage {
        get { UserDefaults.standard.stringArray(forKey: key)?.first.flatMap { AppLanguage(rawValue: String($0.prefix(2))) } ?? .english }
        set { UserDefaults.standard.set([newValue.rawValue], forKey: key) }
    }

    @MainActor
    static func reopen() {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration) { app, _ in
            guard app != nil else { return }
            Task { @MainActor in NSApplication.shared.terminate(nil) }
        }
    }
}
