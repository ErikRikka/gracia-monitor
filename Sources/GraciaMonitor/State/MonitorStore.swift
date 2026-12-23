import Foundation
import SwiftUI
import GraciaMonitorCore

enum AuthState: Equatable {
    case checking
    case needsLogin
    case authenticated(UserInfoDTO)
    case sessionExpired
}

enum ViewMode: String, CaseIterable, Identifiable {
    case monitor
    case alerts

    var id: String { rawValue }

    func title(in lang: ResolvedLanguage) -> String {
        switch (self, lang) {
        case (.monitor, .ru): return "Монитор"
        case (.monitor, .en): return "Monitor"
        case (.alerts, .ru): return "Ошибки"
        case (.alerts, .en): return "Alerts"
        }
    }
}

enum DisplayLayout: String, CaseIterable, Identifiable {
    case table
    case cards

    var id: String { rawValue }

    func title(in lang: ResolvedLanguage) -> String {
        switch (self, lang) {
        case (.table, .ru): return "Таблица"
        case (.table, .en): return "Table"
        case (.cards, .ru): return "Карточки"
        case (.cards, .en): return "Cards"
        }
    }
}

enum RefreshIntervalOption: Int, CaseIterable, Identifiable {
    case s15 = 15
    case s20 = 20
    case s30 = 30
    case paused = 0

    var id: Int { rawValue }

    func label(in lang: ResolvedLanguage) -> String {
        L10n.refreshIntervalLabel(rawValue, in: lang)
    }
}

enum StalledThresholdOption: Int, CaseIterable, Identifiable {
    case m45 = 45
    case h2 = 120
    case h6 = 360

    var id: Int { rawValue }

    var seconds: TimeInterval {
        TimeInterval(rawValue * 60)
    }

    func label(in lang: ResolvedLanguage) -> String {
        L10n.stalledThresholdLabel(rawValue, in: lang)
    }
}

@MainActor
final class MonitorStore: ObservableObject {
    @Published var authState: AuthState = .checking
    @Published var isLoginSheetPresented = false

    @Published var segments: [SegmentItem] = []
    @Published var filterGroups: [DatasetGroupFilterOptionDTO] = []
    @Published var credits: OrganizationCreditsDTO?

    @Published var onlyMine = true {
        didSet {
            if oldValue != onlyMine {
                transitionDetector.reset()
                Task { await refreshNow(forceReset: true) }
            }
        }
    }
    @Published var selectedGroupId: String = "all"
    @Published var selectedStatus: EffectiveStatus?
    @Published var searchQuery = ""
    @Published var showCancelled = false
    @Published var viewMode: ViewMode = .monitor
    @Published var displayLayout: DisplayLayout {
        didSet {
            UserDefaults.standard.set(displayLayout.rawValue, forKey: Self.layoutDefaultsKey)
        }
    }
    @Published var refreshInterval: RefreshIntervalOption = .s20 {
        didSet {
            if oldValue != refreshInterval {
                restartPollingLoop()
            }
        }
    }

    @Published var isRefreshing = false
    @Published var lastUpdatedAt: Date?
    @Published var lastError: String?
    @Published var notes: [String: String]
    @Published var launchAtLogin: Bool = false
    @Published var launchAtLoginRequiresApproval: Bool = false
    @Published var launchAtLoginError: String? = nil
    @Published private(set) var dismissedRecords: [String: DismissedSegmentRecord]
    @Published var stalledThreshold: StalledThresholdOption {
        didSet {
            UserDefaults.standard.set(stalledThreshold.rawValue, forKey: Self.stalledThresholdDefaultsKey)
        }
    }
    @Published var language: AppLanguage {
        didSet {
            UserDefaults.standard.set(language.rawValue, forKey: Self.languageDefaultsKey)
        }
    }
    @Published var tableCollapsedGroupIds: Set<String> {
        didSet {
            UserDefaults.standard.set(Array(tableCollapsedGroupIds), forKey: Self.tableCollapsedGroupsDefaultsKey)
        }
    }
    @Published var cardsCollapsedGroupIds: Set<String> {
        didSet {
            UserDefaults.standard.set(Array(cardsCollapsedGroupIds), forKey: Self.cardsCollapsedGroupsDefaultsKey)
        }
    }

    var lang: ResolvedLanguage {
        language.resolved
    }

