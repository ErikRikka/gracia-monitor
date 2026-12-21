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
            if store.failedCount > 0 { return "alert" }
            return "idle"
        case .sessionExpired:
            return "auth"
        case .checking:
            return "check"
        case .needsLogin:
            return "login"
        }
    }

    private var railProgressFraction: Double {
        if store.isRefreshing { return 1.0 }
        let total = store.segments.reduce(0) { $0 + $1.displayChunkTotal }
        let done = store.segments.reduce(0) { $0 + $1.displayChunkDone }
        guard total > 0 else { return 0 }
        return min(1.0, Double(done) / Double(total))
    }

    var body: some View {
        VStack(spacing: 0) {
            MonitorLogoMark(size: 34)
                .padding(.top, 16)
                .padding(.bottom, 18)

            VStack(spacing: 6) {
                railButton(
                    mode: .byGroup,
                    label: lang == .ru ? "Группы" : "Groups",
                    badgeCount: store.activeCount,
                    badgeColor: Theme.runningBlue
                ) {
                    Grid2x2Shape()
                        .stroke(
                            store.viewMode == .byGroup ? Color.white : Theme.muted,
                            style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round)
                        )
                        .frame(width: 19, height: 19)
                }

                railButton(
                    mode: .byStatus,
                    label: lang == .ru ? "Статусы" : "Statuses",
                    badgeCount: store.failedCount,
                    badgeColor: Theme.errorRed
                ) {
                    StatusBarsShape()
                        .stroke(
                            store.viewMode == .byStatus ? Color.white : Theme.muted,
                            style: StrokeStyle(lineWidth: 1.7, lineCap: .round)
                        )
                        .frame(width: 19, height: 19)
                }

                railButton(
                    mode: .datasets,
                    label: lang == .ru ? "Датасеты" : "Datasets",
                    badgeCount: 0,
                    badgeColor: Theme.flagAmber
                ) {
                    LayersStackShape()
                        .stroke(
                            store.viewMode == .datasets ? Color.white : Theme.muted,
                            style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round)
                        )
                        .frame(width: 20, height: 20)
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

                    // The Only Light Is Magenta: subtle glow only on live progress
                    GeometryReader { geo in
                        let active = store.isRefreshing || store.activeCount > 0
                        ZStack(alignment: .leading) {
                            Capsule(style: .continuous)
                                .fill(Theme.surface)
                            if railProgressFraction > 0 {
                                Capsule(style: .continuous)
                                    .fill(Theme.magentaGradient)
                                    .frame(width: max(6, geo.size.width * CGFloat(railProgressFraction)))
                                    .shadow(
                                        color: active ? Theme.magenta.opacity(0.45) : .clear,
                                        radius: active ? 4 : 0
                                    )
                            }
                        }
                    }
                    .frame(height: 6)
                }
                .padding(.top, 4)
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 14)
        }
        .frame(width: 86)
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
                VStack(spacing: 6) {
                    icon()
                    Text(label)
                        .font(.system(size: 10.5, weight: isActive ? .semibold : .medium))
                        .foregroundColor(isActive ? Color.white : (isHovered ? Theme.ink : Theme.muted))
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 62)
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
                        .tabularMono(size: 9.5, weight: .bold)
                        .foregroundColor(Theme.ground)
                        .padding(.horizontal, 5)
                        .frame(minWidth: 17, minHeight: 17)
                        .background(Capsule(style: .continuous).fill(badgeColor))
                        .overlay(Capsule(style: .continuous).stroke(Theme.rail, lineWidth: 1.5))
                        .offset(x: -4, y: 4)
                }
            }
        }
        .buttonStyle(.plain)
        .onHover { inside in
            hover.hoveredMode = inside ? mode : (hover.hoveredMode == mode ? nil : hover.hoveredMode)
        }
    }
}
