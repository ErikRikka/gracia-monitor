import SwiftUI
import GraciaMonitorCore

struct ChunkSparkBar: View {
    let item: SegmentItem
    var width: CGFloat = 104
    var height: CGFloat = 8
    var language: ResolvedLanguage = .en

    var body: some View {
        Group {
            if item.chunks.isParallelized && !item.chunks.effectiveChunks.isEmpty && item.chunks.totalChunks <= 20 {
                discreteBlocks
            } else if item.chunks.isParallelized {
                continuousSegmented
            } else if let fraction = item.frameProgressFraction, item.status == .inProgress {
                singleFrameBar(fraction: fraction)
            } else {
                singleStatusBar
            }
        }
        .frame(width: width, height: height)
        .help(chunkTooltipText)
    }

    private var chunkTooltipText: String {
        guard item.chunks.isParallelized, !item.chunks.effectiveChunks.isEmpty else {
            if let fraction = item.frameProgressFraction, item.status == .inProgress {
                return "\(item.rangeFormatted) · \(Int((fraction * 100).rounded()))%"
            }
            return item.status.title(in: language)
        }
        let lines = item.chunks.effectiveChunks.prefix(24).map { chunk in
            let range = DateFormatting.formatFrameRange(
                start: chunk.rangeStart,
                end: chunk.rangeEnd,
                stride: chunk.rangeStride
            )
            let status = SegmentItem.deriveEffectiveStatus(rawStatus: chunk.status, runningChunks: 0).title(in: language)
            let attempt = (chunk.attemptNumber ?? 1) > 1 ? " (try \(chunk.attemptNumber ?? 1))" : ""
            return "\(range): \(status)\(attempt)"
        }
        return lines.joined(separator: "\n")
    }

    private var discreteBlocks: some View {
        let chunks = item.chunks.effectiveChunks
        let missing = max(0, item.chunks.totalChunks - chunks.count)

        return HStack(spacing: 2) {
            ForEach(chunks) { chunk in
                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .fill(chunkColor(for: chunk.status))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            if missing > 0 {
                ForEach(0..<missing, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                        .fill(Color(hex: 0x2C2C34))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
    }

    private var continuousSegmented: some View {
        ChunkProgressBar(
            done: item.chunks.doneChunks,
            running: item.chunks.runningChunks,
            failed: item.chunks.failedChunks,
            queued: item.chunks.queuedChunks,
            total: item.chunks.totalChunks,
            height: height
        )
    }

    private func singleFrameBar(fraction: Double) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(Color(hex: 0x2A2A32))
                Capsule(style: .continuous)
                    .fill(Theme.runningBlue)
                    .frame(width: max(5.5, geo.size.width * CGFloat(fraction)))
            }
        }
    }

    private var singleStatusBar: some View {
        Capsule(style: .continuous)
            .fill(singleBarColor)
    }

    private var singleBarColor: Color {
        switch item.status {
        case .successful: return Theme.okGreen
        case .inProgress: return Theme.runningBlue.opacity(0.75)
        case .failed: return Theme.errorRed
        case .queued: return Theme.lineStrong.opacity(0.55)
        case .cancelled: return Theme.dim.opacity(0.4)
        }
    }

    private func chunkColor(for rawStatus: String) -> Color {
        switch rawStatus.uppercased() {
        case "SUCCESSFUL": return Theme.okGreen
        case "IN_PROGRESS": return Theme.runningBlue
        case "FAILED", "DELETING_FAILED": return Theme.errorRed
        default: return Color(hex: 0x2C2C34)
        }
    }
}

private final class RowUIState: ObservableObject {
    @Published var isHovered = false
    @Published var isEditingNote = false
}

struct SegmentTableView: View {
    let sections: [GroupSection]
    let notes: [String: String]
    let language: ResolvedLanguage
    let showGroupHeaders: Bool
    var stalledThresholdSeconds: TimeInterval = 45 * 60
    var collapsedGroupIds: Set<String> = []
    var onToggleGroupCollapse: ((String) -> Void)? = nil
    let onSaveNote: (String, String) -> Void
    var onDismiss: ((SegmentItem) -> Void)? = nil
    var onDismissGroup: ((GroupSection) -> Void)? = nil

