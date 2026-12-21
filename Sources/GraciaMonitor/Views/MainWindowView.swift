import SwiftUI
import GraciaMonitorCore

struct MainWindowView: View {
    @ObservedObject var store: MonitorStore
    @ObservedObject var updateManager: UpdateManager

    private var lang: ResolvedLanguage { store.lang }

    var body: some View {
        VStack(spacing: 0) {
            headerBar
            Divider().overlay(Theme.border)

            if updateManager.shouldShowBanner {
                updateBanner
            }

            switch store.authState {
            case .checking:
                VStack(spacing: 10) {
                    ProgressView()
                        .controlSize(.small)
                    Text(lang == .ru ? "Проверка сессии..." : "Checking session...")
                        .font(.system(size: 12))
                        .foregroundColor(Theme.textSecondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            case .needsLogin:
                authPrompt(
                    title: lang == .ru ? "Подключение к Gracia Orchestrator" : "Connect to Gracia Orchestrator",
                    subtitle: lang == .ru
                        ? "Выполните вход через встроенный браузер. Куки сохранятся в macOS Keychain — дальше приложение работает напрямую через URLSession."
                        : "Sign in using the built-in browser. Session cookies are stored locally in macOS Keychain and used directly via URLSession."
                )

            case .sessionExpired:
                authPrompt(
                    title: lang == .ru ? "Сессия истекла" : "Session Expired",
                    subtitle: store.lastError ?? (lang == .ru
                        ? "Автоматическое обновление токена не удалось. Войдите заново, чтобы продолжить мониторинг."
                        : "Automatic token refresh failed. Sign in again to continue monitoring.")
                )

            case .authenticated:
                filterBar
                Divider().overlay(Theme.border)
                if let error = store.lastError {
                    errorBanner(error)
                }
                SegmentGridView(store: store)
            }
        }
        .background(Theme.background)
        .frame(minWidth: 880, minHeight: 560)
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

    @ViewBuilder
    private var updateBanner: some View {
        switch updateManager.status {
        case .available(let release):
            HStack(spacing: 10) {
                Circle()
                    .fill(Theme.statusRunning)
                    .frame(width: 7, height: 7)

                Text(lang == .ru
                    ? "Доступна версия v\(release.version) (сейчас v\(updateManager.currentVersion))"
                    : "Update available: v\(release.version) (current v\(updateManager.currentVersion))")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(Theme.textPrimary)

                if !release.notes.isEmpty {
                    Text(release.notes.replacingOccurrences(of: "\n", with: " "))
                        .font(.system(size: 11))
                        .foregroundColor(Theme.textSecondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }

                Spacer()

                Button(lang == .ru ? "Подробнее" : "Notes") {
                    BrowserOpener.open(release.htmlURL)
                }
                .buttonStyle(.borderless)
                .font(.system(size: 11))
                .foregroundColor(Theme.textSecondary)

                Button(lang == .ru ? "Обновить" : "Update") {
                    Task { await updateManager.installUpdate(release, language: lang) }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.mini)
                .tint(Theme.statusRunning)

                Button {
                    updateManager.dismissBanner()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 10))
                        .foregroundColor(Theme.textMuted)
                }
                .buttonStyle(.borderless)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 7)
            .background(Theme.statusRunning.opacity(0.12))
            .overlay(Rectangle().fill(Theme.statusRunning.opacity(0.35)).frame(height: 1), alignment: .bottom)

        case .downloading(let progress):
            HStack(spacing: 10) {
                ProgressView(value: progress)
                    .progressViewStyle(.linear)
                    .frame(width: 140)
                Text(lang == .ru
                    ? "Загрузка обновления... \(Int(progress * 100))%"
                    : "Downloading update... \(Int(progress * 100))%")
                    .tabularMono(size: 11)
                    .foregroundColor(Theme.textPrimary)
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 7)
            .background(Theme.statusRunning.opacity(0.1))

        case .verifying:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(lang == .ru ? "Проверка SHA-256 и подписи..." : "Verifying SHA-256 and signature...")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.textPrimary)
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 7)
            .background(Theme.statusRunning.opacity(0.1))

        case .installing:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(lang == .ru ? "Установка и перезапуск..." : "Installing and relaunching...")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.textPrimary)
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 7)
            .background(Theme.statusDone.opacity(0.12))

        case .upToDate(let version):
            HStack(spacing: 8) {
                Text(lang == .ru
                    ? "Установлена последняя версия (v\(version))"
                    : "You are up to date (v\(version))")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.statusDone)
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .background(Theme.statusDone.opacity(0.1))

