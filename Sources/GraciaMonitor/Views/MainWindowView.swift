import SwiftUI
import GraciaMonitorCore

struct MainWindowView: View {
    @ObservedObject var store: MonitorStore
    @ObservedObject var updateManager: UpdateManager

    private var lang: ResolvedLanguage { store.lang }

    private var headerTitle: String {
        switch store.viewMode {
        case .byGroup: return lang == .ru ? "Группы" : "Groups"
        case .byStatus: return lang == .ru ? "Статусы" : "Statuses"
        case .datasets: return lang == .ru ? "Датасеты" : "Datasets"
        }
    }

    private var headerSummary: String {
        switch store.authState {
        case .authenticated:
            let total = store.filteredSegments.count
            let active = store.activeCount
            let failed = store.failedCount
            if lang == .ru {
                var parts = ["\(total) сегм."]
                if active > 0 { parts.append("\(active) в работе") }
                if failed > 0 { parts.append("\(failed) с ошибкой") }
                return parts.joined(separator: " · ")
            } else {
                var parts = ["\(total) seg"]
                if active > 0 { parts.append("\(active) running") }
                if failed > 0 { parts.append("\(failed) failed") }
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
                        .padding(.horizontal, 20)
                        .padding(.bottom, 10)
                }

                panelCard
                    .padding(.horizontal, 20)
                    .padding(.bottom, 18)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.ground)
        }
        .background(Theme.ground)
        .frame(minWidth: 960, minHeight: 600)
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
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundColor(Theme.ink)

