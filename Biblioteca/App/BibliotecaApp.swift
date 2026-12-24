import AppKit
import SwiftUI

@main
struct BibliotecaApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var settings: AppSettings
    @State private var quick: ConversionQueue
    @State private var batch: ConversionQueue
    @AppStorage("selectedTab") private var tab: MainTab = .convert
    /// The splash screen, shown at every launch and again from About biblioteca.
    @State private var isAboutPresented = true

    init() {
        let settings = AppSettings()
        _settings = State(initialValue: settings)
        _quick = State(initialValue: ConversionQueue(mode: .quick, settings: settings, preferences: Preferences()))
        _batch = State(initialValue: ConversionQueue(mode: .batch, settings: settings,
                                                     preferences: Preferences(prefix: "batch.")))
    }

    var body: some Scene {
        Window("biblioteca", id: "main") {
            AboutPresentation(isPresented: isAboutPresented, dismiss: { isAboutPresented = false }) {
                ContentView(quick: quick, batch: batch)
            }
            .environment(settings)
            .frame(minWidth: 720, minHeight: 540)
            .onAppear {
                appDelegate.queue = quick
                appDelegate.runningQueues = { [quick, batch].filter(\.isRunning) }
            }
        }
        .commands {
            // Replaces the standard About panel with the splash screen.
            CommandGroup(replacing: .appInfo) {
                Button("About biblioteca") { isAboutPresented = true }
            }
            CommandGroup(replacing: .newItem) {
                Button("Add Books or Folders…") {
                    let queue = tab == .batch ? batch : quick
                    FilePanels.chooseBooks { queue.add($0) }
                }
                    .keyboardShortcut("o")
            }
        }

        Settings {
            SettingsView()
                .environment(settings)
        }
    }
}

/// Receives books opened from Finder ("Open With" or a drop on the Dock icon),
/// and stops running conversions before the app quits.
final class AppDelegate: NSObject, NSApplicationDelegate {
    /// How long quitting waits for stopped conversions to clean up.
    private static let quitGrace = Duration.seconds(5)

    @MainActor var runningQueues: () -> [ConversionQueue] = { [] }
    @MainActor var queue: ConversionQueue? {
        didSet { flushPending() }
    }
    @MainActor private var pending: [URL] = []

    func application(_ application: NSApplication, open urls: [URL]) {
        MainActor.assumeIsolated {
            pending += urls
            flushPending()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    /// Quitting at once would leave the converters running on their own and
    /// their scratch files behind.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        let running = runningQueues()
        guard !running.isEmpty else { return .terminateNow }
        running.forEach { $0.cancel() }
        let finished = Task {
            for queue in running { await queue.finishRunning() }
            guard !Task.isCancelled else { return }
            sender.reply(toApplicationShouldTerminate: true)
        }
        Task {
            try? await Task.sleep(for: Self.quitGrace)
            finished.cancel()
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }

    @MainActor private func flushPending() {
        guard let queue, !pending.isEmpty else { return }
        queue.add(pending)
        pending = []
    }
}
