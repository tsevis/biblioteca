import SwiftUI

/// Under the books: what they become and where, or how far they have come.
struct ConversionBar: View {
    @Environment(ConversionQueue.self) private var queue

    var body: some View {
        HStack(spacing: 14) {
            if queue.isRunning { progress } else { choices }
        }
        .padding(.horizontal, 16)
        .frame(height: 52)
        .background(.bar)
        .overlay(alignment: .top) { Divider() }
    }

    @ViewBuilder
    private var choices: some View {
        @Bindable var queue = queue
        Picker("Convert to", selection: $queue.targetFormat) {
            ForEach(BookFormat.outputFormats) { format in
                Text(format.displayName).tag(format)
            }
        }
        .fixedSize()

        outputMenu
            .frame(maxWidth: 190)
            .help(queue.outputDirectory?.path ?? outputPlaceholder)

        Toggle("OCR scans", isOn: $queue.recognizeScans)
            .fixedSize()
            .help(ocrHelp)
            .disabled(queue.settings.ocr == nil)

        if queue.mode == .batch {
            Toggle("Skip converted", isOn: $queue.skipExisting)
                .fixedSize()
                .help("Leave a book alone when its converted file is already in the output folder")
        }

        Spacer(minLength: 0)

        if queue.isScanning {
            ProgressView().controlSize(.small)
                .help("Looking for books in the folders")
                .accessibilityLabel("Looking for books")
        }

        Button { queue.start() } label: {
            Text(convertLabel).padding(.horizontal, 6)
        }
        .keyboardShortcut(.return, modifiers: .command)
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .fixedSize()
        .disabled(!queue.canStart)
        .help(convertHelp)
    }

    @ViewBuilder
    private var progress: some View {
        Text("\(queue.runDoneCount) of \(queue.runIDs.count)").fontWeight(.semibold).monospacedDigit().fixedSize()
        ProgressView(value: queue.runProgress)
            .frame(minWidth: 120, maxWidth: 260)
            .help("\(Int(queue.runProgress * 100))% of this run")
        if let job = queue.activeJob {
            Text(job.name).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
        }
        Spacer(minLength: 0)
        Button("Stop", role: .cancel) { queue.cancel() }
            .keyboardShortcut(.escape, modifiers: [])
            .controlSize(.large)
            .fixedSize()
    }

    /// The number of books, since the search narrows what Convert takes on.
    private var convertLabel: String {
        switch queue.convertibleVisibleCount {
        case 0: String(localized: "Convert")
        case let count: String(localized: "Convert \(count) Books")
        }
    }

    private var convertHelp: String {
        queue.mode == .batch && queue.outputDirectory == nil
            ? String(localized: "Choose an output folder first")
            : String(localized: "Convert the books that are not converted yet")
    }

    private var ocrHelp: String {
        guard let ocr = queue.settings.ocr else {
            return String(localized: "\(queue.settings.conversion.ocrLanguage.displayName) needs Tesseract. See Converters in Settings.")
        }
        return String(localized: "Read the text of scanned PDF and DjVu pages with \(ocr.recognizer.name), so they can be searched and become EPUB")
    }

    private var outputPlaceholder: String {
        queue.mode == .batch ? String(localized: "Choose output folder") : String(localized: "Next to originals")
    }

    private var outputMenu: some View {
        Menu {
            if queue.mode == .quick {
                Button("Next to Each Original") { queue.outputDirectory = nil }
            }
            Button("Choose Folder…") { FilePanels.chooseFolder { queue.outputDirectory = $0 } }
        } label: {
            Label(queue.outputDirectory?.lastPathComponent ?? outputPlaceholder,
                  systemImage: queue.outputDirectory == nil && queue.mode == .batch
                      ? "folder.badge.questionmark" : "folder")
        }
    }
}
