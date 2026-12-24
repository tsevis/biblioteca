import SwiftUI

/// The list as shelves, with every book's cover facing out.
struct ShelfView: View {
    @Environment(\.colorScheme) private var colorScheme
    let jobs: [ConversionJob]
    @Binding var selection: Set<ConversionJob.ID>
    let edit: (ConversionJob) -> Void
    let remove: (Set<ConversionJob.ID>) -> Void
    /// Measured inside the scroll view: a scroll bar that is always shown makes the shelves narrower.
    @State private var width: CGFloat = 0
    @FocusState private var isFocused: Bool

    private static let margin: CGFloat = 24

    private var columns: Int { max(1, Int((width - 2 * Self.margin) / ShelfBook.narrowest)) }

    /// The books share the board evenly.
    private var bookWidth: CGFloat { (width - 2 * Self.margin) / CGFloat(columns) }

    private struct Row: Identifiable {
        let jobs: [ConversionJob]
        let id: ConversionJob.ID
    }

    private var rows: [Row] {
        guard width > 0 else { return [] }
        return stride(from: 0, to: jobs.count, by: columns).map { start in
            Row(jobs: Array(jobs[start..<min(start + columns, jobs.count)]), id: jobs[start].id)
        }
    }

    var body: some View {
        let look = ShelfLook(colorScheme)
        ScrollViewReader { scroller in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(rows) { shelf($0, look) }
                }
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            }
            .contentShape(Rectangle())
            .onTapGesture {
                isFocused = true
                selection = []
            }
            .focusable()
            .focused($isFocused)
            .focusEffectDisabled()
            .onMoveCommand { move($0, scroller) }
            .onDeleteCommand { remove(selection) }
            // The panel of a chosen book makes the shelves narrower and moves every book.
            .onChange(of: columns) { showSelected(scroller) }
        }
        .background(LinearGradient(colors: look.wall, startPoint: .top, endPoint: .bottom))
    }

    private func shelf(_ row: Row, _ look: ShelfLook) -> some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(row.jobs) { job in
                ShelfBook(job: job, width: bookWidth, isSelected: selection.contains(job.id),
                          select: { select(job) }, edit: { edit(job) })
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Self.margin)
        .background(alignment: .top) { Ledge(look: look).offset(y: ShelfBook.floor) }
    }

    private func select(_ job: ConversionJob) {
        isFocused = true
        if NSEvent.modifierFlags.contains(.command) {
            selection = selection.symmetricDifference([job.id])
        } else {
            selection = [job.id]
        }
    }

    private func showSelected(_ scroller: ScrollViewProxy) {
        guard let place = jobs.firstIndex(where: { selection.contains($0.id) }) else { return }
        scroller.scrollTo(jobs[place - place % columns].id, anchor: .center)
    }

    private func move(_ direction: MoveCommandDirection, _ scroller: ScrollViewProxy) {
        guard !jobs.isEmpty else { return }
        let step = switch direction {
        case .left: -1
        case .right: 1
        case .up: -columns
        case .down: columns
        @unknown default: 0
        }
        let current = jobs.firstIndex { selection.contains($0.id) }
        let next = current.map { $0 + step } ?? 0
        guard jobs.indices.contains(next) else { return }
        selection = [jobs[next].id]
        withAnimation { scroller.scrollTo(jobs[next - next % columns].id, anchor: .center) }
    }
}

/// One book on a shelf, with its name under the board.
private struct ShelfBook: View {
    @Environment(ConversionQueue.self) private var queue
    let job: ConversionJob
    let width: CGFloat
    let isSelected: Bool
    let select: () -> Void
    let edit: () -> Void
    @State private var isHovered = false

    static let narrowest: CGFloat = 152
    private static let cover = CGSize(width: 128, height: 180)
    /// Room above the books for a raised one.
    private static let headroom: CGFloat = 22
    /// Where the board is, from the top of the row.
    static let floor = headroom + cover.height
    private static let raised: CGFloat = 7

    var body: some View {
        VStack(spacing: 0) {
            BookCover(job: job, size: Self.cover)
                .overlay { ConvertingRing(status: job.status) }
                .overlay(alignment: .bottomTrailing) { StatusBadge(status: job.status).offset(x: 6, y: -8) }
                .offset(y: isHovered || isSelected ? -Self.raised : 0)
                .animation(.easeOut(duration: 0.14), value: isHovered || isSelected)
                .padding(.top, Self.headroom)
            caption
                .padding(.top, Ledge.height + 7)
        }
        .frame(width: width)
        .padding(.bottom, 6)
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
        .gesture(TapGesture(count: 2).onEnded { if job.isPending { edit() } })
        .simultaneousGesture(TapGesture().onEnded(select))
        .contextMenu { JobMenu(job: job, edit: edit) }
        .help(job.status.message ?? job.name)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(job.name)
        .accessibilityValue(job.status.label ?? String(localized: "To convert"))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction(.default, select)
    }

    private var caption: some View {
        VStack(spacing: 1) {
            Text(job.source.deletingPathExtension().lastPathComponent)
                .font(.callout.weight(.medium))
                .lineLimit(1)
                .truncationMode(.middle)
                .foregroundStyle(isSelected ? .white : .primary)
                .padding(.horizontal, 7)
                .padding(.vertical, 1)
                .background { if isSelected { Capsule().fill(Brand.deepAccent) } }
            Text(detail)
                .font(.caption)
                .foregroundStyle(needsAttention ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
                .lineLimit(1)
        }
        .padding(.horizontal, 6)
    }

    private var route: String? { queue.routeDescription(for: job) }

    private var isAlreadyThere: Bool { job.format == queue.targetFormat && route == nil }
    private var needsAttention: Bool { job.status.isProblem || (route == nil && !isAlreadyThere) }

    private var detail: String {
        if let label = job.status.label { return label }
        guard let format = job.format else { return String(localized: "Unknown format") }
        return isAlreadyThere
            ? String(localized: "Already \(format.displayName)") : "\(format.displayName) → \(queue.targetFormat.displayName)"
    }
}
