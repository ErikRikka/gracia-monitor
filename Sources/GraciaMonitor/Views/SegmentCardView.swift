import SwiftUI
import GraciaMonitorCore

struct ChunkProgressBar: View {
    let done: Int
    let running: Int
    let failed: Int
    let queued: Int
    let total: Int
    let height: CGFloat

    init(done: Int, running: Int, failed: Int, queued: Int, total: Int, height: CGFloat = 6) {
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

            HStack(spacing: 1.5) {
                if done > 0 {
                    Rectangle()
                        .fill(Theme.okGreen)
                        .frame(width: max(3, width * CGFloat(done) / safeTotal))
                }
                if running > 0 {
                    Rectangle()
                        .fill(Theme.runningBlue)
                        .frame(width: max(3, width * CGFloat(running) / safeTotal))
                }
                if failed > 0 {
                    Rectangle()
                        .fill(Theme.errorRed)
                        .frame(width: max(3, width * CGFloat(failed) / safeTotal))
                }
                if queued > 0 {
                    Rectangle()
                        .fill(Theme.lineStrong.opacity(0.65))
                        .frame(maxWidth: .infinity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(Color(hex: 0x2A2A32))
            .clipShape(Capsule(style: .continuous))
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
    var hideCreator: Bool = false
    var stalledThresholdSeconds: TimeInterval = 45 * 60
    let onSaveNote: (String) -> Void
    var onDismiss: (() -> Void)? = nil

    @StateObject private var ui = CardUIState()

    private var warningText: String? {
        if !note.isEmpty { return note }
        return L10n.autoWarning(for: item, in: language, stalledThresholdSeconds: stalledThresholdSeconds)
    }

    private var hasAmberBorder: Bool {
        warningText != nil
    }

    private var statusColor: Color {
        Theme.color(for: item.status)
    }

    var body: some View {
        // Double-Bezel: recessed outer shell (#111114, 12px) + concentric inner core (#1a1a1d -> #212126, 9px)
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .center, spacing: 7) {
                StatusGlyphView(status: item.status, size: 12)

                Text(item.shortDatasetName)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Theme.ink)
                    .lineLimit(1)
                    .truncationMode(.middle)

                Spacer(minLength: 4)

                Text(item.status.title(in: language))
                    .tabularMono(size: 9.5, weight: .semibold)
                    .foregroundColor(statusColor)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(statusColor.opacity(0.14))
                    )
            }

            HStack(spacing: 8) {
                Text(item.rangeFormatted)
                    .tabularMono(size: 11, weight: .medium)
                    .foregroundColor(Theme.ink)

                if let alignmentName = item.alignmentName, !alignmentName.isEmpty {
                    Text(alignmentName)
                        .tabularMono(size: 10)
                        .foregroundColor(Theme.muted)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                if item.chunks.isParallelized {
                    Text(item.chunks.progressText)
                        .tabularMono(size: 11, weight: .semibold)
                        .foregroundColor(Theme.ink)
                }
            }

            if item.chunks.isParallelized {
                ChunkSparkBar(item: item, width: 220, height: 6)
            } else if let fraction = item.frameProgressFraction, item.status == .inProgress {
                HStack(spacing: 8) {
                    ChunkSparkBar(item: item, width: 170, height: 5)
                    Text("\(Int((fraction * 100).rounded()))%")
                        .tabularMono(size: 10, weight: .medium)
                        .foregroundColor(Theme.muted)
                }
            } else {
                ChunkProgressBar(
                    done: item.displayChunkDone,
                    running: item.displayChunkRunning,
                    failed: item.displayChunkFailed,
                    queued: item.displayChunkQueued,
                    total: 1,
                    height: 4
                )
            }

            if !item.comment.isEmpty {
                Text(item.comment)
                    .font(.system(size: 10.5))
                    .foregroundColor(Theme.muted)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }

            if let warningText {
                Text(warningText)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(Theme.flagAmber)
                    .lineLimit(1)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(Theme.flagAmber.opacity(0.14))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .stroke(Theme.flagAmber.opacity(0.45), lineWidth: 1)
                    )
            }

            HStack(spacing: 6) {
                Text(DateFormatting.formatLocalShort(item.updatedAt, language: language))
                    .tabularMono(size: 10)
                    .foregroundColor(Theme.muted)

                if !hideCreator {
                    Text(item.creatorUsername)
                        .tabularMono(size: 10)
                        .foregroundColor(Theme.dim)
                        .lineLimit(1)
                }

                Spacer()

                if item.hasMint {
                    Text("MINT")
                        .tabularMono(size: 9, weight: .medium)
                        .foregroundColor(Theme.okGreen)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .background(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(Theme.okGreen.opacity(0.14))
                        )
                }

                if ui.isHovered, let onDismiss {
                    Button {
                        onDismiss()
                    } label: {
                        CrossShape()
                            .stroke(Theme.muted, style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
                            .frame(width: 8, height: 8)
                            .frame(width: 18, height: 18)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(language == .ru ? "Скрыть сегмент" : "Hide segment")
                }

                if ui.isHovered || !note.isEmpty {
                    Button {
                        ui.isEditingNote = true
                    } label: {
                        Image(systemName: note.isEmpty ? "note.text" : "note.text.badge.plus")
                            .font(.system(size: 10.5))
                            .foregroundColor(note.isEmpty ? Theme.muted : Theme.flagAmber)
                            .frame(width: 20, height: 20)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .contentShape(Rectangle())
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
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(ui.isHovered ? Theme.raised : Theme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [Color.white.opacity(ui.isHovered ? 0.08 : 0.04), Color.clear],
                        startPoint: .top,
                        endPoint: .center
                    ),
                    lineWidth: 1
                )
        )
        .padding(3)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Theme.well)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(
                    hasAmberBorder
                        ? Theme.flagAmber.opacity(ui.isHovered ? 1.0 : 0.78)
                        : (ui.isHovered ? Theme.lineStrong : Theme.line),
                    lineWidth: hasAmberBorder ? 1.5 : 1
                )
        )
        .animation(Theme.motion, value: ui.isHovered)
        .help("\(item.datasetName)\n\(language == .ru ? "Группа" : "Group"): \(item.groupName)\nAPI: \(item.rawStatus)")
        .onHover { hovering in
            ui.isHovered = hovering
        }
        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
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
            if let onDismiss {
                Divider()
                Button(language == .ru ? "Скрыть сегмент" : "Hide Segment") {
                    onDismiss()
                }
            }
        }
    }
}
