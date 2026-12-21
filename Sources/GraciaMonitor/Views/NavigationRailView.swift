import SwiftUI
import GraciaMonitorCore

private final class RailUIState: ObservableObject {
    @Published var hoveredMode: ViewMode?
    @Published var hoveredUtility: String? = nil
    @Published var isSettingsOpen = false
}

struct NavigationRailView: View {
    @ObservedObject var store: MonitorStore
    @ObservedObject var updateManager: UpdateManager
    @StateObject private var ui = RailUIState()

    private var lang: ResolvedLanguage { store.lang }

    private var activeFraction: Double {
        if store.isRefreshing { return 1.0 }
        let progress = store.activeBatchProgress
        guard progress.total > 0 else { return 0 }
        return min(1.0, Double(progress.done) / Double(progress.total))
    }

    var body: some View {
        VStack(spacing: 0) {
            // Top clearance for hidden-titlebar macOS traffic lights
            MonitorLogoMark(size: 32, style: .monochrome)
                .padding(.top, 44)
                .padding(.bottom, 16)

            Rectangle()
                .fill(Theme.line)
                .frame(width: 28, height: 1)
                .padding(.bottom, 14)

            VStack(spacing: 6) {
                railButton(
                    mode: .monitor,
                    label: ViewMode.monitor.title(in: lang),
                    badgeCount: store.activeCount,
                    badgeColor: Theme.runningBlue
                ) {
                    ActivityPulseShape()
                        .stroke(
                            store.viewMode == .monitor ? Color.white : Theme.muted,
                            style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round)
                        )
                        .frame(width: 19, height: 19)
                }

                railButton(
                    mode: .alerts,
                    label: ViewMode.alerts.title(in: lang),
                    badgeCount: store.alertCount,
                    badgeColor: Theme.errorRed
                ) {
                    BellOutlineShape()
                        .stroke(
                            store.viewMode == .alerts ? Color.white : Theme.muted,
                            style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round)
                        )
                        .frame(width: 18, height: 18)
                }
            }
            .padding(.horizontal, 8)

            Spacer()

            VStack(spacing: 10) {
                Button {
                    ui.isSettingsOpen.toggle()
                } label: {
                    SlidersShape()
                        .stroke(
                            (ui.isSettingsOpen || ui.hoveredUtility == "settings") ? Theme.ink : Theme.muted,
                            style: StrokeStyle(lineWidth: 1.4, lineCap: .round)
                        )
                        .frame(width: 17, height: 17)
                        .frame(width: 42, height: 34)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(ui.isSettingsOpen
                                    ? Theme.raised
                                    : (ui.hoveredUtility == "settings" ? Theme.surface : Color.clear))
                        )
                        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
                .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .onHover { inside in
                    ui.hoveredUtility = inside ? "settings" : (ui.hoveredUtility == "settings" ? nil : ui.hoveredUtility)
                }
                .help(lang == .ru ? "Настройки и аккаунт" : "Settings & Account")
                .popover(isPresented: $ui.isSettingsOpen, arrowEdge: .trailing) {
                    settingsPopover
                }

                Button {
                    Task { await store.refreshNow() }
                } label: {
                    Group {
                        if store.isRefreshing {
                            ProgressView()
                                .controlSize(.mini)
                        } else {
                            RefreshArrowShape()
                                .stroke(
                                    ui.hoveredUtility == "refresh" ? Theme.ink : Theme.muted,
                                    style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round)
                                )
                                .frame(width: 16, height: 16)
                        }
                    }
                    .frame(width: 42, height: 34)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(ui.hoveredUtility == "refresh" ? Theme.surface : Color.clear)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
                .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .onHover { inside in
                    ui.hoveredUtility = inside ? "refresh" : (ui.hoveredUtility == "refresh" ? nil : ui.hoveredUtility)
                }
                .disabled(store.isRefreshing)
                .help(lang == .ru ? "Обновить сейчас (Cmd+R)" : "Refresh now (Cmd+R)")
            }
            .padding(.bottom, 16)

