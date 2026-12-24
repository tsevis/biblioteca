import SwiftUI

extension ConversionJob.Status {
    /// The status in a word or two; nil for a book still waiting.
    var label: String? {
        switch self {
        case .waiting: nil
        case let .converting(progress): progress.map { String(localized: "Converting \(Int($0 * 100))%") } ?? String(localized: "Converting")
        case .finished: String(localized: "Converted")
        case .failed: String(localized: "Failed")
        case .cancelled: String(localized: "Stopped")
        case let .skipped(reason): reason
        }
    }

    /// Why a book was not converted.
    var message: String? {
        if case let .failed(message) = self { message } else { nil }
    }

    var isProblem: Bool {
        if case .failed = self { true } else { false }
    }
}

/// A small mark on the corner of a cover that is done.
struct StatusBadge: View {
    let status: ConversionJob.Status

    var body: some View {
        if let (symbol, color) = mark {
            Image(systemName: symbol)
                .font(.system(size: 21, weight: .semibold))
                .symbolRenderingMode(.palette)
                .foregroundStyle(.white, color)
                .shadow(color: .black.opacity(0.3), radius: 2, y: 1)
                .accessibilityHidden(true)
        }
    }

    private var mark: (String, Color)? {
        switch status {
        case .waiting, .converting: nil
        case .finished: ("checkmark.circle.fill", .green)
        case .failed: ("exclamationmark.circle.fill", .orange)
        case .cancelled: ("pause.circle.fill", .gray)
        case .skipped: ("arrow.uturn.forward.circle.fill", .gray)
        }
    }
}

/// How far the book under it has come.
struct ConvertingRing: View {
    let status: ConversionJob.Status
    private static let line: CGFloat = 5

    var body: some View {
        if case let .converting(progress) = status {
            ZStack {
                Circle().fill(.black.opacity(0.55))
                if let progress {
                    Circle().inset(by: 8).stroke(.white.opacity(0.25), lineWidth: Self.line)
                    Circle().inset(by: 8).trim(from: 0, to: progress)
                        .stroke(.white, style: StrokeStyle(lineWidth: Self.line, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(.easeOut(duration: 0.2), value: progress)
                } else {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(.white)
                        .symbolEffect(.variableColor.iterative)
                }
            }
            .frame(width: 56, height: 56)
            .accessibilityHidden(true)
        }
    }
}
