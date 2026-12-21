import SwiftUI
import GraciaMonitorCore

struct MainWindowView: View {
    @ObservedObject var store: MonitorStore
    @ObservedObject var updateManager: UpdateManager

    private var lang: ResolvedLanguage { store.lang }

    private var headerTitle: String {
        store.viewMode.title(in: lang)
    }

    private var headerSummary: String {
        switch store.authState {
        case .authenticated:
            let active = store.activeCount
            let failed = store.failedCount
            if lang == .ru {
                var parts: [String] = []
                if active > 0 { parts.append("\(active) в работе") }
                if failed > 0 { parts.append("\(failed) с ошибкой") }
                if parts.isEmpty { parts.append("\(store.filteredSegments.count) сегм.") }
                return parts.joined(separator: " · ")
            } else {
                var parts: [String] = []
                if active > 0 { parts.append("\(active) running") }
                if failed > 0 { parts.append("\(failed) failed") }
                if parts.isEmpty { parts.append("\(store.filteredSegments.count) segments") }
                return parts.joined(separator: " · ")
            }
        default:
            return "market.gracia.ai · read-only"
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
        .background(Theme.ground)
        .frame(minWidth: 1020, minHeight: 620)
        .preferredColorScheme(.dark)
        .sheet(isPresented: $store.isLoginSheetPresented) {
            LoginSheetView(
                language: lang,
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
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(headerTitle)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(Theme.ink)

                Text(headerSummary)
                    .tabularMono(size: 11)
                    .foregroundColor(Theme.muted)
                    .lineLimit(1)
            }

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
        .padding(.top, 14)
        .padding(.bottom, 12)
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
        }
        .buttonStyle(.plain)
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
                    subtitle: lang == .ru
                        ? "Войдите через встроенный браузер. Куки сохранятся локально в macOS Keychain — дальше запросы идут напрямую через URLSession."
                        : "Sign in using the built-in browser. Session cookies stay locally in macOS Keychain and run directly via URLSession."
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
                case .datasets:
                    datasetsWorkspace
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
                    onSaveNote: { text, id in store.setNote(text, for: id) }
                )
            } else {
                SegmentGridView(store: store)
            }
        }
    }

    private var datasetsWorkspace: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                groupPicker
                Spacer()
                if let groupURL = URL(string: "https://gracia.ai/dataset-group/\(store.selectedGroupId)"),
                   store.selectedGroupId != "all" {
                    Button {
                        BrowserOpener.open(groupURL)
                    } label: {
                        HStack(spacing: 6) {
                            Text(lang == .ru ? "Открыть группу в Chrome" : "Open Group in Chrome")
                            ExternalArrowShape()
                                .stroke(Theme.ink, style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
                                .frame(width: 10, height: 10)
                        }
                    }
                    .buttonStyle(GhostControlButtonStyle(height: 28))
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 11)

            Rectangle().fill(Theme.line).frame(height: 1)

            ScrollView {
                GroupDatasetsView(store: store)
                    .padding(16)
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
                        ? "Здесь появляются упавшие сегменты, активные раны с упавшими чанками и зависшие больше 45 минут."
                        : "Failed segments, active runs with failed chunks, and runs stalled over 45m appear here."
                )
            } else {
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
                    onSaveNote: { text, id in store.setNote(text, for: id) }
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
                    focusCard(item: item)
                }
                if items.count < 3 {
                    ForEach(0..<(3 - items.count), id: \.self) { _ in
                        Color.clear.frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private func focusCard(item: SegmentItem) -> some View {
        let note = store.note(for: item.id)
        let warning = note.isEmpty ? L10n.autoWarning(for: item, in: lang) : note
        let borderColor: Color = {
            if item.status == .failed { return Theme.errorRed.opacity(0.65) }
            if warning != nil { return Theme.flagAmber.opacity(0.8) }
            return Theme.runningBlue.opacity(0.55)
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
                Text(item.rangeFormatted)
                    .tabularMono(size: 10.5)
                    .foregroundColor(Theme.muted)
                    .lineLimit(1)
            }

            HStack(spacing: 10) {
                ChunkSparkBar(item: item, width: 120, height: 8)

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
                .fill(Theme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .stroke(borderColor, lineWidth: 1.2)
        )
        .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        .onTapGesture {
            BrowserOpener.open(item.webURL)
        }
        .help("\(item.datasetName)\n\(item.groupName)")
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
                    }
                    .buttonStyle(.plain)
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
            }

            Spacer(minLength: 4)

            layoutSwitcher
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private var groupPicker: some View {
        Picker("", selection: $store.selectedGroupId) {
            Text(lang == .ru ? "Все группы" : "All Groups").tag("all")
            if !store.activeAvailableGroups.isEmpty {
                Section(lang == .ru ? "Недавние" : "Recent") {
                    ForEach(store.activeAvailableGroups) { group in
                        Text(group.name).tag(group.id)
                    }
                }
            }
            if !store.otherAvailableGroups.isEmpty {
                Section(lang == .ru ? "Все" : "All") {
                    ForEach(store.otherAvailableGroups) { group in
                        Text(group.name).tag(group.id)
                    }
                }
            }
        }
        .labelsHidden()
        .frame(maxWidth: 190)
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
                    .fill(isSelected ? Theme.raised : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(isSelected ? Theme.magentaMid : Color.clear, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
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
                    .fill(isSelected ? Theme.raised : Theme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .stroke(isSelected ? Theme.magentaMid : Theme.line, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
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
                }
                .buttonStyle(.plain)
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
                }
                .buttonStyle(.plain)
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

    private func authPrompt(title: String, subtitle: String) -> some View {
        VStack(spacing: 16) {
            MonitorLogoMark(size: 48)
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(Theme.ink)
            Text(subtitle)
                .font(.system(size: 12))
                .foregroundColor(Theme.muted)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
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
