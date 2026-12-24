import SwiftUI

/// A list without books: what it is for, and a place to drop some.
struct WelcomeView: View {
    let mode: ConversionQueue.Mode
    let isTargeted: Bool
    let isScanning: Bool
    let chooseBooks: () -> Void
    @State private var isHovering = false

    private var isHighlighted: Bool { isTargeted || isHovering }

    var body: some View {
        VStack(spacing: 0) {
            ShelfBanner(height: 150)
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    PageTitle(title: title, text: text)
                    dropArea
                    CardRow(icon: "text.viewfinder", title: String(localized: "Scanned books"),
                            text: String(localized: "With OCR on, scans become searchable and can turn into EPUB.")) {}
                    CardRow(icon: "lock.shield", title: String(localized: "Your originals stay as they are"),
                            text: String(localized: "Nothing is changed or overwritten, and nothing leaves this Mac.")) {}
                }
                .frame(maxWidth: 680, alignment: .leading)
                .padding(32)
                .frame(maxWidth: .infinity)
            }
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var title: String { mode == .batch ? String(localized: "Convert whole folders") : String(localized: "Convert your books") }

    private var text: String {
        switch mode {
        case .quick: String(localized: "Drop books here, choose a format, and find them beside the originals.")
        case .batch: String(localized: "Every book in a folder and its subfolders goes into one output folder, in the same order.")
        }
    }

    private var dropArea: some View {
        Button(action: chooseBooks) {
            VStack(spacing: 10) {
                if isScanning {
                    ProgressView()
                } else {
                    Image(systemName: mode == .batch ? "folder" : "books.vertical")
                        .font(.system(size: 42, weight: .light))
                        .foregroundStyle(Brand.accent)
                }
                Text(isScanning ? "Looking for books…" : "Drop books or folders here").font(Brand.serif(19))
                Text("or click to choose them").font(.callout).foregroundStyle(.secondary)
                Text(verbatim: "PDF · EPUB · MOBI · DjVu · FB2 · CBZ · XPS · HTML · TXT · DOCX · RTF")
                    .font(.caption).foregroundStyle(.secondary).padding(.top, 4)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 34)
            .background(RoundedRectangle(cornerRadius: 12).fill(Brand.accent.opacity(isHighlighted ? 0.12 : 0.05)))
            .overlay(RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Brand.accent.opacity(isHighlighted ? 0.9 : 0.4),
                              style: StrokeStyle(lineWidth: 1.5, dash: [7, 5])))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .pointerStyle(.link)
        .onHover { isHovering = $0 }
        .animation(.easeOut(duration: 0.14), value: isHighlighted)
        .accessibilityLabel("Add Books or Folders")
        .accessibilityHint("Opens a panel for choosing books or folders, or drop them here")
    }
}
