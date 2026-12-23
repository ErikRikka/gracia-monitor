import SwiftUI
import GraciaMonitorCore

private final class MenuBarPopoverState: ObservableObject {
    @Published var hoveredSegmentId: String? = nil
    @Published var hoveredDismissId: String? = nil
}

struct MenuBarContentView: View {
    @ObservedObject var store: MonitorStore
    @ObservedObject var updateManager: UpdateManager
    @StateObject private var ui = MenuBarPopoverState()
    @Environment(\.openWindow) private var openWindow

    private let maxVisibleRows = 7
    private var lang: ResolvedLanguage { store.lang }

    private var activeSegments: [SegmentItem] {
        store.visibleSegments
            .filter {
                store.isActionableFailure($0) || $0.status == .inProgress || $0.status == .queued
            }
            .sorted { lhs, rhs in
                let lRank = store.operationalRank(lhs)
                let rRank = store.operationalRank(rhs)
                if lRank != rRank { return lRank < rRank }
                return (lhs.updatedAt ?? .distantPast) > (rhs.updatedAt ?? .distantPast)
            }
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            VStack(alignment: .leading, spacing: 9) {
                if let release = updateManager.availableRelease {
                    updateBanner(release)
                }

                switch store.authState {
                case .authenticated:
                    telemetryHeaderRow
                    let batch = store.activeBatchChunks
                    if batch.total > 1 {
                        batchProgressBar(batch)
                    }
                    segmentListPanel(now: context.date)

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
                                .fill(Color(hex: 0x101013))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(Theme.line, lineWidth: 1)
                        )
                }
            }
            .padding(12)
            .frame(width: 388)
            .background(Theme.rail)
            .preferredColorScheme(.dark)
        }
    }

    private var telemetryHeaderRow: some View {
        let active = store.activeCount
        let queued = store.queuedCount
        let failed = store.failedCount
        let batch = store.activeBatchChunks

        let dotColor: Color = active > 0
            ? Theme.runningBlue
            : (failed > 0 ? Theme.errorRed : Theme.dim)

        return HStack(spacing: 8) {
            HStack(spacing: 6) {
                Circle()
                    .fill(dotColor)
                    .frame(width: 5.5, height: 5.5)

                statusSummaryText(active: active, queued: queued, failed: failed)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            if batch.total > 1 {
                Text("\(batch.done)/\(batch.total)")
                    .tabularMono(size: 10.5, weight: .medium)
                    .foregroundColor(Theme.muted)
            }

            scopeSegmentedTrack
        }
    }

    @ViewBuilder
    private func statusSummaryText(active: Int, queued: Int, failed: Int) -> some View {
        HStack(spacing: 0) {
            if active > 0 {
                Text(lang == .ru ? "\(active) в работе" : "\(active) running")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(Theme.ink)
                if queued > 0 {
                    Text(lang == .ru ? " · \(queued) в очереди" : " · \(queued) queued")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                }
                if failed > 0 {
                    Text(" · ")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                    Text(lang == .ru ? "\(failed) ошиб." : "\(failed) failed")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(Theme.errorRed)
                }
            } else if failed > 0 {
                Text(lang == .ru ? "\(failed) с ошибкой" : "\(failed) failed")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(Theme.errorRed)
                if queued > 0 {
                    Text(lang == .ru ? " · \(queued) в очереди" : " · \(queued) queued")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                }
            } else if queued > 0 {
                Text(lang == .ru ? "\(queued) в очереди" : "\(queued) queued")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(Theme.ink)
            } else {
                Text(lang == .ru ? "Активных нет" : "No active runs")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(Theme.muted)
            }
        }
    }

    private var scopeSegmentedTrack: some View {
        HStack(spacing: 1) {
            scopeButton(
                title: lang == .ru ? "Мои" : "Mine",
                isSelected: store.onlyMine
            ) {
                store.onlyMine = true
            }
            scopeButton(
                title: lang == .ru ? "Все" : "All",
                isSelected: !store.onlyMine
            ) {
                store.onlyMine = false
            }
        }
        .padding(2)
        .frame(height: 24)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color(hex: 0x16161B))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Theme.line, lineWidth: 1)
        )
    }

    private func scopeButton(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium))
                .foregroundColor(isSelected ? Theme.ink : Theme.muted)
                .padding(.horizontal, 7.5)
                .frame(height: 20)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(isSelected ? Color(hex: 0x28101E) : Color.clear)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(isSelected ? Color(hex: 0x7A1F52) : Color.clear, lineWidth: 1)
                )
                .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
        .buttonStyle(.plain)
        .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
    }

    private func batchProgressBar(_ batch: (done: Int, running: Int, failed: Int, total: Int)) -> some View {
        GeometryReader { geo in
            let width = max(1, geo.size.width)
            let safeTotal = CGFloat(max(1, batch.total))
            let doneFrac = min(1.0, CGFloat(batch.done) / safeTotal)
            let runFrac = min(1.0 - doneFrac, CGFloat(batch.running) / safeTotal)
            let failFrac = min(1.0 - doneFrac - runFrac, CGFloat(batch.failed) / safeTotal)

            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(Color(hex: 0x2A2A32))

                HStack(spacing: 0) {
                    if doneFrac > 0 {
                        Rectangle()
                            .fill(Theme.okGreen)
                            .frame(width: max(2, width * doneFrac))
                    }
                    if runFrac > 0 {
                        Rectangle()
                            .fill(Theme.runningBlue)
                            .frame(width: max(2, width * runFrac))
                    }
                    if failFrac > 0 {
                        Rectangle()
                            .fill(Theme.errorRed)
                            .frame(width: max(2, width * failFrac))
                    }
                }
                .clipShape(Capsule(style: .continuous))
            }
        }
        .frame(height: 4)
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
                .fill(Color(hex: 0x28101E))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Color(hex: 0x7A1F52), lineWidth: 1)
        )
    }

    private func segmentListPanel(now: Date) -> some View {
        let matching = activeSegments
        let visible = Array(matching.prefix(maxVisibleRows))
        let overflowCount = max(0, matching.count - maxVisibleRows)

        return VStack(spacing: 0) {
            if visible.isEmpty {
                Text(lang == .ru ? "Активных запусков нет" : "No active runs")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 16)
            } else {
                ForEach(Array(visible.enumerated()), id: \.element.id) { index, item in
                    segmentRow(item, now: now)
                    if index < visible.count - 1 {
                        Rectangle().fill(Color(hex: 0x1D1D23)).frame(height: 1)
                    }
                }

                if overflowCount > 0 {
                    Rectangle().fill(Color(hex: 0x1D1D23)).frame(height: 1)
                    Button {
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
                .fill(Color(hex: 0x101013))
        )
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Theme.line, lineWidth: 1)
        )
    }

    private func segmentRow(_ item: SegmentItem, now: Date) -> some View {
        let isHovered = ui.hoveredSegmentId == item.id
        let isDismissHovered = ui.hoveredDismissId == item.id

        return HStack(spacing: 9) {
            StatusGlyphView(status: item.status, size: 11)
                .frame(width: 12)

            VStack(alignment: .leading, spacing: 2.5) {
                Text(item.shortDatasetName)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(Theme.ink)
                    .lineLimit(1)
                    .truncationMode(.middle)

                rowSubline(item, now: now)
            }

            Spacer(minLength: 6)

            HStack(spacing: 7) {
                ChunkSparkBar(item: item, width: 48, height: 5.5, language: lang)

                rowMetric(item)
                    .frame(width: 36, alignment: .trailing)

                Button {
                    store.dismiss(item)
                } label: {
                    CrossShape()
                        .stroke(
                            isDismissHovered ? Theme.ink : (isHovered ? Color(hex: 0x8A8A94) : Color(hex: 0x4A4A55)),
                            style: StrokeStyle(lineWidth: 1.3, lineCap: .round)
                        )
                        .frame(width: 7.5, height: 7.5)
                        .frame(width: 20, height: 20)
                        .background(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(isDismissHovered ? Color(hex: 0x2B2B33) : Color.clear)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .onHover { hovering in
                    if hovering {
                        ui.hoveredDismissId = item.id
                    } else if ui.hoveredDismissId == item.id {
                        ui.hoveredDismissId = nil
                    }
                }
                .help(lang == .ru ? "Скрыть сегмент" : "Hide segment")
            }
        }
        .padding(.leading, 11)
        .padding(.trailing, 8)
        .padding(.vertical, 8.5)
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
    private func rowSubline(_ item: SegmentItem, now: Date) -> some View {
        HStack(spacing: 5) {
            Text(item.rangeFormatted)
                .tabularMono(size: 9.5)
                .foregroundColor(Theme.dim)

            if item.status == .inProgress {
                if item.chunks.failedChunks > 0 {
                    Text("·")
                        .font(.system(size: 9.5))
                        .foregroundColor(Theme.dim.opacity(0.75))
                    Text(lang == .ru
                        ? "\(item.chunks.failedChunks) с ошибкой"
                        : "\(item.chunks.failedChunks) failed")
                        .tabularMono(size: 9.5, weight: .medium)
                        .foregroundColor(Theme.flagAmber)
                } else if let stalledMin = item.stalledMinutes(
                    now: now,
                    thresholdSeconds: store.stalledThreshold.seconds
                ) {
                    Text("·")
                        .font(.system(size: 9.5))
                        .foregroundColor(Theme.dim.opacity(0.75))
                    Text(L10n.stalledWarning(minutes: stalledMin, in: lang))
                        .tabularMono(size: 9.5, weight: .medium)
                        .foregroundColor(Theme.flagAmber)
                } else {
                    let timing = store.runTiming(for: item, now: now)
                    if let elapsed = timing.elapsedSeconds {
                        Text("·")
                            .font(.system(size: 9.5))
                            .foregroundColor(Theme.dim.opacity(0.75))
                        Text(DateFormatting.formatElapsed(elapsed, language: lang))
                            .tabularMono(size: 9.5)
                            .foregroundColor(Theme.muted)
                    }
                    if let eta = timing.etaSeconds {
                        Text("·")
                            .font(.system(size: 9.5))
                            .foregroundColor(Theme.dim.opacity(0.75))
                        Text(DateFormatting.formatETA(eta, language: lang))
                            .tabularMono(size: 9.5, weight: .medium)
                            .foregroundColor(Theme.runningBlue)
                    }
                }
            }
        }
        .lineLimit(1)
    }

    @ViewBuilder
    private func rowMetric(_ item: SegmentItem) -> some View {
        if item.chunks.isParallelized {
            Text(item.chunks.progressText)
                .tabularMono(size: 10.5, weight: .semibold)
                .foregroundColor(
                    item.chunks.failedChunks > 0 && item.status == .inProgress
                        ? Theme.flagAmber
                        : (item.status == .queued ? Theme.muted : Theme.ink)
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
                .buttonStyle(GhostControlButtonStyle(height: 28))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(hex: 0x101013))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Theme.line, lineWidth: 1)
        )
    }

    private func openMainWindow() {
        NSApplication.shared.activate(ignoringOtherApps: true)
        openWindow(id: "main")
    }
}
