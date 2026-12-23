import SwiftUI
import GraciaMonitorCore

private final class MainWindowUIState: ObservableObject {
    @Published var isHiddenPopoverOpen = false
}

private final class FocusCardUIState: ObservableObject {
    @Published var isHovered = false
}

private struct FocusCardView: View {
    let item: SegmentItem
    let note: String
    let lang: ResolvedLanguage
    let stalledThresholdSeconds: TimeInterval
    let onDismiss: () -> Void

    @StateObject private var ui = FocusCardUIState()

    var body: some View {
        let warning = note.isEmpty
            ? L10n.autoWarning(for: item, in: lang, stalledThresholdSeconds: stalledThresholdSeconds)
            : note
        let borderColor: Color = {
            if item.status == .failed { return Theme.errorRed.opacity(ui.isHovered ? 0.65 : 0.45) }
            if warning != nil { return Theme.flagAmber.opacity(ui.isHovered ? 0.85 : 0.65) }
            return Theme.runningBlue.opacity(ui.isHovered ? 0.62 : 0.42)
        }()

        let statusLine: String = {
            if let warning { return warning }
            if item.status == .failed {
                return "\(lang == .ru ? "Ошибка" : "Failed") · \(DateFormatting.formatLocalShort(item.updatedAt, language: lang))"
            }
            if let align = item.alignmentName, !align.isEmpty {
                return align
            }
            return DateFormatting.formatLocalShort(item.updatedAt, language: lang)
        }()

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 8) {
                StatusGlyphView(status: item.status, size: 11)
                Text(item.shortDatasetName)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(Theme.ink)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 4)
                if ui.isHovered {
                    Button {
                        onDismiss()
                    } label: {
                        CrossShape()
                            .stroke(Theme.muted, style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
                            .frame(width: 8, height: 8)
                            .frame(width: 20, height: 18)
                            .background(
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .fill(Theme.surface)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .stroke(Theme.lineStrong, lineWidth: 1)
                            )
                            .contentShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .contentShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                    .help(lang == .ru ? "Скрыть сегмент" : "Hide segment")
                } else {
                    Text(item.rangeFormatted)
                        .tabularMono(size: 10.5)
                        .foregroundColor(Theme.muted)
                        .lineLimit(1)
                }
            }

            HStack(spacing: 10) {
                ChunkSparkBar(item: item, width: 120, height: 8, language: lang)

                if item.chunks.isParallelized {
                    Text(item.chunks.progressText)
                        .tabularMono(size: 10.5, weight: .semibold)
                        .foregroundColor(Theme.ink)
                } else if let fraction = item.frameProgressFraction, item.status == .inProgress {
                    Text("\(Int((fraction * 100).rounded()))%")
                        .tabularMono(size: 10.5, weight: .semibold)
                        .foregroundColor(Theme.ink)
                }

                Spacer(minLength: 4)

                Text(statusLine)
                    .font(.system(size: 10, weight: warning != nil || item.status == .failed ? .medium : .regular))
                    .foregroundColor(warning != nil ? Theme.flagAmber : (item.status == .failed ? Theme.errorRed : Theme.muted))
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(ui.isHovered ? Color(hex: 0x1D1D22) : Color(hex: 0x17171B))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .stroke(borderColor, lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        .onHover { hovering in
            ui.isHovered = hovering
        }
        .onTapGesture {
            BrowserOpener.open(item.webURL)
        }
        .help("\(item.datasetName)\n\(item.groupName)")
    }
}

struct MainWindowView: View {
    @ObservedObject var store: MonitorStore
    @ObservedObject var updateManager: UpdateManager
    @StateObject private var ui = MainWindowUIState()

    private var lang: ResolvedLanguage { store.lang }

    private var headerTitle: String {
        switch store.viewMode {
        case .monitor:
            return "Gracia Monitor"
        case .alerts:
            return store.viewMode.title(in: lang)
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            NavigationRailView(store: store, updateManager: updateManager)

            VStack(spacing: 0) {
                headerRow

                if updateManager.shouldShowBanner {
                    updateBanner
                        .padding(.horizontal, 18)
                        .padding(.bottom, 10)
                }

                panelCard
                    .padding(.horizontal, 18)
                    .padding(.bottom, 16)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.ground)
        }
        .ignoresSafeArea(.container, edges: .top)
        .background(Theme.ground)
        .frame(minWidth: 1020, minHeight: 620)
        .preferredColorScheme(.dark)
        .sheet(isPresented: $store.isLoginSheetPresented) {
            LoginSheetView(
                language: lang,
                clearExistingSessionOnOpen: true,
                onComplete: { cookies in
                    Task { await store.handleLoginCompleted(cookies: cookies) }
                },
                onCancel: {
                    store.isLoginSheetPresented = false
                }
            )
        }
        .task {
            updateManager.startPeriodicChecks()
            await store.bootstrap()
        }
    }

    private var headerRow: some View {
        HStack(alignment: .center, spacing: 14) {
            Text(headerTitle)
                .font(.system(size: 18, weight: .semibold))
                .tracking(-0.35)
                .foregroundColor(Theme.ink)
                .lineLimit(1)

            Spacer()

            if let credits = store.credits {
                creditsBar(credits: credits)
            }

            if case .authenticated = store.authState {
                liveSyncPill
            } else {
                Button {
                    store.openLogin()
                } label: {
                    HStack(spacing: 8) {
                        Text(lang == .ru ? "Войти" : "Sign In")
                        ZStack {
                            Circle()
                                .fill(Color.white.opacity(0.18))
                                .frame(width: 22, height: 22)
                            ExternalArrowShape()
                                .stroke(Color.white, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                                .frame(width: 10, height: 10)
                        }
                    }
                }
                .buttonStyle(MagentaPrimaryButtonStyle(height: 30))
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, 12)
        .padding(.bottom, 10)
    }

    private func creditsBar(credits: OrganizationCreditsDTO) -> some View {
        HStack(spacing: 10) {
            if let orgName = store.organizationName {
                Text(orgName)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(Theme.ink)
                    .lineLimit(1)

                Rectangle()
                    .fill(Theme.lineStrong)
                    .frame(width: 1, height: 12)
            }

            HStack(spacing: 5) {
                Text(lang == .ru ? "Available" : "Available")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(Theme.muted)
                Text(DateFormatting.formatCredits(credits.creditsBalance))
                    .tabularMono(size: 11.5, weight: .semibold)
                    .foregroundColor(Theme.okGreen)
            }

            HStack(spacing: 5) {
                Text(lang == .ru ? "Held" : "Held")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(Theme.muted)
                Text(DateFormatting.formatCredits(credits.heldCreditsBalance))
                    .tabularMono(size: 11.5, weight: .medium)
                    .foregroundColor(Theme.ink)
            }
        }
        .padding(.horizontal, 11)
        .frame(height: 29)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Theme.panel)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Theme.line, lineWidth: 1)
        )
    }

    private var liveSyncPill: some View {
        Button {
            Task { await store.refreshNow() }
        } label: {
            HStack(spacing: 7) {
                if let lastUpdated = store.lastUpdatedAt {
                    Text(DateFormatting.formatLocalShort(lastUpdated, language: lang))
                        .tabularMono(size: 10.5)
                        .foregroundColor(Theme.ink)
                }
                Text("·")
                    .foregroundColor(Theme.dim)
                Text(store.refreshInterval.label(in: lang))
                    .tabularMono(size: 10.5)
                    .foregroundColor(Theme.muted)

                if store.isRefreshing {
                    ProgressView()
                        .controlSize(.mini)
                        .frame(width: 12, height: 12)
                } else {
                    RefreshArrowShape()
                        .stroke(Theme.ink, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                        .frame(width: 11, height: 11)
                }
            }
            .padding(.horizontal, 11)
            .frame(height: 29)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Theme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(Theme.line, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .disabled(store.isRefreshing)
        .help(lang == .ru ? "Обновить сейчас (Cmd+R)" : "Refresh now (Cmd+R)")
    }

    private var panelCard: some View {
        VStack(spacing: 0) {
            switch store.authState {
            case .checking:
                VStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    Text(lang == .ru ? "Проверка сессии..." : "Checking session...")
                        .font(.system(size: 12))
                        .foregroundColor(Theme.muted)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            case .needsLogin:
                authPrompt(
                    title: lang == .ru ? "Подключение к Gracia Orchestrator" : "Connect to Gracia Orchestrator",
                    subtitle: nil
                )

            case .sessionExpired:
                authPrompt(
                    title: lang == .ru ? "Сессия истекла" : "Session Expired",
                    subtitle: store.lastError ?? (lang == .ru
                        ? "Автоматическое обновление токена не удалось. Войдите заново, чтобы продолжить мониторинг."
                        : "Automatic token refresh failed. Sign in again to continue monitoring.")
                )

            case .authenticated:
                if let error = store.lastError {
                    errorBanner(error)
                }

                switch store.viewMode {
                case .monitor:
                    monitorWorkspace
                case .alerts:
                    alertsWorkspace
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Theme.panel)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Theme.line, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var monitorWorkspace: some View {
        VStack(spacing: 0) {
            let focusItems = Array(store.attentionSegments.prefix(3))
            if !focusItems.isEmpty {
                liveFocusStrip(items: focusItems)
                Rectangle().fill(Theme.line).frame(height: 1)
            }

            singleRowFilterBar
            Rectangle().fill(Theme.line).frame(height: 1)

            if store.groupSections.isEmpty {
                emptyState(
                    title: lang == .ru ? "Нет сегментов по текущим фильтрам" : "No segments match the current filters",
                    subtitle: lang == .ru
                        ? "Сбросьте поиск, выберите другую группу или отключите «Только мои»."
                        : "Try clearing the search, picking another group, or turning off \"Only mine\"."
                )
            } else if store.displayLayout == .table {
                SegmentTableView(
                    sections: store.groupSections,
                    notes: store.notes,
                    language: lang,
                    showGroupHeaders: true,
                    stalledThresholdSeconds: store.stalledThreshold.seconds,
                    collapsedGroupIds: store.tableCollapsedGroupIds,
                    onToggleGroupCollapse: { store.toggleGroupCollapsed($0, for: .table) },
                    onSaveNote: { text, id in store.setNote(text, for: id) },
                    onDismiss: { item in store.dismiss(item) },
                    onDismissGroup: { section in store.dismissAll(section.items) }
                )
            } else {
                SegmentGridView(store: store)
            }
        }
    }

    private var alertsWorkspace: some View {
        let alerts = store.alertSegments
        return VStack(spacing: 0) {
            if alerts.isEmpty {
                emptyState(
                    title: lang == .ru ? "Ошибок и зависших сегментов нет" : "No failed or stalled segments",
                    subtitle: lang == .ru
                        ? "Здесь появляются свежие ошибки (< 48 ч), активные раны с упавшими чанками и зависшие больше \(store.stalledThreshold.label(in: lang))."
                        : "Recent failures (< 48h), active runs with failed chunks, and runs stalled over \(store.stalledThreshold.label(in: lang)) appear here."
                )
            } else {
                HStack(spacing: 10) {
                    Text(lang == .ru ? "Требует внимания: \(alerts.count)" : "Needs attention: \(alerts.count)")
                        .tabularMono(size: 11, weight: .medium)
                        .foregroundColor(Theme.muted)
                    Spacer()
                    Button(lang == .ru ? "Скрыть все" : "Dismiss all") {
                        store.dismissAll(alerts)
                    }
                    .buttonStyle(GhostControlButtonStyle(height: 26))
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background(Theme.panel)
                Rectangle().fill(Theme.line).frame(height: 1)

                let alertSection = GroupSection(
                    id: "alerts",
                    name: lang == .ru ? "Требует внимания" : "Needs Attention",
                    items: alerts
                )
                SegmentTableView(
                    sections: [alertSection],
                    notes: store.notes,
                    language: lang,
                    showGroupHeaders: false,
                    stalledThresholdSeconds: store.stalledThreshold.seconds,
                    onSaveNote: { text, id in store.setNote(text, for: id) },
                    onDismiss: { item in store.dismiss(item) }
                )
            }
        }
    }

    private func liveFocusStrip(items: [SegmentItem]) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(lang == .ru ? "Active & Attention" : "Active & Attention")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(Theme.muted)

            HStack(spacing: 12) {
                ForEach(items) { item in
                    FocusCardView(
                        item: item,
                        note: store.note(for: item.id),
                        lang: lang,
                        stalledThresholdSeconds: store.stalledThreshold.seconds,
                        onDismiss: { store.dismiss(item) }
                    )
                }
                if items.count < 3 {
                    ForEach(0..<(3 - items.count), id: \.self) { _ in
                        Color.clear.frame(maxWidth: .infinity).frame(height: 1)
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var singleRowFilterBar: some View {
        HStack(spacing: 9) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 11))
                    .foregroundColor(store.searchQuery.isEmpty ? Theme.muted : Theme.magenta)
                TextField(
                    lang == .ru ? "Поиск..." : "Search...",
                    text: $store.searchQuery
                )
                .textFieldStyle(.plain)
                .font(FontLoader.mono(size: 11))
                .foregroundColor(Theme.ink)
                if !store.searchQuery.isEmpty {
                    Button {
                        store.searchQuery = ""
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
            .padding(.horizontal, 10)
            .frame(width: 190, height: 30)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Theme.well)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(store.searchQuery.isEmpty ? Theme.line : Theme.magentaMid, lineWidth: 1)
            )

            groupPicker

            Toggle(isOn: $store.onlyMine) {
                Text(lang == .ru ? "Только мои" : "Only mine")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.ink)
            }
            .toggleStyle(DarkroomCheckboxStyle())

            Rectangle()
                .fill(Theme.line)
                .frame(width: 1, height: 18)

            HStack(spacing: 5) {
                legendPill(status: nil, label: lang == .ru ? "Все" : "All", count: nil, color: Theme.ink)
                legendPill(status: .inProgress, label: EffectiveStatus.inProgress.title(in: lang), count: store.count(for: .inProgress), color: Theme.runningBlue)
                legendPill(status: .failed, label: EffectiveStatus.failed.title(in: lang), count: store.count(for: .failed), color: Theme.errorRed)
                legendPill(status: .queued, label: EffectiveStatus.queued.title(in: lang), count: store.count(for: .queued), color: Theme.muted)
                legendPill(status: .successful, label: EffectiveStatus.successful.title(in: lang), count: store.count(for: .successful), color: Theme.okGreen)

                if !store.hiddenSegments.isEmpty {
                    hiddenSegmentsChip
                }
            }

            Spacer(minLength: 4)

            layoutSwitcher
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private var hiddenSegmentsChip: some View {
        let count = store.hiddenSegments.count
        return Button {
            ui.isHiddenPopoverOpen.toggle()
        } label: {
            HStack(spacing: 5) {
                Text(lang == .ru ? "Скрыто" : "Hidden")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(Theme.muted)
                Text("\(count)")
                    .tabularMono(size: 10, weight: .semibold)
                    .foregroundColor(Theme.flagAmber)
            }
            .padding(.horizontal, 8)
            .frame(height: 26)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(Color(hex: 0x18181C))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .stroke(Theme.flagAmber.opacity(0.35), lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        }
        .buttonStyle(.plain)
        .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        .popover(isPresented: $ui.isHiddenPopoverOpen, arrowEdge: .bottom) {
            hiddenSegmentsPopover
        }
    }

    private var hiddenSegmentsPopover: some View {
        let hidden = store.hiddenSegments
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(lang == .ru ? "Скрытые сегменты" : "Hidden Segments")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Theme.ink)
                Spacer()
                if !hidden.isEmpty {
                    Button(lang == .ru ? "Вернуть все" : "Restore all") {
                        store.restoreAll()
                        ui.isHiddenPopoverOpen = false
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(Theme.magenta)
                    .padding(.vertical, 3)
                    .contentShape(Rectangle())
                }
            }

            Rectangle().fill(Theme.line).frame(height: 1)

            ScrollView {
                VStack(spacing: 4) {
                    ForEach(hidden) { item in
                        HStack(spacing: 8) {
                            StatusGlyphView(status: item.status, size: 10)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(item.shortDatasetName)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(Theme.ink)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                Text(DateFormatting.formatLocalShort(item.updatedAt, language: lang))
                                    .tabularMono(size: 9.5)
                                    .foregroundColor(Theme.muted)
                            }
                            Spacer(minLength: 4)
                            Button(lang == .ru ? "Вернуть" : "Restore") {
                                store.restore(segmentId: item.id)
                                if store.hiddenSegments.isEmpty {
                                    ui.isHiddenPopoverOpen = false
                                }
                            }
                            .buttonStyle(GhostControlButtonStyle(height: 22))
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(Theme.well)
                        )
                    }
                }
            }
            .frame(maxHeight: 260)
        }
        .padding(12)
        .frame(width: 320)
        .background(Theme.panel)
    }

    private var groupPicker: some View {
        GroupSelectorButton(store: store, maxWidth: 210)
    }

    private var layoutSwitcher: some View {
        HStack(spacing: 2) {
            layoutButton(.cards, icon: "square.grid.2x2")
            layoutButton(.table, icon: "list.bullet")
        }
        .padding(2)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Theme.well)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Theme.line, lineWidth: 1)
        )
    }

    private func layoutButton(_ layout: DisplayLayout, icon: String) -> some View {
        let isSelected = store.displayLayout == layout
        return Button {
            withAnimation(Theme.motion) {
                store.displayLayout = layout
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 10))
                Text(layout.title(in: lang))
                    .font(.system(size: 10.5, weight: isSelected ? .semibold : .regular))
            }
            .foregroundColor(isSelected ? Theme.ink : Theme.muted)
            .padding(.horizontal, 9)
            .frame(height: 24)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(isSelected ? Color(hex: 0x222229) : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(isSelected ? Color(hex: 0x8E215E) : Color.clear, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
        .buttonStyle(.plain)
        .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
    }

    private func legendPill(status: EffectiveStatus?, label: String, count: Int?, color: Color) -> some View {
        let isSelected = store.selectedStatus == status
        return Button {
            withAnimation(Theme.motion) {
                store.selectedStatus = isSelected ? nil : status
            }
        } label: {
            HStack(spacing: 5) {
                Text(label)
                    .font(.system(size: 10.5, weight: isSelected ? .semibold : .regular))
                    .foregroundColor(isSelected ? Theme.ink : Theme.muted)
                if let count {
                    Text("\(count)")
                        .tabularMono(size: 10, weight: .semibold)
                        .foregroundColor(count > 0 ? color : Theme.dim)
                }
            }
            .padding(.horizontal, 8)
            .frame(height: 26)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(isSelected ? Color(hex: 0x222229) : Color(hex: 0x18181C))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .stroke(isSelected ? Color(hex: 0x8E215E) : Theme.line, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        }
        .buttonStyle(.plain)
        .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
    }

    @ViewBuilder
    private var updateBanner: some View {
        switch updateManager.status {
        case .available(let release):
            HStack(spacing: 10) {
                Circle().fill(Theme.magenta).frame(width: 7, height: 7)
                Text(lang == .ru
                    ? "Доступно обновление v\(release.version) (текущая v\(updateManager.currentVersion))"
                    : "Update v\(release.version) available (current v\(updateManager.currentVersion))")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(Theme.ink)
                if !release.notes.isEmpty {
                    Text(release.notes.replacingOccurrences(of: "\n", with: " "))
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                        .lineLimit(1)
                }
                Spacer()
                Button(lang == .ru ? "Подробнее" : "Notes") {
                    BrowserOpener.open(release.htmlURL)
                }
                .buttonStyle(GhostControlButtonStyle(height: 26))
                Button(lang == .ru ? "Обновить" : "Install") {
                    Task { await updateManager.installUpdate(release, language: lang) }
                }
                .buttonStyle(MagentaPrimaryButtonStyle(height: 26))
                Button {
                    updateManager.dismissBanner()
                } label: {
                    CrossShape()
                        .stroke(Theme.muted, style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
                        .frame(width: 9, height: 9)
                        .frame(width: 20, height: 20)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .contentShape(Rectangle())
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.railActiveFill))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Theme.magentaMid, lineWidth: 1))

        case .downloading(let progress):
            HStack(spacing: 10) {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Theme.surface)
                        Capsule()
                            .fill(Theme.magentaGradient)
                            .frame(width: max(6, geo.size.width * CGFloat(progress)))
                            .shadow(color: Theme.magenta.opacity(0.45), radius: 4)
                    }
                }
                .frame(width: 140, height: 6)
                Text(lang == .ru ? "Загрузка... \(Int(progress * 100))%" : "Downloading... \(Int(progress * 100))%")
                    .tabularMono(size: 11)
                    .foregroundColor(Theme.ink)
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(RoundedRectangle(cornerRadius: 12).fill(Theme.panel))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.line, lineWidth: 1))

        case .verifying:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(lang == .ru ? "Проверка SHA-256 и подписи..." : "Verifying SHA-256 and signature...")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.ink)
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(RoundedRectangle(cornerRadius: 12).fill(Theme.panel))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.line, lineWidth: 1))

