import SwiftUI
import GraciaMonitorCore

private final class RailHoverState: ObservableObject {
    @Published var hoveredMode: ViewMode?
}

struct NavigationRailView: View {
    @ObservedObject var store: MonitorStore
    @ObservedObject var updateManager: UpdateManager
    @StateObject private var hover = RailHoverState()

    private var lang: ResolvedLanguage { store.lang }

    private var statusWord: String {
        if store.isRefreshing { return "sync" }
        switch store.authState {
        case .authenticated:
            if store.activeCount > 0 { return "live" }
            if store.alertCount > 0 { return "alert" }
            return "idle"
        case .sessionExpired:
            return "auth"
        case .checking:
            return "check"
        case .needsLogin:
            return "login"
        }
    }

    private var activeFraction: Double {
        if store.isRefreshing { return 1.0 }
        let progress = store.activeBatchProgress
        guard progress.total > 0 else { return 0 }
        return min(1.0, Double(progress.done) / Double(progress.total))
    }

    var body: some View {
        VStack(spacing: 0) {
            MonitorLogoMark(size: 32)
                .padding(.top, 16)
                .padding(.bottom, 18)

            VStack(spacing: 6) {
                railButton(
                    mode: .monitor,
                    label: ViewMode.monitor.title(in: lang),
                    badgeCount: store.activeCount,
                    badgeColor: Theme.runningBlue
                ) {
                    Grid2x2Shape()
                        .stroke(
                            store.viewMode == .monitor ? Color.white : Theme.muted,
                            style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round)
                        )
                        .frame(width: 18, height: 18)
                }

                railButton(
                    mode: .datasets,
                    label: ViewMode.datasets.title(in: lang),
                    badgeCount: 0,
                    badgeColor: Theme.flagAmber
                ) {
                    LayersStackShape()
                        .stroke(
                            store.viewMode == .datasets ? Color.white : Theme.muted,
                            style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round)
                        )
                        .frame(width: 19, height: 19)
                }

                railButton(
                    mode: .alerts,
                    label: ViewMode.alerts.title(in: lang),
                    badgeCount: store.alertCount,
                    badgeColor: Theme.errorRed
                ) {
                    Image(systemName: "bell")
                        .font(.system(size: 16, weight: .regular))
                        .foregroundColor(store.viewMode == .alerts ? Color.white : Theme.muted)
                }
            }
            .padding(.horizontal, 8)

            Spacer()

            VStack(spacing: 8) {
                if case .authenticated = store.authState {
                    Menu {
                        ForEach(RefreshIntervalOption.allCases) { option in
                            Button {
                                store.refreshInterval = option
                            } label: {
                                if store.refreshInterval == option {
                                    Label(option.label(in: lang), systemImage: "checkmark")
                                } else {
                                    Text(option.label(in: lang))
                                }
                            }
                        }
                    } label: {
                        Text(store.refreshInterval.label(in: lang))
                            .tabularMono(size: 10, weight: .medium)
                            .foregroundColor(Theme.ink)
                            .frame(maxWidth: .infinity)
                            .frame(height: 28)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(Theme.surface)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .stroke(Theme.line, lineWidth: 1)
                            )
                    }
                    .menuStyle(.borderlessButton)
                    .help(lang == .ru ? "Интервал автообновления" : "Auto-refresh interval")
                }

                Menu {
                    if case .authenticated(let user) = store.authState {
                        Text(user.username)
                        if let email = user.email {
                            Text(email)
                        }
                        Divider()
                        Toggle(lang == .ru ? "Показывать отменённые" : "Show Cancelled", isOn: $store.showCancelled)
                        Divider()
                    }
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
                    Button(lang == .ru ? "Проверить обновления..." : "Check for Updates...") {
                        Task { await updateManager.checkManually(language: lang) }
                    }
                    if case .authenticated = store.authState {
                        Divider()
                        Button(lang == .ru ? "Войти заново" : "Sign In Again") {
                            store.openLogin()
                        }
                        Button(lang == .ru ? "Выйти" : "Sign Out") {
                            Task { await store.signOut() }
                        }
                    }
                } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 12, weight: .regular))
                        .foregroundColor(Theme.ink)
                        .frame(maxWidth: .infinity)
                        .frame(height: 28)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(Theme.surface)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(Theme.line, lineWidth: 1)
                        )
                }
                .menuStyle(.borderlessButton)
                .help(lang == .ru ? "Настройки и аккаунт" : "Settings & Account")

                VStack(spacing: 5) {
                    HStack {
                        Text(statusWord)
                            .tabularMono(size: 9, weight: .semibold)
                            .foregroundColor(store.isRefreshing || store.activeCount > 0 ? Theme.magenta : Theme.muted)
                        Spacer()
                        Text("v\(updateManager.currentVersion)")
                            .tabularMono(size: 9)
                            .foregroundColor(Theme.dim)
                    }

                    // Active-queue progress only (no stale history)
                    GeometryReader { geo in
                        let isLive = store.isRefreshing || store.activeCount > 0
                        ZStack(alignment: .leading) {
                            Capsule(style: .continuous)
                                .fill(Theme.surface)
                            if isLive && activeFraction > 0 {
                                Capsule(style: .continuous)
                                    .fill(Theme.magentaGradient)
                                    .frame(width: max(6, geo.size.width * CGFloat(activeFraction)))
                                    .shadow(color: Theme.magenta.opacity(0.45), radius: 4)
                            }
                        }
                    }
                    .frame(height: 6)
                }
                .padding(.top, 4)
            }
            .padding(.horizontal, 9)
            .padding(.bottom, 14)
        }
        .frame(width: 78)
        .background(Theme.rail)
        .overlay(
            Rectangle()
                .fill(Theme.line)
                .frame(width: 1),
            alignment: .trailing
        )
    }

    private func railButton<Icon: View>(
        mode: ViewMode,
        label: String,
        badgeCount: Int,
        badgeColor: Color,
        @ViewBuilder icon: () -> Icon
    ) -> some View {
        let isActive = store.viewMode == mode
        let isHovered = hover.hoveredMode == mode

        return Button {
            withAnimation(Theme.motion) {
                store.viewMode = mode
            }
        } label: {
            ZStack(alignment: .topTrailing) {
                VStack(spacing: 5) {
                    icon()
                    Text(label)
                        .font(.system(size: 10, weight: isActive ? .semibold : .medium))
                        .foregroundColor(isActive ? Color.white : (isHovered ? Theme.ink : Theme.muted))
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 58)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(isActive ? Theme.railActiveFill : (isHovered ? Theme.surface : Color.clear))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(isActive ? Theme.magentaMid : Color.clear, lineWidth: 1)
                )

                if badgeCount > 0 {
                    Text("\(badgeCount)")
                        .tabularMono(size: 9, weight: .bold)
                        .foregroundColor(Theme.ground)
                        .padding(.horizontal, 4.5)
                        .frame(minWidth: 16, minHeight: 16)
                        .background(Capsule(style: .continuous).fill(badgeColor))
                        .overlay(Capsule(style: .continuous).stroke(Theme.rail, lineWidth: 1.5))
                        .offset(x: -3, y: 3)
                }
            }
        }
        .buttonStyle(.plain)
        .onHover { inside in
            hover.hoveredMode = inside ? mode : (hover.hoveredMode == mode ? nil : hover.hoveredMode)
        }
    }
}