    var body: some View {
        VStack(spacing: 0) {
            columnHeader
            Rectangle().fill(Theme.line).frame(height: 1)

            ScrollView {
                LazyVStack(spacing: 0) {
                    if showGroupHeaders {
                        ForEach(sections) { section in
                            groupHeaderRow(section)
                            if !collapsedGroupIds.contains(section.id) {
                                ForEach(Array(section.items.enumerated()), id: \.element.id) { index, item in
                                    SegmentTableRowView(
                                        item: item,
                                        note: notes[item.id] ?? "",
                                        language: language,
                                        isAlternate: index.isMultiple(of: 2) == false,
                                        stalledThresholdSeconds: stalledThresholdSeconds,
                                        onSaveNote: { onSaveNote($0, item.id) },
                                        onDismiss: onDismiss.map { handler in { handler(item) } }
                                    )
                                }
                            }
                        }
                    } else {
                        let flatItems = sections.flatMap(\.items)
                        ForEach(Array(flatItems.enumerated()), id: \.element.id) { index, item in
                            SegmentTableRowView(
                                item: item,
                                note: notes[item.id] ?? "",
                                language: language,
                                isAlternate: index.isMultiple(of: 2) == false,
                                stalledThresholdSeconds: stalledThresholdSeconds,
                                onSaveNote: { onSaveNote($0, item.id) },
                                onDismiss: onDismiss.map { handler in { handler(item) } }
                            )
                        }
                    }
                }
            }
        }
    }

    private var columnHeader: some View {
        HStack(spacing: 12) {
            Text(language == .ru ? "СТАТУС" : "STATUS")
                .frame(width: 84, alignment: .leading)
            Text(language == .ru ? "ДАТАСЕТ" : "DATASET")
                .frame(minWidth: 205, maxWidth: 300, alignment: .leading)
            Text(language == .ru ? "ДИАПАЗОН" : "RANGE")
                .frame(width: 94, alignment: .leading)
            Text(language == .ru ? "ЭЛАЙН" : "ALIGNMENT")
                .frame(width: 108, alignment: .leading)
            Text(language == .ru ? "ПРОГРЕСС" : "PROGRESS")
                .frame(width: 152, alignment: .leading)
            Text(language == .ru ? "КОММЕНТАРИЙ" : "COMMENT")
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(language == .ru ? "ОБНОВЛЁН" : "UPDATED")
                .frame(width: 126, alignment: .trailing)
        }
        .tabularMono(size: 9.5, weight: .medium)
        .foregroundColor(Theme.muted)
        .padding(.horizontal, 16)
        .frame(height: 30)
        .background(Theme.panel)
    }

    private func groupHeaderRow(_ section: GroupSection) -> some View {
        let isCollapsed = collapsedGroupIds.contains(section.id)

        return HStack(spacing: 10) {
            Button {
                withAnimation(Theme.motion) {
                    onToggleGroupCollapse?(section.id)
                }
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: isCollapsed ? "chevron.right" : "chevron.down")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundColor(Theme.muted)
                        .frame(width: 10)

                    Text(section.name)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(Theme.ink)
                        .lineLimit(1)
                }
                .padding(.vertical, 5)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .contentShape(Rectangle())

            Text("\(section.doneChunks)/\(section.totalChunks) \(language == .ru ? "чанков" : "chunks")")
                .tabularMono(size: 10)
                .foregroundColor(Theme.muted)

            ChunkProgressBar(
                done: section.doneChunks,
                running: section.runningChunks,
                failed: section.failedChunks,
                queued: section.queuedChunks,
                total: section.totalChunks,
                height: 5
            )
            .frame(width: 96)

            let groupRunningCount = section.items.filter { $0.status == .inProgress }.count
            let groupFailedCount = section.items.filter { $0.status == .failed }.count

            if groupRunningCount > 0 {
                Text(language == .ru ? "\(groupRunningCount) в работе" : "\(groupRunningCount) running")
                    .tabularMono(size: 9.5, weight: .medium)
                    .foregroundColor(Theme.runningBlue)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1.5)
                    .background(Capsule(style: .continuous).fill(Theme.runningBlue.opacity(0.14)))
            }

            if groupFailedCount > 0 {
                Text(language == .ru ? "\(groupFailedCount) ошиб." : "\(groupFailedCount) failed")
                    .tabularMono(size: 9.5, weight: .medium)
                    .foregroundColor(Theme.errorRed)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1.5)
                    .background(Capsule(style: .continuous).fill(Theme.errorRed.opacity(0.14)))
            }

            Spacer()