                Text(headerSummary)
                    .tabularMono(size: 11.5)
                    .foregroundColor(Theme.muted)
                    .lineLimit(1)
            }

            Spacer()

            if let credits = store.credits {
                HStack(spacing: 8) {
                    creditChip(label: "AVAIL", value: credits.creditsBalance, color: Theme.okGreen)
                    creditChip(label: "HELD", value: credits.heldCreditsBalance, color: Theme.muted)
                }
            }

            if let lastUpdated = store.lastUpdatedAt {
                Text(DateFormatting.formatLocalTimestamp(lastUpdated))
                    .tabularMono(size: 11)
                    .foregroundColor(Theme.muted)
                    .help(lang == .ru ? "Время последнего обновления" : "Last updated")
            }

            primaryHeaderCTA
        }
        .padding(.horizontal, 24)
        .padding(.top, 18)
        .padding(.bottom, 14)
    }

    @ViewBuilder
    private var primaryHeaderCTA: some View {
        if case .authenticated = store.authState {
            Button {
                Task { await store.refreshNow() }
            } label: {
                HStack(spacing: 8) {
                    Text(lang == .ru ? "Обновить" : "Refresh")
                    ZStack {
                        Circle()
                            .fill(Color.white.opacity(0.18))
                            .frame(width: 24, height: 24)
                        if store.isRefreshing {
                            ProgressView()
                                .controlSize(.mini)
                                .colorScheme(.dark)
                        } else {
                            RefreshArrowShape()
                                .stroke(Color.white, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
                                .frame(width: 12, height: 12)
                        }
                    }
                }
            }
            .buttonStyle(MagentaPrimaryButtonStyle(height: 34))
            .disabled(store.isRefreshing)
        } else {
            Button {
                store.openLogin()
            } label: {
                HStack(spacing: 8) {
                    Text(lang == .ru ? "Войти" : "Sign In")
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
            .buttonStyle(MagentaPrimaryButtonStyle(height: 34))
        }
    }

    private var panelCard: some View {
        VStack(spacing: 0) {
            switch store.authState {
            case .checking:
                VStack(spacing: 10) {
                    ProgressView()
                        .controlSize(.small)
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
                filterToolbar
                Rectangle().fill(Theme.line).frame(height: 1)

                if let error = store.lastError {
                    errorBanner(error)
                }

                SegmentGridView(store: store)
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
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [Color.white.opacity(0.055), Color.clear],
                        startPoint: .top,
                        endPoint: .center
                    ),
                    lineWidth: 1
                )
        )
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var filterToolbar: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                HStack(spacing: 7) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11))
                        .foregroundColor(store.searchQuery.isEmpty ? Theme.muted : Theme.magenta)
                    TextField(
                        lang == .ru ? "Поиск по названию, элайну, заметке..." : "Search name, alignment, note...",
                        text: $store.searchQuery
                    )
                    .textFieldStyle(.plain)
                    .font(FontLoader.mono(size: 11.5))
                    .foregroundColor(Theme.ink)
                    if !store.searchQuery.isEmpty {
                        Button {
                            store.searchQuery = ""
                        } label: {
                            CrossShape()
                                .stroke(Theme.muted, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                                .frame(width: 9, height: 9)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 11)
                .frame(height: 34)
                .frame(maxWidth: 320)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Theme.well)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(store.searchQuery.isEmpty ? Theme.line : Theme.magentaMid, lineWidth: 1)
                )

                Picker("", selection: $store.selectedGroupId) {
                    Text(lang == .ru ? "Все группы" : "All Groups").tag("all")
                    ForEach(store.availableGroups) { group in
                        Text(group.name).tag(group.id)
                    }
                }
                .labelsHidden()
                .frame(maxWidth: 230)

                Toggle(isOn: $store.onlyMine) {
                    Text(lang == .ru ? "Только мои" : "Only mine")
                        .font(.system(size: 11.5))
                        .foregroundColor(Theme.ink)
                }
                .toggleStyle(DarkroomCheckboxStyle())

                Toggle(isOn: $store.showCancelled) {
                    Text(lang == .ru ? "Отменённые" : "Cancelled")
                        .font(.system(size: 11.5))
                        .foregroundColor(Theme.muted)
                }
                .toggleStyle(DarkroomCheckboxStyle())

                Spacer()
            }

            HStack(spacing: 8) {
                legendPill(status: nil, label: lang == .ru ? "Все" : "All", count: nil, color: Theme.ink)
                legendPill(status: .successful, label: EffectiveStatus.successful.title(in: lang), count: store.count(for: .successful), color: Theme.okGreen)
                legendPill(status: .inProgress, label: EffectiveStatus.inProgress.title(in: lang), count: store.count(for: .inProgress), color: Theme.runningBlue)
                legendPill(status: .failed, label: EffectiveStatus.failed.title(in: lang), count: store.count(for: .failed), color: Theme.errorRed)
                legendPill(status: .queued, label: EffectiveStatus.queued.title(in: lang), count: store.count(for: .queued), color: Theme.muted)
                Spacer()
                Text(lang == .ru ? "Клик по карточке открывает в Chrome" : "Click card to open in Chrome")
                    .font(.system(size: 10.5))
                    .foregroundColor(Theme.muted)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private func legendPill(status: EffectiveStatus?, label: String, count: Int?, color: Color) -> some View {
        let isSelected = store.selectedStatus == status
        return Button {
            withAnimation(Theme.motion) {
                store.selectedStatus = isSelected ? nil : status
            }
        } label: {
            HStack(spacing: 6) {
                if let status {
                    StatusGlyphView(status: status, size: 10)
                }
                Text(label)
                    .font(.system(size: 11, weight: isSelected ? .semibold : .regular))
                    .foregroundColor(isSelected ? Theme.ink : Theme.muted)
                if let count {
                    Text("\(count)")
                        .tabularMono(size: 10.5, weight: .semibold)
                        .foregroundColor(count > 0 ? color : Theme.dim)
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 28)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(isSelected ? Theme.raised : Theme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .stroke(isSelected ? Theme.magentaMid : Theme.line, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func creditChip(label: String, value: Double, color: Color) -> some View {
        HStack(spacing: 6) {
            Text(label)
                .tabularMono(size: 9.5, weight: .semibold)
                .foregroundColor(Theme.muted)
            Text(DateFormatting.formatCredits(value))
                .tabularMono(size: 11.5, weight: .semibold)
                .foregroundColor(color)
        }
        .padding(.horizontal, 10)
        .frame(height: 28)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Theme.panel)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(Theme.line, lineWidth: 1)
        )
    }

    @ViewBuilder
    private var updateBanner: some View {
        switch updateManager.status {
        case .available(let release):
            HStack(spacing: 10) {
                Circle()
                    .fill(Theme.magenta)
                    .frame(width: 7, height: 7)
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
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Theme.railActiveFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Theme.magentaMid, lineWidth: 1)
            )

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
                Text(lang == .ru
                    ? "Загрузка... \(Int(progress * 100))%"
                    : "Downloading... \(Int(progress * 100))%")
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