            // Flush bottom-edge active progress strip (glows only while live)
            GeometryReader { geo in
                let isLive = store.isRefreshing || store.activeCount > 0
                ZStack(alignment: .leading) {
                    Rectangle().fill(Theme.surface)
                    if isLive && activeFraction > 0 {
                        Rectangle()
                            .fill(Theme.magentaGradient)
                            .frame(width: max(8, geo.size.width * CGFloat(activeFraction)))
                            .shadow(color: Theme.magenta.opacity(0.45), radius: 4)
                    }
                }
            }
            .frame(height: 3)
        }
        .frame(width: 74)
        .background(Theme.rail)
        .overlay(
            Rectangle()
                .fill(Theme.line)
                .frame(width: 1),
            alignment: .trailing
        )
    }

    private var settingsPopover: some View {
        VStack(alignment: .leading, spacing: 10) {
            if case .authenticated(let user) = store.authState {
                VStack(alignment: .leading, spacing: 2) {
                    Text(user.username)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Theme.ink)
                    if let email = user.email {
                        Text(email)
                            .tabularMono(size: 10)
                            .foregroundColor(Theme.muted)
                    }
                }
                Rectangle().fill(Theme.line).frame(height: 1)

                VStack(alignment: .leading, spacing: 6) {
                    Text(lang == .ru ? "АВТООБНОВЛЕНИЕ" : "AUTO-REFRESH")
                        .tabularMono(size: 9, weight: .semibold)
                        .foregroundColor(Theme.dim)
                    HStack(spacing: 4) {
                        ForEach(RefreshIntervalOption.allCases) { option in
                            let selected = store.refreshInterval == option
                            Button {
                                store.refreshInterval = option
                            } label: {
                                Text(option.label(in: lang))
                                    .tabularMono(size: 10, weight: selected ? .semibold : .regular)
                                    .foregroundColor(selected ? Theme.ink : Theme.muted)
                                    .padding(.horizontal, 7)
                                    .frame(height: 24)
                                    .background(
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .fill(selected ? Color(hex: 0x28101E) : Theme.well)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .stroke(selected ? Color(hex: 0x7A1F52) : Theme.line, lineWidth: 1)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text(lang == .ru ? "ПОРОГ ЗАВИСАНИЯ" : "STALLED THRESHOLD")
                        .tabularMono(size: 9, weight: .semibold)
                        .foregroundColor(Theme.dim)
                    HStack(spacing: 4) {
                        ForEach(StalledThresholdOption.allCases) { option in
                            let selected = store.stalledThreshold == option
                            Button {
                                store.stalledThreshold = option
                            } label: {
                                Text(option.label(in: lang))
                                    .tabularMono(size: 10, weight: selected ? .semibold : .regular)
                                    .foregroundColor(selected ? Theme.ink : Theme.muted)
                                    .padding(.horizontal, 8)
                                    .frame(height: 24)
                                    .background(
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .fill(selected ? Color(hex: 0x28101E) : Theme.well)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .stroke(selected ? Color(hex: 0x7A1F52) : Theme.line, lineWidth: 1)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Toggle(isOn: $store.showCancelled) {
                    Text(lang == .ru ? "Показывать отменённые" : "Show Cancelled")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.ink)
                }
                .toggleStyle(DarkroomCheckboxStyle())

                if !store.hiddenSegments.isEmpty {
                    HStack {
                        Text(lang == .ru
                            ? "Скрыто: \(store.hiddenSegments.count)"
                            : "Hidden: \(store.hiddenSegments.count)")
                            .tabularMono(size: 10.5)
                            .foregroundColor(Theme.muted)
                        Spacer()
                        Button(lang == .ru ? "Вернуть все" : "Restore all") {
                            store.restoreAll()
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(Theme.magenta)
                    }
                }

                Rectangle().fill(Theme.line).frame(height: 1)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(lang == .ru ? "ЯЗЫК" : "LANGUAGE")
                    .tabularMono(size: 9, weight: .semibold)
                    .foregroundColor(Theme.dim)
                HStack(spacing: 4) {
                    ForEach(AppLanguage.allCases) { option in
                        let selected = store.language == option
                        Button {
                            store.language = option
                        } label: {
                            Text(option == .system ? "Auto" : option.rawValue.uppercased())
                                .tabularMono(size: 10, weight: selected ? .semibold : .regular)
                                .foregroundColor(selected ? Theme.ink : Theme.muted)
                                .padding(.horizontal, 8)
                                .frame(height: 24)
                                .background(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(selected ? Color(hex: 0x28101E) : Theme.well)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .stroke(selected ? Color(hex: 0x7A1F52) : Theme.line, lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Rectangle().fill(Theme.line).frame(height: 1)

            HStack {
                Button(lang == .ru ? "Проверить обновления" : "Check for Updates") {
                    ui.isSettingsOpen = false
                    Task { await updateManager.checkManually(language: lang) }
                }
                .buttonStyle(GhostControlButtonStyle(height: 26))
                Spacer()
                Text("v\(updateManager.currentVersion)")
                    .tabularMono(size: 10)
                    .foregroundColor(Theme.dim)
            }

            if case .authenticated = store.authState {
                HStack(spacing: 8) {
                    Button(lang == .ru ? "Войти заново" : "Sign In Again") {
                        ui.isSettingsOpen = false
                        store.openLogin()
                    }
                    .buttonStyle(GhostControlButtonStyle(height: 26))
                    Button(lang == .ru ? "Выйти" : "Sign Out") {
                        ui.isSettingsOpen = false
                        Task { await store.signOut() }
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
                    Spacer()
                }
            }
        }
        .padding(14)
        .frame(width: 246)
        .background(Theme.panel)
    }

    private func railButton<Icon: View>(
        mode: ViewMode,
        label: String,
        badgeCount: Int,
        badgeColor: Color,
        @ViewBuilder icon: () -> Icon
    ) -> some View {
        let isActive = store.viewMode == mode
        let isHovered = ui.hoveredMode == mode

        return Button {
            withAnimation(Theme.motion) {
                store.viewMode = mode
            }
        } label: {
            ZStack(alignment: .topTrailing) {
                VStack(spacing: 5) {
                    icon()
                    Text(label)
                        .font(.system(size: 9.5, weight: isActive ? .semibold : .medium))
                        .foregroundColor(isActive ? Color.white : (isHovered ? Theme.ink : Theme.muted))
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(isActive ? Color(hex: 0x28101E) : (isHovered ? Theme.surface : Color.clear))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(isActive ? Color(hex: 0x7A1F52) : Color.clear, lineWidth: 1)
                )

                if badgeCount > 0 {
                    Text("\(badgeCount)")
                        .tabularMono(size: 8.5, weight: .bold)
                        .foregroundColor(Theme.ground)
                        .padding(.horizontal, 4)
                        .frame(minWidth: 15, minHeight: 15)
                        .background(Capsule(style: .continuous).fill(badgeColor))
                        .overlay(Capsule(style: .continuous).stroke(Theme.rail, lineWidth: 1.5))
                        .offset(x: -2, y: 2)
                }
            }
        }
        .buttonStyle(.plain)
        .onHover { inside in
            ui.hoveredMode = inside ? mode : (ui.hoveredMode == mode ? nil : ui.hoveredMode)
        }
    }
}
