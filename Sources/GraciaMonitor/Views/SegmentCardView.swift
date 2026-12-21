import SwiftUI
import GraciaMonitorCore

struct ChunkProgressBar: View {
    let done: Int
    let running: Int
    let failed: Int
    let queued: Int
    let total: Int
    let height: CGFloat

    init(done: Int, running: Int, failed: Int, queued: Int, total: Int, height: CGFloat = 5) {
        self.done = done
        self.running = running
        self.failed = failed
        self.queued = queued
        self.total = max(total, done + running + failed + queued)
        self.height = height
    }

    var body: some View {
        GeometryReader { geo in
            let safeTotal = max(CGFloat(total), 1)
            let width = geo.size.width

            HStack(spacing: 1) {
                if done > 0 {
                    Rectangle()
                        .fill(Theme.statusDone)
                        .frame(width: max(2, width * CGFloat(done) / safeTotal))
                }
                if running > 0 {
                    Rectangle()
                        .fill(Theme.statusRunning)
                        .frame(width: max(2, width * CGFloat(running) / safeTotal))
                }
                if failed > 0 {
                    Rectangle()
                        .fill(Theme.statusFailed)
                        .frame(width: max(2, width * CGFloat(failed) / safeTotal))
                }
                if queued > 0 {
                    Rectangle()
                        .fill(Theme.statusQueued.opacity(0.45))
                        .frame(maxWidth: .infinity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(Theme.border.opacity(0.5))
            .clipShape(Capsule())
        }
        .frame(height: height)
    }
}

private final class CardUIState: ObservableObject {
    @Published var isHovered = false
    @Published var isEditingNote = false
}

struct SegmentCardView: View {
    let item: SegmentItem
    let note: String
    let language: ResolvedLanguage
    let onSaveNote: (String) -> Void

    @StateObject private var ui = CardUIState()

    private var warningText: String? {
        if !note.isEmpty { return note }
        return L10n.autoWarning(for: item, in: language)
    }

    private var hasAmberBorder: Bool {
        warningText != nil
    }

    private var statusColor: Color {
        Theme.color(for: item.status)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 6) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 7, height: 7)

                Text(item.shortDatasetName)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Theme.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.middle)

                Spacer(minLength: 4)

                Text(item.status.title(in: language))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(statusColor)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(statusColor.opacity(0.14))
                    .clipShape(RoundedRectangle(cornerRadius: 4))
            }

            HStack(spacing: 8) {
                Text(item.rangeFormatted)
                    .tabularMono(size: 11, weight: .medium)
                    .foregroundColor(Theme.textSecondary)

                if let alignmentName = item.alignmentName, !alignmentName.isEmpty {
                    Text(alignmentName)
                        .font(.system(size: 10))
                        .foregroundColor(Theme.textMuted)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                if item.chunks.isParallelized {
                    Text(item.chunks.progressText)
                        .tabularMono(size: 11, weight: .semibold)
                        .foregroundColor(Theme.textPrimary)
                }
            }

            if item.chunks.isParallelized {
                ChunkProgressBar(
                    done: item.chunks.doneChunks,
                    running: item.chunks.runningChunks,
                    failed: item.chunks.failedChunks,
                    queued: item.chunks.queuedChunks,
                    total: item.chunks.totalChunks,
                    height: 5
                )
            } else {
                ChunkProgressBar(
                    done: item.displayChunkDone,
                    running: item.displayChunkRunning,
                    failed: item.displayChunkFailed,
                    queued: item.displayChunkQueued,
                    total: 1,
                    height: 3
                )
            }

            if !item.comment.isEmpty {
                Text(item.comment)
                    .font(.system(size: 10.5))
                    .foregroundColor(Theme.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }

            if let warningText {
                HStack(spacing: 5) {
                    Rectangle()
                        .fill(Theme.warning)
                        .frame(width: 2, height: 11)
                    Text(warningText)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(Theme.warning)
                        .lineLimit(2)
                }
                .padding(.top, 1)
            }

            HStack(spacing: 6) {
                Text(DateFormatting.formatLocalShort(item.updatedAt, language: language))
                    .tabularMono(size: 10)
                    .foregroundColor(Theme.textMuted)

                Text(item.creatorUsername)
                    .font(.system(size: 10))
                    .foregroundColor(Theme.textMuted)
                    .lineLimit(1)

                Spacer()

                if item.hasMint {
                    Text("MINT")
                        .tabularMono(size: 9, weight: .semibold)
                        .foregroundColor(Theme.statusDone)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(Theme.statusDone.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 3))
                }

                Button {
                    ui.isEditingNote = true
                } label: {
                    Image(systemName: note.isEmpty ? "note.text" : "note.text.badge.plus")
                        .font(.system(size: 10))
                        .foregroundColor(note.isEmpty ? Theme.textMuted : Theme.warning)
                }
                .buttonStyle(.borderless)
                .help(note.isEmpty
                    ? (language == .ru ? "Добавить заметку" : "Add note")
                    : (language == .ru ? "Изменить заметку" : "Edit note"))
                .popover(isPresented: $ui.isEditingNote, arrowEdge: .bottom) {
                    NoteEditorPopover(
                        title: item.shortDatasetName,
                        initialNote: note,
                        language: language,
                        onSave: { newText in
                            onSaveNote(newText)
                            ui.isEditingNote = false
                        },
                        onCancel: {
                            ui.isEditingNote = false
                        }
                    )
                }
            }
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ui.isHovered ? Theme.cardHover : Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(
                    hasAmberBorder
                        ? Theme.warning.opacity(ui.isHovered ? 0.9 : 0.65)
                        : (ui.isHovered ? Theme.borderStrong : Theme.border),
                    lineWidth: 1
                )
        )
        .help("\(item.datasetName)\n\(language == .ru ? "Группа" : "Group"): \(item.groupName)\nAPI: \(item.rawStatus)")
        .onHover { hovering in
            ui.isHovered = hovering
        }
        .contentShape(RoundedRectangle(cornerRadius: 8))
        .onTapGesture {
            BrowserOpener.open(item.webURL)
        }
        .contextMenu {
            Button(language == .ru ? "Открыть сегмент в Chrome" : "Open Segment in Chrome") {
                BrowserOpener.open(item.webURL)
            }
            if let datasetURL = item.datasetWebURL {
                Button(language == .ru ? "Открыть датасет в Chrome" : "Open Dataset in Chrome") {
                    BrowserOpener.open(datasetURL)
                }
            }
            if let alignmentURL = item.alignmentWebURL {
                Button(language == .ru ? "Открыть элайнмент в Chrome" : "Open Alignment in Chrome") {
                    BrowserOpener.open(alignmentURL)
                }
            }
            if let groupURL = item.groupWebURL {
                Button(language == .ru ? "Открыть группу в Chrome" : "Open Group in Chrome") {
                    BrowserOpener.open(groupURL)
                }
            }
            Divider()
            Button(note.isEmpty
                ? (language == .ru ? "Добавить заметку..." : "Add Note...")
                : (language == .ru ? "Изменить заметку..." : "Edit Note...")) {
                ui.isEditingNote = true
            }
            Button(language == .ru ? "Скопировать ID сегмента" : "Copy Segment ID") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(item.id, forType: .string)
            }
        }
    }
}