    private static let languageDefaultsKey = "com.erikrikka.gracia-monitor.language"
    private static let layoutDefaultsKey = "com.erikrikka.gracia-monitor.layout"
    private static let stalledThresholdDefaultsKey = "com.erikrikka.gracia-monitor.stalled-threshold"
    private static let tableCollapsedGroupsDefaultsKey = "com.erikrikka.gracia-monitor.collapsed-groups.table"
    private static let cardsCollapsedGroupsDefaultsKey = "com.erikrikka.gracia-monitor.collapsed-groups.cards"
    private static let legacyCollapsedGroupsDefaultsKey = "com.erikrikka.gracia-monitor.collapsed-groups"
    let apiClient: GraciaAPIClient
    private let notesStore: NotesStore
    private let dismissedStore: DismissedSegmentsStore
    private let transitionDetector = TransitionDetector()
    private let telemetryTracker = RunTelemetryTracker()
    private var pollingTask: Task<Void, Never>?
    private var didBootstrap = false

    init(
        apiClient: GraciaAPIClient = GraciaAPIClient(),
        notesStore: NotesStore = NotesStore(),
        dismissedStore: DismissedSegmentsStore = DismissedSegmentsStore()
    ) {
        self.apiClient = apiClient
        self.notesStore = notesStore
        self.dismissedStore = dismissedStore
        self.notes = notesStore.loadAll()
        self.dismissedRecords = dismissedStore.loadAll()
        let savedThreshold = UserDefaults.standard.integer(forKey: Self.stalledThresholdDefaultsKey)
        self.stalledThreshold = StalledThresholdOption(rawValue: savedThreshold) ?? .m45
        if let saved = UserDefaults.standard.string(forKey: Self.languageDefaultsKey),
           let parsed = AppLanguage(rawValue: saved) {
            self.language = parsed
        } else {
            self.language = .system
        }
        if let savedLayout = UserDefaults.standard.string(forKey: Self.layoutDefaultsKey),
           let parsedLayout = DisplayLayout(rawValue: savedLayout) {
            self.displayLayout = parsedLayout
        } else {
            self.displayLayout = .table
        }
        let savedTableCollapsed = UserDefaults.standard.stringArray(forKey: Self.tableCollapsedGroupsDefaultsKey)
            ?? UserDefaults.standard.stringArray(forKey: Self.legacyCollapsedGroupsDefaultsKey)
            ?? []
        self.tableCollapsedGroupIds = Set(savedTableCollapsed)
        let savedCardsCollapsed = UserDefaults.standard.stringArray(forKey: Self.cardsCollapsedGroupsDefaultsKey) ?? []
        self.cardsCollapsedGroupIds = Set(savedCardsCollapsed)
        refreshLaunchAtLoginState()
    }

    func toggleGroupCollapsed(_ groupId: String, for layout: DisplayLayout) {
        switch layout {
        case .table:
            if tableCollapsedGroupIds.contains(groupId) {
                tableCollapsedGroupIds.remove(groupId)
            } else {
                tableCollapsedGroupIds.insert(groupId)
            }
        case .cards:
            if cardsCollapsedGroupIds.contains(groupId) {
                cardsCollapsedGroupIds.remove(groupId)
            } else {
                cardsCollapsedGroupIds.insert(groupId)
            }
        }
    }

    func refreshLaunchAtLoginState() {
        let state = LaunchAtLoginService.currentState()
        launchAtLogin = (state == .enabled || state == .requiresApproval)
        launchAtLoginRequiresApproval = (state == .requiresApproval)
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        launchAtLoginError = nil
        do {
            let state = try LaunchAtLoginService.setEnabled(enabled)
            launchAtLogin = (state == .enabled || state == .requiresApproval)
            launchAtLoginRequiresApproval = (state == .requiresApproval)
        } catch {
            launchAtLoginError = error.localizedDescription
            refreshLaunchAtLoginState()
        }
    }

    func isDismissed(_ item: SegmentItem) -> Bool {
        dismissedRecords[item.id]?.matches(item) == true
    }

    func isStalled(_ item: SegmentItem) -> Bool {
        item.isStalled(thresholdSeconds: stalledThreshold.seconds)
    }

    func isActionableFailure(_ item: SegmentItem) -> Bool {
        item.status == .failed && !item.isStaleFailure()
    }

    var visibleSegments: [SegmentItem] {
        segments.filter { !isDismissed($0) }
    }

    var hiddenSegments: [SegmentItem] {
        segments
            .filter { isDismissed($0) }
            .sorted { ($0.updatedAt ?? .distantPast) > ($1.updatedAt ?? .distantPast) }
    }

    func dismiss(_ item: SegmentItem) {
        dismissedRecords = dismissedStore.dismiss(item)
    }

