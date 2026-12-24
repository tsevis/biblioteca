import AppKit
import SwiftUI

/// The splash screen: shown over the window at every launch and again from
/// About biblioteca, as in Zetesis.
struct AboutView: View {
    let close: () -> Void
    @Environment(\.openURL) private var openURL

    private static let artHeight: CGFloat = 260

    var body: some View {
        VStack(spacing: 0) {
            Image(nsImage: Brand.splashArt)
                .resizable()
                .scaledToFill()
                .frame(height: Self.artHeight)
                .clipped()
                .accessibilityHidden(true)
            title
            Text(Self.about)
                .font(.system(size: 12.5))
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 30)
                .padding(.bottom, 18)
            footer
        }
        .frame(width: 760)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var title: some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Text(Brand.name).font(Brand.serif(36, .bold)).foregroundStyle(Brand.accent)
            Text(Brand.tagline).font(.system(size: 14)).foregroundStyle(.secondary)
            Spacer()
            Text(Brand.version).font(.system(size: 11)).monospacedDigit().foregroundStyle(.secondary).fixedSize()
        }
        .padding(.horizontal, 30)
        .padding(.top, 20)
        .padding(.bottom, 12)
    }

    private var footer: some View {
        VStack(spacing: 0) {
            Divider()
            HStack(spacing: 14) {
                Image(nsImage: Brand.logo).resizable().scaledToFit().frame(height: 20).accessibilityHidden(true)
                Text("Created by Charis Tsevis, with the help of Claude Code.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                link("tsevis.com", Brand.website)
                link("github.com/tsevis", Brand.github)
                Spacer()
                Button("Continue", action: close)
                    .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 30)
            .padding(.vertical, 14)
        }
        .background(.bar)
    }

    private func link(_ label: String, _ url: URL?) -> some View {
        Button(label) { if let url { openURL(url) } }
            .buttonStyle(.link)
            .font(.system(size: 11))
            .pointerStyle(.link)
    }

    private static var about: String {
        [String(localized: "Drop books on the window and choose what they should become. biblioteca reads PDF, EPUB, MOBI, DjVu, FB2, Word and more, writes PDF, EPUB, DjVu and text, and reads scanned pages with OCR. Everything it needs is inside the app: MuPDF, DjVuLibre, Tesseract and its own PDF reader."),
         String(localized: "Nothing leaves this Mac. Originals are never changed or overwritten, and a conversion that fails leaves nothing half-written behind.")]
            .joined(separator: "\n\n")
    }
}

/// Blurs and disables the window's content while the splash screen is open.
struct AboutPresentation<Content: View>: View {
    let isPresented: Bool
    let dismiss: () -> Void
    @ViewBuilder let content: Content

    var body: some View {
        ZStack {
            content
                .blur(radius: isPresented ? 8 : 0)
                .disabled(isPresented)
                .accessibilityHidden(isPresented)
            if isPresented {
                AboutOverlay(dismiss: dismiss)
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        .animation(.easeOut(duration: 0.16), value: isPresented)
    }
}

private struct AboutOverlay: View {
    let dismiss: () -> Void
    @FocusState private var hasKeyboardFocus: Bool

    var body: some View {
        ZStack {
            Color.black.opacity(0.32)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture(perform: dismiss)
            AboutView(close: dismiss)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
                }
                .shadow(color: .black.opacity(0.22), radius: 30, y: 10)
        }
        .focusable()
        .focusEffectDisabled()
        .focused($hasKeyboardFocus)
        .onAppear { hasKeyboardFocus = true }
        .onKeyPress(.escape) {
            dismiss()
            return .handled
        }
        // A containing element: a label set on the overlay itself would replace
        // the names of the links and the Continue button inside it.
        .accessibilityElement(children: .contain)
        .accessibilityLabel("About biblioteca")
        .accessibilityAddTraits(.isModal)
    }
}
