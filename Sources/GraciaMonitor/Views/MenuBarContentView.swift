import SwiftUI
import GraciaMonitorCore

private final class MenuBarPopoverState: ObservableObject {
    @Published var statusFilter: EffectiveStatus? = nil
    @Published var hoveredSegmentId: String? = nil
}

struct MenuBarContentView: View {
    @ObservedObject var store: MonitorStore
    @ObservedObject var updateManager: UpdateManager
    @StateObject private var ui = MenuBarPopoverState()
    @Environment(\.openWindow) private var openWindow

    private let maxVisibleRows = 7
    private var lang: ResolvedLanguage { store.lang }

    private var matchingSegments: [SegmentItem] {
        let base: [SegmentItem]
        if let filter = ui.statusFilter {
            base = store.visibleSegments.filter {
                filter == .failed ? store.isActionableFailure($0) : $0.status == filter
            }
        } else {
            base = store.visibleSegments.filter {
                store.isActionableFailure($0) || $0.status == .inProgress || $0.status == .queued
            }
        }
        return base.sorted { lhs, rhs in
            let lRank = store.operationalRank(lhs)
            let rRank = store.operationalRank(rhs)
            if lRank != rRank { return lRank < rRank }
            return (lhs.updatedAt ?? .distantPast) > (rhs.updatedAt ?? .distantPast)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            headerRow

            if let release = updateManager.availableRelease {
                updateBanner(release)
            }

            if let credits = store.credits {
                creditsStrip(credits)
            }

            switch store.authState {
            case .authenticated:
                statusFilterBar
                segmentListPanel

            case .sessionExpired:
                authStateCard(
                    title: lang == .ru ? "Сессия истекла" : "Session expired",
                    titleColor: Theme.flagAmber,
                    buttonTitle: lang == .ru ? "Войти заново" : "Sign In Again"
                ) {
                    openMainWindow()
                    store.openLogin()
                }

            case .needsLogin:
                authStateCard(
                    title: lang == .ru ? "Нужен вход в gracia.ai" : "Sign in to gracia.ai",
                    titleColor: Theme.muted,
                    buttonTitle: lang == .ru ? "Открыть вход" : "Open Sign In"
                ) {
                    openMainWindow()
                    store.openLogin()
                }

            case .checking:
                Text(lang == .ru ? "Проверка сессии..." : "Checking session...")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 16)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Theme.panel)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(Theme.line, lineWidth: 1)
                    )
            }

            footerRow
        }
        .padding(12)
        .frame(width: 364)
        .background(Theme.rail)
        .preferredColorScheme(.dark)
    }

    private var headerRow: some View {
        HStack(spacing: 7) {
            MonitorLogoMark(size: 20, style: .monochrome)

            Text("Gracia Monitor")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundColor(Theme.ink)

            Button {
                store.onlyMine.toggle()
            } label: {
                Text(store.onlyMine
                    ? (lang == .ru ? "Мои" : "Mine")
                    : (lang == .ru ? "Все" : "All"))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(store.onlyMine ? Theme.ink : Theme.muted)
                    .padding(.horizontal, 7)
                    .frame(height: 20)
                    .background(
                        Capsule(style: .continuous)
                            .fill(store.onlyMine ? Theme.railActiveFill : Theme.panel)
                    )
                    .overlay(
                        Capsule(style: .continuous)
                            .stroke(store.onlyMine ? Theme.magentaMid : Theme.line, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .help(lang == .ru ? "Переключить фильтр: только мои / все" : "Toggle filter: only mine / all")

            Spacer(minLength: 4)

            if let updated = store.lastUpdatedAt {
                Text(DateFormatting.formatLocalTimestamp(updated))
                    .tabularMono(size: 10)
                    .foregroundColor(Theme.muted)
            }

            Button {
                Task { await store.refreshNow() }
            } label: {
                RefreshArrowShape()
                    .stroke(
                        store.isRefreshing ? Theme.dim : Theme.muted,
                        style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round)
                    )
                    .frame(width: 11, height: 11)
                    .frame(width: 24, height: 24)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(Theme.panel)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .stroke(Theme.line, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .disabled(store.isRefreshing)
            .help(lang == .ru ? "Обновить" : "Refresh")
        }
    }

    private func updateBanner(_ release: UpdateReleaseInfo) -> some View {
        HStack(spacing: 8) {
            Text(lang == .ru ? "Доступна v\(release.version)" : "v\(release.version) available")
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(Theme.ink)
            Spacer()
            Button(lang == .ru ? "Обновить" : "Update") {
                openMainWindow()
                Task { await updateManager.installUpdate(release, language: lang) }
            }
            .buttonStyle(GhostControlButtonStyle(height: 22))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Theme.railActiveFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Theme.magentaMid, lineWidth: 1)
        )
    }

    private func creditsStrip(_ credits: OrganizationCreditsDTO) -> some View {
        HStack(spacing: 8) {
            if let orgName = store.organizationName {
                Text(orgName)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(Theme.ink)
                    .lineLimit(1)

                Rectangle()
                    .fill(Theme.line)
                    .frame(width: 1, height: 12)
            }

            HStack(spacing: 4) {
                Text("Available")
                    .font(.system(size: 10))
                    .foregroundColor(Theme.muted)
                Text(DateFormatting.formatCredits(credits.creditsBalance))
                    .tabularMono(size: 11, weight: .semibold)
                    .foregroundColor(Theme.okGreen)
            }

            Spacer(minLength: 4)

            HStack(spacing: 4) {
                Text("Held")
                    .font(.system(size: 10))
                    .foregroundColor(Theme.muted)
                Text(DateFormatting.formatCredits(credits.heldCreditsBalance))
                    .tabularMono(size: 11)
                    .foregroundColor(Theme.ink)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Theme.panel)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Theme.line, lineWidth: 1)
        )
    }

    private var statusFilterBar: some View {
        HStack(spacing: 6) {
            filterPill(
                status: .inProgress,
                label: lang == .ru ? "Работа" : "Running",
                count: store.activeCount,
                color: Theme.runningBlue
            )
            filterPill(
                status: .failed,
                label: lang == .ru ? "Ошибки" : "Failed",
                count: store.failedCount,
                color: Theme.errorRed
            )
            filterPill(
                status: .queued,
                label: lang == .ru ? "Очередь" : "Queued",
                count: store.queuedCount,
                color: Theme.muted
            )
        }
    }

    private func filterPill(status: EffectiveStatus, label: String, count: Int, color: Color) -> some View {
        let isSelected = ui.statusFilter == status
        return Button {
            ui.statusFilter = isSelected ? nil : status
        } label: {
            HStack(spacing: 5) {
                Circle()
                    .fill(count > 0 || isSelected ? color : Theme.dim.opacity(0.6))
                    .frame(width: 5, height: 5)

                Text(label)
                    .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium))
                    .foregroundColor(isSelected ? Theme.ink : Theme.muted)
                    .lineLimit(1)

                Spacer(minLength: 2)

                Text("\(count)")
                    .tabularMono(size: 10.5, weight: .semibold)
                    .foregroundColor(count > 0 ? color : Theme.dim)
            }
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity)
            .frame(height: 26)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(isSelected ? Theme.raised : Theme.panel)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .stroke(isSelected ? Theme.magentaMid : Theme.line, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var segmentListPanel: some View {
        let matching = matchingSegments
        let visible = Array(matching.prefix(maxVisibleRows))
        let overflowCount = max(0, matching.count - maxVisibleRows)

        return VStack(spacing: 0) {
            if visible.isEmpty {
                Text(emptyStateText)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 16)
            } else {
                ForEach(Array(visible.enumerated()), id: \.element.id) { index, item in
                    segmentRow(item)
                    if index < visible.count - 1 {
                        Rectangle().fill(Theme.line).frame(height: 1)
                    }
                }

                if overflowCount > 0 {
                    Rectangle().fill(Theme.line).frame(height: 1)
                    Button {
                        store.selectedStatus = ui.statusFilter
                        openMainWindow()
                    } label: {
                        HStack(spacing: 5) {
                            Spacer()
                            Text(lang == .ru
                                ? "Ещё \(overflowCount) в основном окне"
                                : "+\(overflowCount) more in main window")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundColor(Theme.muted)
                            ExternalArrowShape()
                                .stroke(Theme.muted, style: StrokeStyle(lineWidth: 1.2, lineCap: .round, lineJoin: .round))
                                .frame(width: 9, height: 9)
                            Spacer()
                        }
                        .padding(.vertical, 7)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Theme.panel)
        )
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Theme.line, lineWidth: 1)
        )
    }

    private var emptyStateText: String {
        switch (ui.statusFilter, lang) {
        case (.failed, .ru): return "Ошибок нет"
        case (.failed, .en): return "No failed runs"
        case (.inProgress, .ru): return "Активных запусков нет"
        case (.inProgress, .en): return "No running segments"
        case (.queued, .ru): return "Очередь пуста"
        case (.queued, .en): return "Queue is empty"
        case (_, .ru): return "Активных запусков нет"
        case (_, .en): return "No active runs"
        }
    }

    private func segmentRow(_ item: SegmentItem) -> some View {
        let isHovered = ui.hoveredSegmentId == item.id

        return HStack(spacing: 7) {
            StatusGlyphView(status: item.status, size: 10)

            VStack(alignment: .leading, spacing: 1) {
                Text(item.shortDatasetName)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(Theme.ink)
                    .lineLimit(1)
                    .truncationMode(.middle)

                if item.status == .inProgress && item.chunks.failedChunks > 0 {
                    Text(lang == .ru
                        ? "\(item.chunks.failedChunks) с ошибкой"
                        : "\(item.chunks.failedChunks) failed")
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundColor(Theme.flagAmber)
                } else if item.status == .failed {
                    Text(item.rangeFormatted)
                        .tabularMono(size: 9.5)
                        .foregroundColor(Theme.dim)
                }
            }

            Spacer(minLength: 4)

            HStack(spacing: 6) {
                ChunkSparkBar(item: item, width: 46, height: 6, language: lang)

                rowMetric(item)
                    .frame(width: 36, alignment: .trailing)

                if isHovered {
                    Button {
                        store.dismiss(item)
                    } label: {
                        CrossShape()
                            .stroke(Theme.muted, style: StrokeStyle(lineWidth: 1.25, lineCap: .round))
                            .frame(width: 7.5, height: 7.5)
                            .frame(width: 18, height: 18)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(lang == .ru ? "Скрыть сегмент" : "Hide segment")

                    ExternalArrowShape()
                        .stroke(Theme.muted, style: StrokeStyle(lineWidth: 1.2, lineCap: .round, lineJoin: .round))
                        .frame(width: 9, height: 9)
                } else {
                    Color.clear.frame(width: 9, height: 9)
                }
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6.5)
        .background(isHovered ? Theme.raised : Color.clear)
        .contentShape(Rectangle())
        .onHover { hovering in
            if hovering {
                ui.hoveredSegmentId = item.id
            } else if ui.hoveredSegmentId == item.id {
                ui.hoveredSegmentId = nil
            }
        }
        .onTapGesture {
            BrowserOpener.open(item.webURL)
        }
    }

    @ViewBuilder
    private func rowMetric(_ item: SegmentItem) -> some View {
        if item.chunks.isParallelized {
            Text(item.chunks.progressText)
                .tabularMono(size: 10.5, weight: .semibold)
                .foregroundColor(
                    item.chunks.failedChunks > 0 && item.status == .inProgress
                        ? Theme.flagAmber
                        : Theme.ink
                )
        } else if let fraction = item.frameProgressFraction, item.status == .inProgress {
            Text("\(Int((fraction * 100).rounded()))%")
                .tabularMono(size: 10.5, weight: .semibold)
                .foregroundColor(Theme.runningBlue)
        } else if let updated = item.updatedAt {
            Text(DateFormatting.formatLocalShort(updated, language: lang))
                .tabularMono(size: 10)
                .foregroundColor(Theme.muted)
                .lineLimit(1)
        } else {
            Text("—")
                .tabularMono(size: 10)
                .foregroundColor(Theme.dim)
        }
    }

    private func authStateCard(
        title: String,
        titleColor: Color,
        buttonTitle: String,
        action: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(titleColor)

            Button(buttonTitle, action: action)
                .buttonStyle(BalancedPrimaryButtonStyle(height: 28))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Theme.panel)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Theme.line, lineWidth: 1)
        )
    }

    private var footerRow: some View {
        HStack(spacing: 8) {
            Button(lang == .ru ? "Открыть окно" : "Open Window") {
                openMainWindow()
            }
            .buttonStyle(BalancedPrimaryButtonStyle(height: 28))

            Spacer()

            Button(lang == .ru ? "Выход" : "Quit") {
                NSApplication.shared.terminate(nil)
            }
            .buttonStyle(.plain)
            .font(.system(size: 11))
            .foregroundColor(Theme.muted)
        }
    }

    private func openMainWindow() {
        NSApplication.shared.activate(ignoringOtherApps: true)
        openWindow(id: "main")
    }
}

private struct BalancedPrimaryButtonStyle: ButtonStyle {
    var height: CGFloat = 28

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11.5, weight: .semibold))
            .foregroundColor(.white)
            .padding(.horizontal, 14)
            .frame(height: height)
            .background(
                Capsule(style: .continuous)
                    .fill(Theme.magentaGradient)
                    .brightness(configuration.isPressed ? -0.06 : 0)
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .animation(Theme.motion, value: configuration.isPressed)
    }
}