        case .installing:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(lang == .ru ? "Установка и перезапуск..." : "Installing and relaunching...")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.okGreen)
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(RoundedRectangle(cornerRadius: 12).fill(Theme.panel))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.okGreen.opacity(0.45), lineWidth: 1))

        case .upToDate(let version):
            HStack(spacing: 8) {
                Text(lang == .ru ? "Установлена последняя версия (v\(version))" : "You are up to date (v\(version))")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.okGreen)
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 12).fill(Theme.panel))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.okGreen.opacity(0.35), lineWidth: 1))

        case .failed(let message, let url):
            HStack(spacing: 8) {
                Text(message)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.flagAmber)
                    .lineLimit(2)
                Spacer()
                if let url {
                    Button(lang == .ru ? "Открыть релизы" : "Open Releases") {
                        BrowserOpener.open(url)
                    }
                    .buttonStyle(GhostControlButtonStyle(height: 26))
                }
                Button {
                    updateManager.dismissBanner()
                } label: {
                    CrossShape()
                        .stroke(Theme.muted, style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
                        .frame(width: 9, height: 9)
                        .frame(width: 20, height: 20)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .contentShape(Rectangle())
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 12).fill(Theme.panel))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.flagAmber.opacity(0.6), lineWidth: 1))

        case .idle, .checking:
            EmptyView()
        }
    }

    private func errorBanner(_ text: String) -> some View {
        HStack(spacing: 8) {
            Text(text)
                .font(.system(size: 11))
                .foregroundColor(Theme.flagAmber)
                .lineLimit(2)
            Spacer()
            Button(lang == .ru ? "Повторить" : "Retry") {
                Task { await store.refreshNow() }
            }
            .buttonStyle(GhostControlButtonStyle(height: 26))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Theme.flagAmber.opacity(0.08))
        .overlay(Rectangle().fill(Theme.flagAmber.opacity(0.35)).frame(height: 1), alignment: .bottom)
    }

    private func emptyState(title: String, subtitle: String) -> some View {
        VStack(spacing: 8) {
            Text(title)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(Theme.ink)
            Text(subtitle)
                .font(.system(size: 11.5))
                .foregroundColor(Theme.muted)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(40)
    }

    private func authPrompt(title: String, subtitle: String? = nil) -> some View {
        VStack(spacing: 16) {
            MonitorLogoMark(size: 52, style: .appIcon)
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(Theme.ink)
            if let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundColor(Theme.muted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 420)
            }
            Button {
                store.openLogin()
            } label: {
                HStack(spacing: 8) {
                    Text(lang == .ru ? "Войти в Gracia" : "Sign In to Gracia")
                    ZStack {
                        Circle()
                            .fill(Color.white.opacity(0.18))
                            .frame(width: 24, height: 24)
                        ExternalArrowShape()
                            .stroke(Color.white, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
                            .frame(width: 11, height: 11)
                    }
                }
            }
            .buttonStyle(MagentaPrimaryButtonStyle(height: 38))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(32)
    }
}