        case .failed(let message, let url):
            HStack(spacing: 8) {
                Text(message)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.warning)
                    .lineLimit(2)
                Spacer()
                if let url {
                    Button(lang == .ru ? "Открыть релизы" : "Open Releases") {
                        BrowserOpener.open(url)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                }
                Button {
                    updateManager.dismissBanner()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 10))
                        .foregroundColor(Theme.textMuted)
                }
                .buttonStyle(.borderless)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 7)
            .background(Theme.warning.opacity(0.1))

        case .idle, .checking:
            EmptyView()
        }
    }

    private var headerBar: some View {
        HStack(spacing: 14) {
            HStack(spacing: 8) {
                Circle()
                    .fill(statusDotColor)
                    .frame(width: 8, height: 8)
                Text("Gracia Monitor")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(Theme.textPrimary)
                Text("v\(updateManager.currentVersion)")
                    .tabularMono(size: 10)
                    .foregroundColor(Theme.textMuted)
            }

            if let credits = store.credits {
                HStack(spacing: 10) {
                    creditChip(label: "AVAIL", value: credits.creditsBalance, color: Theme.statusDone)
                    creditChip(label: "HELD", value: credits.heldCreditsBalance, color: Theme.textSecondary)
                }
            }

            Spacer()

            if let lastUpdated = store.lastUpdatedAt {
                Text(DateFormatting.formatLocalTimestamp(lastUpdated))
                    .tabularMono(size: 11)
                    .foregroundColor(Theme.textMuted)
                    .help(lang == .ru ? "Время последнего обновления" : "Last updated")
            }

            if case .authenticated(let user) = store.authState {
                Picker("", selection: $store.refreshInterval) {
                    ForEach(RefreshIntervalOption.allCases) { option in
                        Text(option.label(in: lang)).tag(option)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .frame(width: 78)

                Button {
                    Task { await store.refreshNow() }
                } label: {
                    if store.isRefreshing {
                        ProgressView()
                            .controlSize(.small)
                            .frame(width: 14, height: 14)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 12))
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help(lang == .ru ? "Обновить сейчас" : "Refresh now")

                Menu {
                    Text(user.username)
                    if let email = user.email {
                        Text(email)
                    }
                    Divider()
                    languageMenu
                    Button(lang == .ru ? "Проверить обновления..." : "Check for Updates...") {
                        Task { await updateManager.checkManually(language: lang) }
                    }
                    Divider()
                    Button(lang == .ru ? "Войти заново" : "Sign In Again") {
                        store.openLogin()
                    }
                    Button(lang == .ru ? "Выйти" : "Sign Out") {
                        Task { await store.signOut() }
                    }
                } label: {
                    Text(user.username)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(Theme.textSecondary)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            } else {
                Menu {
                    languageMenu
                    Button(lang == .ru ? "Проверить обновления..." : "Check for Updates...") {
                        Task { await updateManager.checkManually(language: lang) }
                    }
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 12))
                        .foregroundColor(Theme.textSecondary)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()

                Button(lang == .ru ? "Войти заново" : "Sign In") {
                    store.openLogin()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .tint(Theme.statusRunning)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Theme.surface)
    }

    private var languageMenu: some View {
        Menu(lang == .ru ? "Язык" : "Language") {
            ForEach(AppLanguage.allCases) { option in
                Button {
                    store.language = option
                } label: {
                    if store.language == option {
                        Label(option.menuLabel(in: lang), systemImage: "checkmark")
                    } else {
                        Text(option.menuLabel(in: lang))
                    }
                }
            }
        }
    }

    private var filterBar: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                Picker("", selection: $store.viewMode) {
                    ForEach(ViewMode.allCases) { mode in
                        Text(mode.title(in: lang)).tag(mode)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(maxWidth: 340)

                Picker("", selection: $store.selectedGroupId) {
                    Text(lang == .ru ? "Все группы" : "All Groups").tag("all")
                    ForEach(store.availableGroups) { group in
                        Text(group.name).tag(group.id)
                    }
                }
                .labelsHidden()
                .frame(maxWidth: 220)

                Toggle(lang == .ru ? "Только мои" : "Only mine", isOn: $store.onlyMine)
                    .toggleStyle(.checkbox)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.textSecondary)

                Toggle(lang == .ru ? "Отменённые" : "Cancelled", isOn: $store.showCancelled)
                    .toggleStyle(.checkbox)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.textMuted)

                Spacer()

                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.textMuted)
                    TextField(
                        lang == .ru ? "Поиск по названию, элайну, заметке..." : "Search name, alignment, note...",
                        text: $store.searchQuery
                    )
                    .textFieldStyle(.plain)
                    .font(.system(size: 11.5))
                    .foregroundColor(Theme.textPrimary)
                    if !store.searchQuery.isEmpty {
                        Button {
                            store.searchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 11))
                                .foregroundColor(Theme.textMuted)
                        }
                        .buttonStyle(.borderless)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .frame(width: 240)
                .background(Theme.background)
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Theme.border, lineWidth: 1)
                )
            }

            HStack(spacing: 8) {
                legendPill(status: nil, label: lang == .ru ? "Все" : "All", count: nil, color: Theme.textSecondary)
                legendPill(status: .successful, label: EffectiveStatus.successful.title(in: lang), count: store.count(for: .successful), color: Theme.statusDone)
                legendPill(status: .inProgress, label: EffectiveStatus.inProgress.title(in: lang), count: store.count(for: .inProgress), color: Theme.statusRunning)
                legendPill(status: .failed, label: EffectiveStatus.failed.title(in: lang), count: store.count(for: .failed), color: Theme.statusFailed)
                legendPill(status: .queued, label: EffectiveStatus.queued.title(in: lang), count: store.count(for: .queued), color: Theme.statusQueued)
                Spacer()
                Text(lang == .ru ? "Read-only · клик открывает в Chrome" : "Read-only · click opens in Chrome")
                    .font(.system(size: 10))
                    .foregroundColor(Theme.textMuted)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .background(Theme.surface.opacity(0.65))
    }

    private func legendPill(status: EffectiveStatus?, label: String, count: Int?, color: Color) -> some View {
        let isSelected = store.selectedStatus == status
        return Button {
            store.selectedStatus = isSelected ? nil : status
        } label: {
            HStack(spacing: 5) {
                if status != nil {
                    Circle()
                        .fill(color)
                        .frame(width: 6, height: 6)
                }
                Text(label)
                    .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium))
                    .foregroundColor(isSelected ? Theme.textPrimary : Theme.textSecondary)
                if let count {
                    Text("\(count)")
                        .tabularMono(size: 10, weight: .medium)
                        .foregroundColor(isSelected ? color : Theme.textMuted)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(isSelected ? color.opacity(0.16) : Theme.card)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(isSelected ? color.opacity(0.6) : Theme.border, lineWidth: 1)
            )
        }
        .buttonStyle(.borderless)
    }

    private func creditChip(label: String, value: Double, color: Color) -> some View {
        HStack(spacing: 5) {
            Text(label)
                .tabularMono(size: 9.5, weight: .semibold)
                .foregroundColor(Theme.textMuted)
            Text(DateFormatting.formatCredits(value))
                .tabularMono(size: 11, weight: .semibold)
                .foregroundColor(color)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 5))
        .overlay(
            RoundedRectangle(cornerRadius: 5)
                .stroke(Theme.border, lineWidth: 1)
        )
    }

    private func errorBanner(_ text: String) -> some View {
        HStack(spacing: 8) {
            Text(text)
                .font(.system(size: 11))
                .foregroundColor(Theme.warning)
                .lineLimit(2)
            Spacer()
            Button(lang == .ru ? "Повторить" : "Retry") {
                Task { await store.refreshNow() }
            }
            .buttonStyle(.bordered)
            .controlSize(.mini)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 7)
        .background(Theme.warning.opacity(0.1))
        .overlay(
            Rectangle()
                .fill(Theme.warning.opacity(0.4))
                .frame(height: 1),
            alignment: .bottom
        )
    }

    private func authPrompt(title: String, subtitle: String) -> some View {
        VStack(spacing: 14) {
            Text(title)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(Theme.textPrimary)

            Text(subtitle)
                .font(.system(size: 12))
                .foregroundColor(Theme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)

            Button(lang == .ru ? "Войти в Gracia" : "Sign In to Gracia") {
                store.openLogin()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.regular)
            .tint(Theme.statusRunning)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(32)
    }

    private var statusDotColor: Color {
        switch store.authState {
        case .authenticated:
            if store.failedCount > 0 { return Theme.statusFailed }
            if store.activeCount > 0 { return Theme.statusRunning }
            return Theme.statusDone
        case .sessionExpired:
            return Theme.warning
        case .checking:
            return Theme.statusQueued
        case .needsLogin:
            return Theme.textMuted
        }
    }
}