    func dismissAll(_ items: [SegmentItem]) {
        guard !items.isEmpty else { return }
        dismissedRecords = dismissedStore.dismiss(items)
    }

    func restore(segmentId: String) {
        dismissedRecords = dismissedStore.restore(segmentId: segmentId)
    }

    func restoreAll() {
        dismissedRecords = dismissedStore.restoreAll()
    }

    var currentUsername: String? {
        if case .authenticated(let user) = authState {
            return user.username
        }
        return nil
    }

    var activeAvailableGroups: [DatasetGroupFilterOptionDTO] {
        var latestByGroup: [String: (name: String, date: Date)] = [:]
        for segment in segments where segment.groupId != "ungrouped" {
            let date = segment.updatedAt ?? .distantPast
            if let existing = latestByGroup[segment.groupId] {
                if date > existing.date {
                    latestByGroup[segment.groupId] = (segment.groupName, date)
                }
            } else {
                latestByGroup[segment.groupId] = (segment.groupName, date)
            }
        }
        return latestByGroup
            .sorted { $0.value.date > $1.value.date }
            .map { DatasetGroupFilterOptionDTO(id: $0.key, name: $0.value.name) }
    }

    var otherAvailableGroups: [DatasetGroupFilterOptionDTO] {
        let activeIds = Set(activeAvailableGroups.map(\.id))
        return filterGroups
            .filter { !activeIds.contains($0.id) }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    var availableGroups: [DatasetGroupFilterOptionDTO] {
        activeAvailableGroups + otherAvailableGroups
    }

    var organizationName: String? {
        let name = credits?.organization?.name.trimmingCharacters(in: .whitespacesAndNewlines)
        return (name?.isEmpty == false) ? name : nil
    }

    var activeBatchProgress: (done: Int, total: Int) {
        let batch = activeBatchChunks
        return (batch.done, batch.total)
    }

    var activeBatchChunks: (done: Int, running: Int, failed: Int, total: Int) {
        let activeItems = visibleSegments.filter { $0.status == .inProgress || $0.status == .queued }
        var done = 0
        var running = 0
        var failed = 0
        var total = 0
        for item in activeItems {
            done += item.displayChunkDone
            running += item.displayChunkRunning
            failed += item.displayChunkFailed
            total += item.displayChunkTotal
        }
        return (done, running, failed, total)
    }

    func runTiming(for item: SegmentItem, now: Date = Date()) -> RunTiming {
        telemetryTracker.timing(
            for: item,
            now: now,
            stalledThresholdSeconds: stalledThreshold.seconds
        )
    }

    func operationalRank(_ item: SegmentItem) -> Int {
        switch item.status {
        case .inProgress:
            return (item.chunks.failedChunks > 0 || isStalled(item)) ? 0 : 1
        case .failed:
            return isActionableFailure(item) ? 2 : 4
        case .queued:
            return 3
        case .successful:
            return 4
        case .cancelled:
            return 5
        }
    }

    var attentionSegments: [SegmentItem] {
        let pool = visibleSegments.filter { item in
            if selectedGroupId != "all" && item.groupId != selectedGroupId {
                return false
            }
            return isActionableFailure(item) || item.status == .inProgress
        }
        let failed = pool
            .filter { isActionableFailure($0) }
            .sorted { ($0.updatedAt ?? .distantPast) > ($1.updatedAt ?? .distantPast) }
        let running = pool
            .filter { $0.status == .inProgress }
            .sorted { lhs, rhs in
                let lWarn = lhs.chunks.failedChunks > 0 || isStalled(lhs)
                let rWarn = rhs.chunks.failedChunks > 0 || isStalled(rhs)
                if lWarn != rWarn { return lWarn && !rWarn }
                return (lhs.updatedAt ?? .distantPast) > (rhs.updatedAt ?? .distantPast)
            }

        // Keep live work visible even when there are multiple historical failures
        var result: [SegmentItem] = []
        if let latestFailed = failed.first {
            result.append(latestFailed)
        }
        result.append(contentsOf: running.prefix(3 - result.count))
        if result.count < 3 {
            let remainingFailed = failed.dropFirst(result.contains(where: { $0.status == .failed }) ? 1 : 0)
            result.append(contentsOf: remainingFailed.prefix(3 - result.count))
        }
        return result
    }

    var alertSegments: [SegmentItem] {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return visibleSegments.filter { item in
            if selectedGroupId != "all" && item.groupId != selectedGroupId {
                return false
            }
            let isAlert = isActionableFailure(item)
                || (item.status == .inProgress && item.chunks.failedChunks > 0)
                || isStalled(item)
            guard isAlert else { return false }
            if !query.isEmpty {
                let localNote = notes[item.id] ?? ""
                let haystack = [
                    item.datasetName,
                    item.shortDatasetName,
                    item.groupName,
                    item.comment,
                    item.alignmentName ?? "",
                    item.rangeFormatted,
                    localNote
                ]
                .joined(separator: " ")
                .lowercased()
                if !haystack.contains(query) {
                    return false
                }
            }
            return true
        }
        .sorted { lhs, rhs in
            if lhs.status.sortOrder != rhs.status.sortOrder {
                return lhs.status.sortOrder < rhs.status.sortOrder
            }
            return (lhs.updatedAt ?? .distantPast) > (rhs.updatedAt ?? .distantPast)
        }
    }

    var alertCount: Int {
        visibleSegments.reduce(0) { partial, item in
            let isAlert = isActionableFailure(item)
                || (item.status == .inProgress && item.chunks.failedChunks > 0)
                || isStalled(item)
            return partial + (isAlert ? 1 : 0)
        }
    }

    var filteredSegments: [SegmentItem] {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        return visibleSegments.filter { item in
            if !showCancelled && item.status == .cancelled {
                return false
            }
            if selectedGroupId != "all" && item.groupId != selectedGroupId {
                return false
            }
            if let selectedStatus, item.status != selectedStatus {
                return false
            }
            if !query.isEmpty {
                let localNote = notes[item.id] ?? ""
                let haystack = [
                    item.datasetName,
                    item.shortDatasetName,
                    item.groupName,
                    item.comment,
                    item.alignmentName ?? "",
                    item.creatorUsername,
                    item.rangeFormatted,
                    localNote
                ]
                .joined(separator: " ")
                .lowercased()
                if !haystack.contains(query) {
                    return false
                }
            }
            return true
        }
    }

    var groupSections: [GroupSection] {
        let grouped = Dictionary(grouping: filteredSegments, by: { $0.groupId })
        return grouped.compactMap { groupId, items in
            guard let name = items.first?.groupName else { return nil }
            let sortedItems = items.sorted { lhs, rhs in
                let lRank = operationalRank(lhs)
                let rRank = operationalRank(rhs)
                if lRank != rRank { return lRank < rRank }
                return (lhs.updatedAt ?? .distantPast) > (rhs.updatedAt ?? .distantPast)
            }
            return GroupSection(id: groupId, name: name, items: sortedItems)
        }
        .sorted { lhs, rhs in
            let lTier = groupPriorityTier(lhs)
            let rTier = groupPriorityTier(rhs)
            if lTier != rTier { return lTier < rTier }
            return (lhs.lastUpdated ?? .distantPast) > (rhs.lastUpdated ?? .distantPast)
        }
    }

    private func groupPriorityTier(_ section: GroupSection) -> Int {
        let hasLiveOrActionableFail = section.items.contains {
            ($0.status == .inProgress && !isStalled($0)) || isActionableFailure($0)
        }
        if hasLiveOrActionableFail { return 0 }
        let hasStalledOrQueued = section.items.contains {
            isStalled($0) || $0.status == .queued
        }
        if hasStalledOrQueued { return 1 }
        return 2
    }

    var statusSections: [StatusSection] {
        let grouped = Dictionary(grouping: filteredSegments, by: { $0.status })
        let order: [EffectiveStatus] = [.failed, .inProgress, .queued, .successful, .cancelled]
        return order.compactMap { status in
            guard let items = grouped[status], !items.isEmpty else { return nil }
            let sortedItems = items.sorted {
                ($0.updatedAt ?? .distantPast) > ($1.updatedAt ?? .distantPast)
            }
            return StatusSection(status: status, items: sortedItems)
        }
    }

    func count(for status: EffectiveStatus) -> Int {
        visibleSegments.reduce(0) { partial, item in
            if selectedGroupId != "all" && item.groupId != selectedGroupId {
                return partial
            }
            return partial + (item.status == status ? 1 : 0)
        }
    }

    var activeCount: Int {
        visibleSegments.filter { $0.status == .inProgress }.count
    }

    var queuedCount: Int {
        visibleSegments.filter { $0.status == .queued }.count
    }

    var failedCount: Int {
        visibleSegments.filter { isActionableFailure($0) }.count
    }

    var menuBarLabel: String {
        let failed = failedCount
        let active = activeCount
        if failed > 0 && active > 0 {
            return "\(active) / \(failed)!"
        }
        if failed > 0 {
            return "\(failed)!"
        }
        if active > 0 {
            return "\(active)"
        }
        return ""
    }

    func bootstrap() async {
        guard !didBootstrap else { return }
        didBootstrap = true
        NotificationService.shared.configure()

        var hasCookies = await apiClient.hasSessionCookies()
        var importedFromWebKit = false
        if !hasCookies {
            let imported = await WebKitCookieBridge.readGraciaCookies()
            if !imported.isEmpty {
                try? await apiClient.replaceCookies(imported)
                hasCookies = true
                importedFromWebKit = true
            }
        }
        guard hasCookies else {
            authState = .needsLogin
            return
        }

        await verifyAndStart()
        if importedFromWebKit && authState == .sessionExpired {
            await apiClient.clearSession()
            await WebKitCookieBridge.clearGraciaCookies()
            authState = .needsLogin
        }
    }

    func verifyAndStart() async {
        authState = .checking
        lastError = nil
        do {
            let user = try await apiClient.fetchUserInfo()
            authState = .authenticated(user)
            transitionDetector.reset()
            await refreshNow(forceReset: false)
            restartPollingLoop()
        } catch APIError.unauthorized, APIError.missingCookies {
            authState = .sessionExpired
            stopPollingLoop()
        } catch {
            lastError = error.localizedDescription
            authState = .sessionExpired
            stopPollingLoop()
        }
    }

    func handleLoginCompleted(cookies: [String: String]) async {
        do {
            try await apiClient.replaceCookies(cookies)
            isLoginSheetPresented = false
            await verifyAndStart()
        } catch {
            lastError = error.localizedDescription
        }
    }

    func signOut() async {
        stopPollingLoop()
        await apiClient.clearSession()
        await WebKitCookieBridge.clearGraciaCookies()
        segments = []
        filterGroups = []
        credits = nil
        lastUpdatedAt = nil
        lastError = nil
        transitionDetector.reset()
        telemetryTracker.reset()
        authState = .needsLogin
    }

    func openLogin() {
        isLoginSheetPresented = true
    }

    func refreshNow(forceReset: Bool = false) async {
        guard case .authenticated(let user) = authState else { return }
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        do {
            let creatorFilter = onlyMine ? user.username : nil
            async let segsTask = apiClient.fetchTrainedSegments(
                recordsStart: 0,
                pageSize: 150,
                creator: creatorFilter
            )
            async let creditsTask = apiClient.fetchOrganizationCredits()
            async let groupsTask = apiClient.fetchDatasetGroupFilterOptions()

            let (segsPage, creditsDTO, groupsDTO) = try await (segsTask, creditsTask, groupsTask)

            let mapped = segsPage.list.map(SegmentItem.init(dto:))
            let now = Date()
            self.segments = mapped
            self.credits = creditsDTO
            self.filterGroups = groupsDTO
            self.lastUpdatedAt = now
            self.lastError = nil
            telemetryTracker.ingest(segments: mapped, now: now)

            // Auto-resurface any dismissed segments whose status or updatedAt changed on the server
            var updatedDismissals = self.dismissedRecords
            var pruned = false
            for item in mapped {
                if let record = updatedDismissals[item.id], !record.matches(item) {
                    updatedDismissals.removeValue(forKey: item.id)
                    pruned = true
                }
            }
            if pruned {
                self.dismissedRecords = updatedDismissals
                dismissedStore.saveAll(updatedDismissals)
            }

            if forceReset {
                transitionDetector.reset()
            }
            let transitions = transitionDetector.process(segments: mapped)
            NotificationService.shared.send(transitions: transitions, language: self.lang)
        } catch APIError.unauthorized, APIError.missingCookies {
            self.authState = .sessionExpired
            self.lastError = APIError.unauthorized.localizedDescription
            stopPollingLoop()
        } catch {
            self.lastError = error.localizedDescription
        }
    }

    func setNote(_ text: String, for segmentId: String) {
        notesStore.setNote(text, for: segmentId)
        notes = notesStore.loadAll()
    }

    func note(for segmentId: String) -> String {
        notes[segmentId] ?? ""
    }

    private func restartPollingLoop() {
        stopPollingLoop()
        guard refreshInterval != .paused else { return }
        guard case .authenticated = authState else { return }

        let seconds = UInt64(refreshInterval.rawValue)
        pollingTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: seconds * 1_000_000_000)
                if Task.isCancelled { break }
                await self?.refreshNow()
            }
        }
    }

    private func stopPollingLoop() {
        pollingTask?.cancel()
        pollingTask = nil
    }
}