            if let groupURL = section.groupWebURL {
                Button {
                    BrowserOpener.open(groupURL)
                } label: {
                    ExternalArrowShape()
                        .stroke(Theme.muted, style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
                        .frame(width: 10, height: 10)
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .contentShape(Rectangle())
                .help(language == .ru ? "Открыть группу в Chrome" : "Open group in Chrome")
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 30)
        .background(Theme.well)
        .overlay(
            Rectangle()
                .fill(Theme.line)
                .frame(height: 1),
            alignment: .bottom
        )
        .contextMenu {
            if let groupURL = section.groupWebURL {
                Button(language == .ru ? "Открыть группу в Chrome" : "Open Group in Chrome") {
                    BrowserOpener.open(groupURL)
                }
            }
            if let onDismissGroup {
                Divider()
                Button(language == .ru ? "Скрыть все сегменты группы" : "Hide Group Segments") {
                    onDismissGroup(section)
                }
            }
        }
    }
}

private struct SegmentTableRowView: View {
    let item: SegmentItem
    let note: String
    let language: ResolvedLanguage
    let isAlternate: Bool
    var stalledThresholdSeconds: TimeInterval = 45 * 60
    let onSaveNote: (String) -> Void
    var onDismiss: (() -> Void)? = nil

    @StateObject private var ui = RowUIState()

    private var warningText: String? {
        if !note.isEmpty { return note }
        return L10n.autoWarning(for: item, in: language, stalledThresholdSeconds: stalledThresholdSeconds)
    }

    private var progressLabel: String {
        if item.chunks.isParallelized {
            return item.chunks.progressText
        }
        if let fraction = item.frameProgressFraction, item.status == .inProgress {
            return "\(Int((fraction * 100).rounded()))%"
        }
        return item.status == .successful ? "1/1" : "—"
    }

    private var statusColor: Color {
        Theme.color(for: item.status)
    }

    var body: some View {
        HStack(spacing: 12) {
            HStack(spacing: 6) {
                StatusGlyphView(status: item.status, size: 11)
                Text(item.status.title(in: language))
                    .font(.system(size: 11, weight: item.status == .failed ? .semibold : .medium))
                    .foregroundColor(statusColor)
                    .lineLimit(1)
            }
            .frame(width: 84, alignment: .leading)

            Text(item.shortDatasetName)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundColor(Theme.ink)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(minWidth: 205, maxWidth: 300, alignment: .leading)

            Text(item.rangeFormatted)
                .tabularMono(size: 10.5)
                .foregroundColor(Theme.ink)
                .lineLimit(1)
                .frame(width: 94, alignment: .leading)

            Text(item.alignmentName ?? "—")
                .tabularMono(size: 10.5)
                .foregroundColor(Theme.muted)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(width: 108, alignment: .leading)

            HStack(spacing: 8) {
                ChunkSparkBar(item: item, width: 96, height: 7, language: language)
                Text(progressLabel)
                    .tabularMono(size: 10, weight: .medium)
                    .foregroundColor(Theme.muted)
                    .frame(width: 48, alignment: .leading)
            }
            .frame(width: 152, alignment: .leading)

            HStack(spacing: 6) {
                if let warningText {
                    Text(warningText)
                        .font(.system(size: 10.5, weight: .medium))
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
                } else if !item.comment.isEmpty {
                    Text(item.comment)
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                        .lineLimit(1)
                        .truncationMode(.tail)
                } else {
                    Text("—")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.dim)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 8) {
                if ui.isHovered || !note.isEmpty {
                    Button {
                        ui.isEditingNote = true
                    } label: {
                        Image(systemName: note.isEmpty ? "note.text" : "note.text.badge.plus")
                            .font(.system(size: 10))
                            .foregroundColor(note.isEmpty ? Theme.muted : Theme.flagAmber)
                            .frame(width: 20, height: 20)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .contentShape(Rectangle())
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

                Text(DateFormatting.formatLocalShort(item.updatedAt, language: language))
                    .tabularMono(size: 10.5)
                    .foregroundColor(Theme.muted)
                    .lineLimit(1)

                if ui.isHovered {
                    if let onDismiss {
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

                    ExternalArrowShape()
                        .stroke(Theme.ink, style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
                        .frame(width: 10, height: 10)
                }
            }
            .frame(width: 126, alignment: .trailing)
        }
        .padding(.horizontal, 16)
        .frame(height: 36)
        .background(ui.isHovered ? Theme.raised : (isAlternate ? Color(hex: 0x17171A) : Theme.panel))
        .overlay(
            Rectangle()
                .fill(Color(hex: 0x202026))
                .frame(height: 1),
            alignment: .bottom
        )
        .help("\(item.datasetName)\n\(item.groupName)\nAPI: \(item.rawStatus)")
        .onHover { hovering in
            ui.isHovered = hovering
        }
        .contentShape(Rectangle())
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
