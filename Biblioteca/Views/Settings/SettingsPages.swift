import AppKit
import SwiftUI

struct PageSettings: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = settings
        PageTitle(title: String(localized: "Pages"),
                  text: String(localized: "How the pages of converted books are made."))
        CardRow(icon: "doc", title: String(localized: "PDF page size"),
                text: String(localized: "For EPUB, MOBI and other books without pages of their own.")) {
            Picker("PDF page size", selection: $settings.conversion.paper) {
                ForEach(PaperSize.allCases) { Text($0.displayName).tag($0) }
            }
            .labelsHidden().fixedSize()
        }
        CardRow(icon: "circle.lefthalf.filled", title: String(localized: "DjVu pages"),
                text: String(localized: "Black & white suits text and keeps files small; color keeps pictures.")) {
            Picker("DjVu pages", selection: $settings.conversion.djvuEncoding) {
                ForEach(DjVuEncoding.allCases) { Text($0.displayName).tag($0) }
            }
            .labelsHidden().fixedSize()
        }
        CardRow(icon: "square.grid.3x3", title: String(localized: "DjVu resolution"),
                text: String(localized: "Higher resolution gives sharper pages and larger files.")) {
            Picker("DjVu resolution", selection: $settings.conversion.djvuDPI) {
                ForEach(ConversionSettings.djvuDPIChoices, id: \.self) { Text("\($0) dpi").tag($0) }
            }
            .labelsHidden().fixedSize()
        }
    }
}

struct ScanSettings: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = settings
        PageTitle(title: String(localized: "Scanned books"),
                  text: String(localized: "OCR reads the text on photographed pages, on this Mac."))
        CardRow(icon: "character.book.closed", title: String(localized: "Language of scans"), text: recognizerNote) {
            Picker("Language of scans", selection: $settings.conversion.ocrLanguage) {
                ForEach(OCRLanguage.allCases) { Text($0.displayName).tag($0) }
            }
            .labelsHidden().fixedSize()
        }
        CardRow(icon: "checkmark.square", title: String(localized: "To use it"),
                text: String(localized: "Turn on OCR scans beside Convert. Convert and Batch each remember their own choice.")) {}
    }

    private var recognizerNote: String {
        let language = settings.conversion.ocrLanguage
        guard let ocr = settings.ocr else {
            return String(localized: "\(language.displayName) is read by Tesseract, which is not installed. See Converters.")
        }
        return String(localized: "\(language.displayName) is read by \(ocr.recognizer.name).")
    }
}

struct ConverterSettings: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        PageTitle(title: String(localized: "Converters"),
                  text: String(localized: "The tools that do the work. They come inside biblioteca; nothing needs installing."))
        ForEach(settings.tools.tools) { tool in
            CardRow(icon: tool.url == nil ? "xmark.circle" : "checkmark.circle.fill",
                    title: "\(tool.engine.displayName) — \(tool.id)", text: tool.purpose) {
                if tool.isBundled {
                    Text("Included").font(.callout).foregroundStyle(.secondary)
                } else if tool.url == nil {
                    Button("Copy Install Command") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(tool.installCommand, forType: .string)
                    }
                    .help(tool.installCommand)
                }
            }
        }
        Button("Check Again", systemImage: "arrow.clockwise") { settings.refreshTools() }
            .controlSize(.large)
            .padding(.top, 6)
    }
}
