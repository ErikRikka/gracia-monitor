import SwiftUI
import GraciaMonitorCore

private final class GridCollapseState: ObservableObject {
    @Published var collapsedGroupIds: Set<String> = []

    func toggle(_ id: String) {
        if collapsedGroupIds.contains(id) {
            collapsedGroupIds.remove(id)
        } else {
            collapsedGroupIds.insert(id)
        }
    }
}

struct SegmentGridView: View {
    @ObservedObject var store: MonitorStore
    @StateObject private var collapseState = GridCollapseState()

    private var lang: ResolvedLanguage { store.lang }

    private let columns = [
        GridItem(.adaptive(minimum: 276, maximum: 390), spacing: 12, alignment: .top)
    ]

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                ForEach(store.groupSections) { section in
                    groupSectionView(section)
                }
            }
            .padding(16)
        }
    }

    private func groupSectionView(_ section: GroupSection) -> some View {
        let isCollapsed = collapseState.collapsedGroupIds.contains(section.id)

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Button {
                    withAnimation(Theme.motion) {
                        collapseState.toggle(section.id)
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: isCollapsed ? "chevron.right" : "chevron.down")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(Theme.muted)
                            .frame(width: 12)

                        Text(section.name)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Theme.ink)
                            .lineLimit(1)
                    }
                }
                .buttonStyle(.plain)

                Text("\(section.items.count)")
                    .tabularMono(size: 11, weight: .medium)
                    .foregroundColor(Theme.muted)

                ChunkProgressBar(
                    done: section.doneChunks,
                    running: section.runningChunks,
                    failed: section.failedChunks,
                    queued: section.queuedChunks,
                    total: section.totalChunks,
                    height: 6
                )
                .frame(maxWidth: 160)

                Text("\(section.doneChunks)/\(section.totalChunks)")
                    .tabularMono(size: 11, weight: .semibold)
                    .foregroundColor(Theme.ink)

                Spacer()

                if section.failedChunks > 0 {
                    Text(lang == .ru ? "Ошибок: \(section.failedChunks)" : "Failed: \(section.failedChunks)")
                        .tabularMono(size: 10, weight: .bold)
                        .foregroundColor(Theme.ground)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule(style: .continuous).fill(Theme.errorRed))
                }

                if let groupURL = section.groupWebURL {
                    Button {
                        BrowserOpener.open(groupURL)
                    } label: {
                        ExternalArrowShape()
                            .stroke(Theme.muted, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                            .frame(width: 12, height: 12)
                    }
                    .buttonStyle(.plain)
                    .help(lang == .ru ? "Открыть группу в Chrome" : "Open group in Chrome")
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Theme.well)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(Theme.line, lineWidth: 1)
            )
            .contextMenu {
                if let groupURL = section.groupWebURL {
                    Button(lang == .ru ? "Открыть группу в Chrome" : "Open Group in Chrome") {
                        BrowserOpener.open(groupURL)
                    }
                }
                Divider()
                Button(lang == .ru ? "Скрыть группу" : "Hide Group") {
                    store.dismissAll(section.items)
                }
            }

            if !isCollapsed {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(section.items) { item in
                        SegmentCardView(
                            item: item,
                            note: store.note(for: item.id),
                            language: lang,
                            hideCreator: store.onlyMine,
                            stalledThresholdSeconds: store.stalledThreshold.seconds,
                            onSaveNote: { store.setNote($0, for: item.id) },
                            onDismiss: { store.dismiss(item) }
                        )
                    }
                }
            }
        }
    }
}
