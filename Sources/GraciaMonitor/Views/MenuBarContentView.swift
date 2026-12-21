import SwiftUI
import GraciaMonitorCore

struct MenuBarContentView: View {
    @ObservedObject var store: MonitorStore
    @ObservedObject var updateManager: UpdateManager
    @Environment(\.openWindow) private var openWindow

    private var lang: ResolvedLanguage { store.lang }

    private var highlightedSegments: [SegmentItem] {
        let priority = store.segments.filter {
            $0.status == .failed || $0.status == .inProgress || $0.status == .queued
        }
        return Array(priority.sorted { lhs, rhs in
            if lhs.status.sortOrder != rhs.status.sortOrder {
                return lhs.status.sortOrder < rhs.status.sortOrder
            }
            return (lhs.updatedAt ?? .distantPast) > (rhs.updatedAt ?? .distantPast)
        }.prefix(8))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 8) {
                MonitorLogoMark(size: 20)
                Text("Gracia Monitor")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(Theme.ink)
                Text("v\(updateManager.currentVersion)")
                    .tabularMono(size: 9.5)
                    .foregroundColor(Theme.dim)

                Spacer()

                if let updated = store.lastUpdatedAt {
                    Text(DateFormatting.formatLocalTimestamp(updated))
                        .tabularMono(size: 10)
                        .foregroundColor(Theme.muted)
                }
            }

            if let release = updateManager.availableRelease {
                HStack(spacing: 8) {
                    Text(lang == .ru ? "Доступна v\(release.version)" : "v\(release.version) available")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(Theme.ink)
                    Spacer()
                    Button(lang == .ru ? "Обновить" : "Update") {
                        openMainWindow()
                        Task { await updateManager.installUpdate(release, language: lang) }
                    }
                    .buttonStyle(MagentaPrimaryButtonStyle(height: 24))
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(Theme.railActiveFill)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .stroke(Theme.magentaMid, lineWidth: 1)
                )
            }

            if let credits = store.credits {
                VStack(alignment: .leading, spacing: 4) {
                    if let orgName = store.organizationName {
                        Text(orgName)
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(Theme.ink)
                    }
                    HStack(spacing: 12) {
                        HStack(spacing: 4) {
                            Text("Available")
                                .font(.system(size: 10))
                                .foregroundColor(Theme.muted)
                            Text(DateFormatting.formatCredits(credits.creditsBalance))
                                .tabularMono(size: 11, weight: .semibold)
                                .foregroundColor(Theme.okGreen)
                        }
                        HStack(spacing: 4) {
                            Text("Held")
                                .font(.system(size: 10))
                                .foregroundColor(Theme.muted)
                            Text(DateFormatting.formatCredits(credits.heldCreditsBalance))
                                .tabularMono(size: 11)
                                .foregroundColor(Theme.ink)
                        }
                    }
                }
            }

            Rectangle().fill(Theme.line).frame(height: 1)

            switch store.authState {
            case .authenticated:
                HStack(spacing: 8) {
                    miniStat(lang == .ru ? "Работа" : "Running", store.activeCount, Theme.runningBlue)
                    miniStat(lang == .ru ? "Очередь" : "Queued", store.queuedCount, Theme.muted)
                    miniStat(lang == .ru ? "Ошибки" : "Failed", store.failedCount, Theme.errorRed)
                }

                if highlightedSegments.isEmpty {
                    Text(lang == .ru ? "Активных сегментов нет" : "No active segments")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                        .padding(.vertical, 6)
                } else {
                    VStack(spacing: 3) {
                        ForEach(highlightedSegments) { item in
                            HStack(spacing: 7) {
                                StatusGlyphView(status: item.status, size: 10)

                                Text(item.shortDatasetName)
                                    .font(.system(size: 11))
                                    .foregroundColor(Theme.ink)
                                    .lineLimit(1)
                                    .truncationMode(.middle)

                                Spacer(minLength: 4)

                                if item.chunks.isParallelized {
                                    Text(item.chunks.progressText)
                                        .tabularMono(size: 10, weight: .semibold)
                                        .foregroundColor(Theme.ink)
                                } else {
                                    Text(item.rangeFormatted)
                                        .tabularMono(size: 10)
                                        .foregroundColor(Theme.muted)
                                }
                            }
                            .padding(.horizontal, 6)
                            .padding(.vertical, 4)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(Theme.panel)
                            )
                            .contentShape(Rectangle())
                            .onTapGesture {
                                BrowserOpener.open(item.webURL)
                            }
                        }
                    }
                }

            case .sessionExpired:
                Text(lang == .ru ? "Сессия истекла" : "Session expired")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(Theme.flagAmber)
                Button(lang == .ru ? "Войти заново" : "Sign In Again") {
                    openMainWindow()
                    store.openLogin()
                }
                .buttonStyle(MagentaPrimaryButtonStyle(height: 28))

            case .needsLogin:
                Text(lang == .ru ? "Нужен вход в gracia.ai" : "Sign in to gracia.ai")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
                Button(lang == .ru ? "Открыть вход" : "Open Sign In") {
                    openMainWindow()
                    store.openLogin()
                }
                .buttonStyle(MagentaPrimaryButtonStyle(height: 28))

            case .checking:
                Text(lang == .ru ? "Проверка сессии..." : "Checking session...")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
            }

            Rectangle().fill(Theme.line).frame(height: 1)

            HStack(spacing: 8) {
                Button(lang == .ru ? "Открыть окно" : "Open Window") {
                    openMainWindow()
                }
                .buttonStyle(GhostControlButtonStyle(height: 28))

                Button(lang == .ru ? "Обновить" : "Refresh") {
                    Task { await store.refreshNow() }
                }
                .buttonStyle(GhostControlButtonStyle(height: 28))
                .disabled(store.isRefreshing)

                Spacer()

                Button(lang == .ru ? "Выход" : "Quit") {
                    NSApplication.shared.terminate(nil)
                }
                .buttonStyle(.plain)
                .font(.system(size: 11))
                .foregroundColor(Theme.muted)
            }
        }
        .padding(14)
        .frame(width: 320)
        .background(Theme.rail)
        .preferredColorScheme(.dark)
    }

    private func miniStat(_ label: String, _ value: Int, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 9.5))
                .foregroundColor(Theme.muted)
            Text("\(value)")
                .tabularMono(size: 14, weight: .semibold)
                .foregroundColor(value > 0 ? color : Theme.dim)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Theme.panel)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Theme.line, lineWidth: 1)
        )
    }

    private func openMainWindow() {
        NSApplication.shared.activate(ignoringOtherApps: true)
        openWindow(id: "main")
    }
}
