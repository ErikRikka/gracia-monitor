import SwiftUI
import GraciaMonitorCore

private final class GroupSelectorState: ObservableObject {
    @Published var isOpen = false
    @Published var query = ""
    @Published var isHovered = false
}

struct GroupSelectorButton: View {
    @ObservedObject var store: MonitorStore
    var maxWidth: CGFloat = 200
    @StateObject private var ui = GroupSelectorState()

    private var lang: ResolvedLanguage { store.lang }

    private var selectedTitle: String {
        if store.selectedGroupId == "all" {
            return lang == .ru ? "Все группы" : "All Groups"
        }
        return store.availableGroups.first(where: { $0.id == store.selectedGroupId })?.name
            ?? (lang == .ru ? "Все группы" : "All Groups")
    }

    private func counts(for groupId: String) -> (running: Int, failed: Int) {
        var running = 0
        var failed = 0
        for item in store.segments where item.groupId == groupId {
            if item.status == .inProgress { running += 1 }
            if item.status == .failed { failed += 1 }
        }
        return (running, failed)
    }

    private var filteredActiveGroups: [DatasetGroupFilterOptionDTO] {
        let q = ui.query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return store.activeAvailableGroups.filter {
            q.isEmpty || $0.name.lowercased().contains(q)
        }
    }

    private var filteredOtherGroups: [DatasetGroupFilterOptionDTO] {
        let q = ui.query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return store.otherAvailableGroups.filter {
            q.isEmpty || $0.name.lowercased().contains(q)
        }
    }

    var body: some View {
        Button {
            ui.isOpen.toggle()
        } label: {
            HStack(spacing: 8) {
                Text(selectedTitle)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(Theme.ink)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 4)
                ChevronDownShape()
                    .stroke(Theme.muted, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                    .frame(width: 9, height: 9)
            }
            .padding(.horizontal, 10)
            .frame(maxWidth: maxWidth)
            .frame(height: 30)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(ui.isHovered || ui.isOpen ? Theme.raised : Theme.well)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(ui.isOpen ? Color(hex: 0x8E215E) : (ui.isHovered ? Theme.lineStrong : Theme.line), lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .onHover { ui.isHovered = $0 }
        .popover(isPresented: $ui.isOpen, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 10.5))
                        .foregroundColor(Theme.muted)
                    TextField(lang == .ru ? "Фильтр групп..." : "Filter groups...", text: $ui.query)
                        .textFieldStyle(.plain)
                        .font(FontLoader.mono(size: 11))
                        .foregroundColor(Theme.ink)
                    if !ui.query.isEmpty {
                        Button {
                            ui.query = ""
                        } label: {
                            CrossShape()
                                .stroke(Theme.muted, style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
                                .frame(width: 8, height: 8)
                                .frame(width: 20, height: 20)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .contentShape(Rectangle())
                    }
                }
                .padding(.horizontal, 9)
                .frame(height: 28)
                .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Theme.well))
                .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).stroke(Theme.line, lineWidth: 1))

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        if ui.query.isEmpty {
                            groupOptionRow(
                                id: "all",
                                title: lang == .ru ? "Все группы" : "All Groups",
                                running: store.activeCount,
                                failed: store.failedCount
                            )
                        }

                        if !filteredActiveGroups.isEmpty {
                            Text(lang == .ru ? "НЕДАВНИЕ" : "RECENT")
                                .tabularMono(size: 9, weight: .semibold)
                                .foregroundColor(Theme.dim)
                                .padding(.horizontal, 8)
                                .padding(.top, 6)
                                .padding(.bottom, 2)

                            ForEach(filteredActiveGroups) { group in
                                let c = counts(for: group.id)
                                groupOptionRow(id: group.id, title: group.name, running: c.running, failed: c.failed)
                            }
                        }

                        if !filteredOtherGroups.isEmpty {
                            Text(lang == .ru ? "ВСЕ ГРУППЫ" : "ALL GROUPS")
                                .tabularMono(size: 9, weight: .semibold)
                                .foregroundColor(Theme.dim)
                                .padding(.horizontal, 8)
                                .padding(.top, 8)
                                .padding(.bottom, 2)

                            ForEach(filteredOtherGroups) { group in
                                groupOptionRow(id: group.id, title: group.name, running: 0, failed: 0)
                            }
                        }
                    }
                }
                .frame(maxHeight: 280)
            }
            .padding(10)
            .frame(width: 280)
            .background(Theme.panel)
        }
    }

    private func groupOptionRow(id: String, title: String, running: Int, failed: Int) -> some View {
        let isSelected = store.selectedGroupId == id
        return Button {
            store.selectedGroupId = id
            ui.query = ""
            ui.isOpen = false
        } label: {
            HStack(spacing: 7) {
                if isSelected {
                    CheckmarkShape()
                        .stroke(Theme.magenta, style: StrokeStyle(lineWidth: 1.7, lineCap: .round, lineJoin: .round))
                        .frame(width: 10, height: 10)
                } else {
                    Color.clear.frame(width: 10, height: 10)
                }

                Text(title)
                    .font(.system(size: 11, weight: isSelected ? .semibold : .regular))
                    .foregroundColor(isSelected ? Theme.ink : Theme.muted)
                    .lineLimit(1)
                    .truncationMode(.tail)

                Spacer(minLength: 4)

                if running > 0 {
                    Text("\(running)")
                        .tabularMono(size: 9.5, weight: .semibold)
                        .foregroundColor(Theme.runningBlue)
                }
                if failed > 0 {
                    Text("\(failed)")
                        .tabularMono(size: 9.5, weight: .semibold)
                        .foregroundColor(Theme.errorRed)
                }
            }
            .padding(.horizontal, 8)
            .frame(height: 26)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(isSelected ? Color(hex: 0x28101E) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
