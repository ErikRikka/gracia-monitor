import SwiftUI
import GraciaMonitorCore

private final class RailUIState: ObservableObject {
    @Published var hoveredMode: ViewMode?
    @Published var hoveredUtility: String? = nil
    @Published var isHoveringSignOut = false
    @Published var isHoveringUpdates = false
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
        let isAuthenticated: Bool = {
            if case .authenticated = store.authState { return true }
            return false
        }()

        return VStack(alignment: .leading, spacing: 12) {
            // 1. Quiet profile header
            HStack(alignment: .center, spacing: 8) {
                if case .authenticated(let user) = store.authState {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(user.username)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(Theme.ink)
                        if let email = user.email {
                            Text(email)
                                .tabularMono(size: 10)
                                .foregroundColor(Theme.muted)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                    }

                    Spacer(minLength: 4)

                    Button {
                        ui.isSettingsOpen = false
                        Task { await store.signOut() }
                    } label: {
                        Text(lang == .ru ? "Выйти" : "Sign out")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(ui.isHoveringSignOut ? Theme.ink : Theme.muted)
                            .padding(.vertical, 3)
                            .padding(.horizontal, 4)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .onHover { ui.isHoveringSignOut = $0 }
                } else {
                    Text("Gracia Monitor")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(Theme.ink)

                    Spacer()

                    Button {
                        ui.isSettingsOpen = false
                        store.openLogin()
                    } label: {
                        Text(lang == .ru ? "Войти" : "Sign in")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(Theme.magenta)
                            .padding(.vertical, 3)
                            .padding(.horizontal, 4)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }

            // 2. Single unified recessed controls card (Variant 01)
            VStack(spacing: 0) {
                if isAuthenticated {
                    settingsRow(lang == .ru ? "Обновление" : "Refresh") {
                        segmentedTrack(
                            options: RefreshIntervalOption.allCases,
                            selected: store.refreshInterval,
                            label: { option in
                                if option == .paused {
                                    return lang == .ru ? "Выкл" : "Off"
                                }
                                return option.label(in: lang)
                            },
                            onSelect: { store.refreshInterval = $0 }
                        )
                    }

                    rowDivider

                    settingsRow(lang == .ru ? "Зависание" : "Stalled") {
                        segmentedTrack(
                            options: StalledThresholdOption.allCases,
                            selected: store.stalledThreshold,
                            label: { $0.label(in: lang) },
                            onSelect: { store.stalledThreshold = $0 }
                        )
                    }

                    rowDivider
                }

                settingsRow(lang == .ru ? "Язык" : "Language") {
                    segmentedTrack(
                        options: AppLanguage.allCases,
                        selected: store.language,
                        label: { $0 == .system ? "Auto" : $0.rawValue.uppercased() },
                        onSelect: { store.language = $0 }
                    )
                }

                if isAuthenticated {
                    rowDivider

                    Toggle(isOn: $store.showCancelled) {
                        Text(lang == .ru ? "Отменённые" : "Show cancelled")
                            .font(.system(size: 11.5))
                            .foregroundColor(Theme.ink)
                    }
                    .toggleStyle(DarkroomPillToggleStyle())
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                }

                rowDivider

                VStack(alignment: .leading, spacing: 5) {
                    Toggle(isOn: Binding(
                        get: { store.launchAtLogin },
                        set: { store.setLaunchAtLogin($0) }
                    )) {
                        Text(lang == .ru ? "Автозапуск" : "Launch at login")
                            .font(.system(size: 11.5))
                            .foregroundColor(Theme.ink)
                    }
                    .toggleStyle(DarkroomPillToggleStyle())

                    if store.launchAtLoginRequiresApproval {
                        HStack(spacing: 6) {
                            Text(lang == .ru ? "Нужно разрешение macOS" : "Approval needed in macOS")
                                .font(.system(size: 9.5))
                                .foregroundColor(Theme.flagAmber)
                            Spacer()
                            Button(lang == .ru ? "Открыть" : "Login Items") {
                                LaunchAtLoginService.openSystemSettings()
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundColor(Theme.ink)
                            .padding(.vertical, 3)
                            .contentShape(Rectangle())
                        }
                    }

                    if let err = store.launchAtLoginError {
                        Text(err)
                            .font(.system(size: 9.5))
                            .foregroundColor(Theme.errorRed)
                            .lineLimit(2)
                    }
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 8)

                if isAuthenticated && !store.hiddenSegments.isEmpty {
                    rowDivider

                    HStack {
                        Text(lang == .ru
                            ? "Скрыто \(store.hiddenSegments.count)"
                            : "Hidden \(store.hiddenSegments.count)")
                            .tabularMono(size: 10.5)
                            .foregroundColor(Theme.muted)
                        Spacer()
                        Button(lang == .ru ? "Вернуть все" : "Restore all") {
                            store.restoreAll()
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(Theme.magenta)
                        .padding(.vertical, 3)
                        .contentShape(Rectangle())
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color(hex: 0x101013))
            )
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(Color(hex: 0x222228), lineWidth: 1)
            )

            // 3. Quiet single-line footer
            HStack(spacing: 8) {
                Text("v\(updateManager.currentVersion)")
                    .tabularMono(size: 10.5)
                    .foregroundColor(Theme.dim)

                Spacer()

                Button {
                    ui.isSettingsOpen = false
                    Task { await updateManager.checkManually(language: lang) }
                } label: {
                    HStack(spacing: 5) {
                        Text(lang == .ru ? "Проверить обновления" : "Check for updates")
                            .font(.system(size: 11))
                        RefreshArrowShape()
                            .stroke(
                                ui.isHoveringUpdates ? Theme.ink : Theme.muted,
                                style: StrokeStyle(lineWidth: 1.35, lineCap: .round, lineJoin: .round)
                            )
                            .frame(width: 10, height: 10)
                    }
                    .foregroundColor(ui.isHoveringUpdates ? Theme.ink : Theme.muted)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .onHover { ui.isHoveringUpdates = $0 }
            }
            .padding(.horizontal, 2)
        }
        .padding(14)
        .frame(width: 292)
        .background(Theme.panel)
        .onAppear {
            store.refreshLaunchAtLoginState()
        }
    }

    private var rowDivider: some View {
        Rectangle()
            .fill(Color(hex: 0x1E1E24))
            .frame(height: 1)
    }

    private func settingsRow<Control: View>(_ title: String, @ViewBuilder control: () -> Control) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.system(size: 11.5))
                .foregroundColor(Theme.ink)
                .lineLimit(1)
            Spacer(minLength: 6)
            control()
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
    }

    private func segmentedTrack<T: Identifiable & Equatable>(
        options: [T],
        selected: T,
        label: @escaping (T) -> String,
        onSelect: @escaping (T) -> Void
    ) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(options.enumerated()), id: \.element.id) { index, option in
                let isSelected = option == selected
                let nextSelected = index + 1 < options.count && options[index + 1] == selected

                Button {
                    onSelect(option)
                } label: {
                    Text(label(option))
                        .tabularMono(size: 10, weight: isSelected ? .semibold : .regular)
                        .foregroundColor(isSelected ? Theme.ink : Theme.muted)
                        .padding(.horizontal, 7)
                        .frame(height: 22)
                        .background(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(isSelected ? Color(hex: 0x28101E) : Color.clear)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .stroke(isSelected ? Color(hex: 0x7A1F52) : Color.clear, lineWidth: 1)
                        )
                        .contentShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                }
                .buttonStyle(.plain)
                .contentShape(RoundedRectangle(cornerRadius: 5, style: .continuous))

                if index + 1 < options.count && !isSelected && !nextSelected {
                    Rectangle()
                        .fill(Color(hex: 0x26262F))
                        .frame(width: 1, height: 10)
                }
            }
        }
        .padding(2)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(Color(hex: 0x16161B))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(Color(hex: 0x26262E), lineWidth: 1)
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
            .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        }
        .buttonStyle(.plain)
        .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        .onHover { inside in
            ui.hoveredMode = inside ? mode : (ui.hoveredMode == mode ? nil : ui.hoveredMode)
        }
    }
}
