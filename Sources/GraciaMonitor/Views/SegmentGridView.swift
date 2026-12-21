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
        GridItem(.adaptive(minimum: 270, maximum: 380), spacing: 10, alignment: .top)
    ]

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                switch store.viewMode {
                case .byGroup:
                    let sections = store.groupSections
                    if sections.isEmpty {
                        emptyState
                    } else {
                        ForEach(sections) { section in
                            groupSectionView(section)
                        }
                    }
                case .byStatus:
                    let sections = store.statusSections
                    if sections.isEmpty {
                        emptyState
                    } else {
                        ForEach(sections) { section in
                            statusSectionView(section)
                        }
                    }
                case .datasets:
                    GroupDatasetsView(store: store)
                }
            }
            .padding(16)
        }
    }

    private func groupSectionView(_ section: GroupSection) -> some View {
        let isCollapsed = collapseState.collapsedGroupIds.contains(section.id)

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Button {
                    collapseState.toggle(section.id)
                } label: {
                    Image(systemName: isCollapsed ? "chevron.right" : "chevron.down")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(Theme.textMuted)
                        .frame(width: 12)
                }
                .buttonStyle(.borderless)

                Text(section.name)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.textPrimary)
                    .lineLimit(1)

                Text("\(section.items.count)")
                    .tabularMono(size: 11)
                    .foregroundColor(Theme.textMuted)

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
                    .tabularMono(size: 11, weight: .medium)
                    .foregroundColor(Theme.textSecondary)

                Spacer()

                if section.failedChunks > 0 {
                    Text(lang == .ru ? "Ошибок: \(section.failedChunks)" : "Failed: \(section.failedChunks)")
                        .tabularMono(size: 10, weight: .medium)
                        .foregroundColor(Theme.statusFailed)
                }

                if let groupURL = section.groupWebURL {
                    Button {
                        BrowserOpener.open(groupURL)
                    } label: {
                        Image(systemName: "arrow.up.right.square")
                            .font(.system(size: 11))
                            .foregroundColor(Theme.textMuted)
                    }
                    .buttonStyle(.borderless)
                    .help(lang == .ru ? "Открыть группу в Chrome" : "Open group in Chrome")
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(Theme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 7))
            .overlay(
                RoundedRectangle(cornerRadius: 7)
                    .stroke(Theme.border, lineWidth: 1)
            )

            if !isCollapsed {
                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(section.items) { item in
                        SegmentCardView(
                            item: item,
                            note: store.note(for: item.id),
                            language: lang,
                            onSaveNote: { store.setNote($0, for: item.id) }
                        )
                    }
                }
            }
        }
    }

    private func statusSectionView(_ section: StatusSection) -> some View {
        let color = Theme.color(for: section.status)

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Circle()
                    .fill(color)
                    .frame(width: 8, height: 8)

                Text(section.status.title(in: lang))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.textPrimary)

                Text("\(section.items.count)")
                    .tabularMono(size: 11, weight: .medium)
                    .foregroundColor(color)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(color.opacity(0.14))
                    .clipShape(RoundedRectangle(cornerRadius: 4))

                Spacer()
            }
            .padding(.horizontal, 4)

            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(section.items) { item in
                    SegmentCardView(
                        item: item,
                        note: store.note(for: item.id),
                        language: lang,
                        onSaveNote: { store.setNote($0, for: item.id) }
                    )
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Text(lang == .ru ? "Нет сегментов по текущим фильтрам" : "No segments match the current filters")
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(Theme.textSecondary)
            Text(lang == .ru
                ? "Попробуйте сбросить поиск, выбрать другую группу или отключить «Только мои»."
                : "Try clearing the search, picking another group, or turning off \"Only mine\".")
                .font(.system(size: 11))
                .foregroundColor(Theme.textMuted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 64)
    }
}
