import SwiftUI

struct JobRowView: View {
    @Environment(ConversionQueue.self) private var queue
    let job: ConversionJob
    let edit: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            BookCover(job: job, size: CGSize(width: 36, height: 50))
            VStack(alignment: .leading, spacing: 2) {
                Text(job.name)
                    .font(.headline)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(route == nil && job.format != queue.targetFormat ? Color.orange : .secondary)
                if let metadataLine {
                    Text(metadataLine)
                        .font(.caption)
                        .foregroundStyle(queue.unwritableFields(for: job).isEmpty ? Color.secondary : .orange)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 12)
            if job.isPending {
                Button(action: edit) {
                    Image(systemName: job.metadata.isEmpty ? "tag" : "tag.fill")
                }
                .buttonStyle(.borderless)
                .help("Edit title, author and cover")
                .accessibilityLabel("Edit Metadata")
            }
            StatusView(status: job.status)
        }
        .padding(.vertical, 4)
        .contextMenu { JobMenu(job: job, edit: edit) }
    }

    private var route: String? { queue.routeDescription(for: job) }

    private var subtitle: String {
        guard let format = job.format else { return String(localized: "Unknown format") }
        let target = queue.targetFormat
        // With OCR on, a scan has a route into its own format: it becomes searchable.
        guard let route else {
            if format == target { return place + String(localized: "Already \(target.displayName)") }
            return place + "\(format.displayName) → \(target.displayName): " + String(localized: "install a converter in Settings")
        }
        return place + "\(format.displayName) → \(target.displayName) · \(route)"
    }

    /// What will be written into the converted book, and what cannot be.
    private var metadataLine: String? {
        let metadata = job.metadata
        guard !metadata.isEmpty else { return nil }
        let parts = [metadata.title.isEmpty ? nil : "“\(metadata.title)”",
                     metadata.author.isEmpty ? nil : metadata.author,
                     metadata.cover == nil ? nil : String(localized: "new cover")].compactMap { $0 }
        let lost = queue.unwritableFields(for: job)
        guard !lost.isEmpty else { return parts.joined(separator: " · ") }
        let names = lost.map(\.displayName).joined(separator: ", ")
        return parts.joined(separator: " · ") + " — " + String(localized: "not in \(queue.targetFormat.displayName): \(names)")
    }

    /// In a batch, the folder the book came from and is written back into.
    private var place: String {
        job.relativeFolder.isEmpty ? "" : "\(job.relativeFolder) · "
    }
}

private struct StatusView: View {
    let status: ConversionJob.Status

    var body: some View {
        switch status {
        case .waiting:
            EmptyView()
        case let .converting(progress):
            if let progress {
                HStack(spacing: 6) {
                    ProgressView(value: progress).frame(width: 90)
                    Text(progress, format: .percent.precision(.fractionLength(0)))
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .frame(width: 34, alignment: .trailing)
                }
            } else {
                ProgressView().controlSize(.small)
            }
        case let .finished(url):
            Button {
                Finder.show(url)
            } label: {
                Label("Show", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            }
            .buttonStyle(.borderless)
            .help(url.path)
        case let .failed(message):
            Label("Failed", systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.red)
                .help(message)
        case .cancelled:
            Text("Stopped").foregroundStyle(.secondary)
        case let .skipped(reason):
            Label("Skipped", systemImage: "arrow.uturn.forward.circle")
                .foregroundStyle(.secondary)
                .help(reason)
        }
    }
}
