import SwiftUI

/// The chosen book, beside the others.
struct BookDetailView: View {
    @Environment(ConversionQueue.self) private var queue
    let job: ConversionJob
    let edit: () -> Void
    let close: () -> Void

    private static let width: CGFloat = 288

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                BookCover(job: job, size: CGSize(width: 190, height: 260))
                    .id(job.id)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 22)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(Brand.serif(20)).textSelection(.enabled)
                    if !job.metadata.author.isEmpty { Text(job.metadata.author).foregroundStyle(.secondary) }
                    Text(job.name).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
                    if !job.relativeFolder.isEmpty {
                        Label(job.relativeFolder, systemImage: "folder").font(.caption).foregroundStyle(.secondary)
                    }
                }
                Card { route }
                if let status { Card(isMarked: true) { status } }
                actions
            }
            .padding(18)
        }
        .overlay(alignment: .topTrailing) {
            Button("Close", systemImage: "xmark", action: close)
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .padding(12)
                .help("Close")
        }
        .frame(width: Self.width)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var title: String {
        job.metadata.title.isEmpty ? job.source.deletingPathExtension().lastPathComponent : job.metadata.title
    }

    private var route: some View {
        let target = queue.targetFormat, path = queue.routeDescription(for: job)
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text(job.format?.displayName ?? String(localized: "Unknown"))
                Image(systemName: "arrow.right").foregroundStyle(Brand.accent)
                Text(target.displayName)
            }
            .font(.headline)
            if let path {
                Text("With \(path)").font(.callout).foregroundStyle(.secondary)
            } else if job.format == target {
                Text("It is already \(target.displayName), so it stays as it is").font(.callout).foregroundStyle(.secondary)
            } else {
                Text("No converter can do this. See Settings.").font(.callout).foregroundStyle(.orange)
            }
            let lost = queue.unwritableFields(for: job)
            if !lost.isEmpty {
                Text("\(target.displayName) cannot hold: \(lost.map(\.displayName).joined(separator: ", "))")
                    .font(.callout).foregroundStyle(.orange)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var status: AnyView? {
        guard let label = job.status.label, job.format != queue.targetFormat || queue.routeDescription(for: job) != nil
        else { return nil }
        return AnyView(VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.headline).monospacedDigit()
            if case let .converting(progress?) = job.status { ProgressView(value: progress) }
            if let message = job.status.message {
                Text(message).font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
        })
    }

    @ViewBuilder
    private var actions: some View {
        VStack(spacing: 8) {
            if case let .finished(url) = job.status {
                Button { Finder.show(url) } label: {
                    Label("Show Converted Book", systemImage: "folder").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            }
            if job.isPending {
                Button(action: edit) {
                    Label("Title, Author and Cover…", systemImage: "tag").frame(maxWidth: .infinity)
                }
            }
            Button { Finder.show(job.source) } label: {
                Label("Show Original", systemImage: "doc.viewfinder").frame(maxWidth: .infinity)
            }
        }
        .controlSize(.large)
    }
}
