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
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Gracia Monitor")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Theme.textPrimary)

                Spacer()

                if let updated = store.lastUpdatedAt {
                    Text(DateFormatting.formatLocalTimestamp(updated))
                        .tabularMono(size: 10)
                        .foregroundColor(Theme.textMuted)
                }
            }

            if let release = updateManager.availableRelease {
                HStack(spacing: 6) {
                    Text(lang == .ru ? "Доступна v\(release.version)" : "v\(release.version) available")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(Theme.statusRunning)
                    Spacer()
                    Button(lang == .ru ? "Обновить" : "Update") {
                        openMainWindow()
                        Task { await updateManager.installUpdate(release, language: lang) }
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.mini)
                    .tint(Theme.statusRunning)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(Theme.statusRunning.opacity(0.14))
                .clipShape(RoundedRectangle(cornerRadius: 6))
            }

            if let credits = store.credits {
                HStack(spacing: 12) {
                    Text("Avail: \(DateFormatting.formatCredits(credits.creditsBalance))")
                        .tabularMono(size: 10.5, weight: .medium)
                        .foregroundColor(Theme.statusDone)
                    Text("Held: \(DateFormatting.formatCredits(credits.heldCreditsBalance))")
                        .tabularMono(size: 10.5)
                        .foregroundColor(Theme.textSecondary)
                }
            }

            Divider().overlay(Theme.border)

            switch store.authState {
            case .authenticated:
                HStack(spacing: 10) {
                    miniStat(lang == .ru ? "Работа" : "Running", store.activeCount, Theme.statusRunning)
                    miniStat(lang == .ru ? "Очередь" : "Queued", store.queuedCount, Theme.statusQueued)
                    miniStat(lang == .ru ? "Ошибки" : "Failed", store.failedCount, Theme.statusFailed)
                }

                if highlightedSegments.isEmpty {
                    Text(lang == .ru ? "Активных сегментов нет" : "No active segments")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.textMuted)
                        .padding(.vertical, 6)
                } else {
                    VStack(spacing: 4) {
                        ForEach(highlightedSegments) { item in
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(Theme.color(for: item.status))
                                    .frame(width: 6, height: 6)

                                Text(item.shortDatasetName)
                                    .font(.system(size: 11))
                                    .foregroundColor(Theme.textPrimary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)

                                Spacer(minLength: 4)

                                if item.chunks.isParallelized {
                                    Text(item.chunks.progressText)
                                        .tabularMono(size: 10, weight: .medium)
                                        .foregroundColor(Theme.textSecondary)
                                } else {
                                    Text(item.rangeFormatted)
                                        .tabularMono(size: 10)
                                        .foregroundColor(Theme.textMuted)
                                }
                            }
                            .padding(.vertical, 3)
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
                    .foregroundColor(Theme.warning)
                Button(lang == .ru ? "Войти заново" : "Sign In Again") {
                    openMainWindow()
                    store.openLogin()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

            case .needsLogin:
                Text(lang == .ru ? "Нужен вход в gracia.ai" : "Sign in to gracia.ai")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.textSecondary)
                Button(lang == .ru ? "Открыть вход" : "Open Sign In") {
                    openMainWindow()
                    store.openLogin()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

            case .checking:
                Text(lang == .ru ? "Проверка сессии..." : "Checking session...")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.textSecondary)
            }

            Divider().overlay(Theme.border)

            HStack {
                Button(lang == .ru ? "Открыть окно" : "Open Window") {
                    openMainWindow()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button(lang == .ru ? "Обновить" : "Refresh") {
                    Task { await store.refreshNow() }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(store.isRefreshing)

                Spacer()

                Button(lang == .ru ? "Выход" : "Quit") {
                    NSApplication.shared.terminate(nil)
                }
                .buttonStyle(.borderless)
                .font(.system(size: 11))
                .foregroundColor(Theme.textMuted)
            }
        }
        .padding(12)
        .frame(width: 310)
        .background(Theme.surface)
        .preferredColorScheme(.dark)
    }

    private func miniStat(_ label: String, _ value: Int, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(.system(size: 9.5))
                .foregroundColor(Theme.textMuted)
            Text("\(value)")
                .tabularMono(size: 13, weight: .semibold)
                .foregroundColor(value > 0 ? color : Theme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(6)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }

    private func openMainWindow() {
        NSApplication.shared.activate(ignoringOtherApps: true)
        openWindow(id: "main")
    }
}
