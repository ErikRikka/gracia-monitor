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
    case datasets
    case alerts

    var id: String { rawValue }

    func title(in lang: ResolvedLanguage) -> String {
        switch (self, lang) {
        case (.monitor, .ru): return "Монитор"
        case (.monitor, .en): return "Monitor"
        case (.datasets, .ru): return "Датасеты"
        case (.datasets, .en): return "Datasets"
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

@MainActor
final class MonitorStore: ObservableObject {
    @Published var authState: AuthState = .checking
    @Published var isLoginSheetPresented = false

    @Published var segments: [SegmentItem] = []
    @Published var filterGroups: [DatasetGroupFilterOptionDTO] = []
    @Published var credits: OrganizationCreditsDTO?
    @Published var groupDatasets: [DatasetAlignmentSummary] = []
    @Published var isLoadingDatasets = false

    @Published var onlyMine = true {
        didSet {
            if oldValue != onlyMine {
                transitionDetector.reset()
                Task { await refreshNow(forceReset: true) }
            }
        }
    }
    @Published var selectedGroupId: String = "all" {
        didSet {
            if oldValue != selectedGroupId && viewMode == .datasets {
                Task { await loadDatasetsForSelectedGroup() }
            }
        }
    }
    @Published var selectedStatus: EffectiveStatus?
    @Published var searchQuery = ""
    @Published var showCancelled = false
    @Published var viewMode: ViewMode = .monitor {
        didSet {
            if oldValue != viewMode && viewMode == .datasets {
                if selectedGroupId == "all", let preferred = preferredDatasetGroupId {
                    selectedGroupId = preferred
                } else {
                    Task { await loadDatasetsForSelectedGroup() }
                }
            }
        }
    }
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
    @Published var language: AppLanguage {
        didSet {
            UserDefaults.standard.set(language.rawValue, forKey: Self.languageDefaultsKey)
        }
    }

    var lang: ResolvedLanguage {
        language.resolved
    }

    private static let languageDefaultsKey = "com.erikrikka.gracia-monitor.language"
    private static let layoutDefaultsKey = "com.erikrikka.gracia-monitor.layout"
    let apiClient: GraciaAPIClient
    private let notesStore: NotesStore
    private let transitionDetector = TransitionDetector()
    private var pollingTask: Task<Void, Never>?
    private var didBootstrap = false

    init(apiClient: GraciaAPIClient = GraciaAPIClient(), notesStore: NotesStore = NotesStore()) {
        self.apiClient = apiClient
        self.notesStore = notesStore
        self.notes = notesStore.loadAll()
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

    var preferredDatasetGroupId: String? {
        activeAvailableGroups.first?.id ?? otherAvailableGroups.first?.id
    }

    var organizationName: String? {
        let name = credits?.organization?.name.trimmingCharacters(in: .whitespacesAndNewlines)
        return (name?.isEmpty == false) ? name : nil
    }

    var activeBatchProgress: (done: Int, total: Int) {
        let activeItems = segments.filter { $0.status == .inProgress || $0.status == .queued }
        var done = 0
        var total = 0
        for item in activeItems {
            done += item.displayChunkDone
            total += item.displayChunkTotal
        }
        return (done, total)
    }

    var attentionSegments: [SegmentItem] {
        let pool = segments.filter { item in
            if selectedGroupId != "all" && item.groupId != selectedGroupId {
                return false
            }
            return item.status == .failed || item.status == .inProgress
        }
        return pool.sorted { lhs, rhs in
            let lWarn = lhs.status == .failed || lhs.chunks.failedChunks > 0 || lhs.isStalled()
            let rWarn = rhs.status == .failed || rhs.chunks.failedChunks > 0 || rhs.isStalled()
            if lWarn != rWarn { return lWarn && !rWarn }
            if lhs.status.sortOrder != rhs.status.sortOrder {
                return lhs.status.sortOrder < rhs.status.sortOrder
            }
            return (lhs.updatedAt ?? .distantPast) > (rhs.updatedAt ?? .distantPast)
        }
    }

    var alertSegments: [SegmentItem] {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return segments.filter { item in
            if selectedGroupId != "all" && item.groupId != selectedGroupId {
                return false
            }
            let isAlert = item.status == .failed || item.chunks.failedChunks > 0 || item.isStalled()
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
        segments.reduce(0) { partial, item in
            let isAlert = item.status == .failed || item.chunks.failedChunks > 0 || item.isStalled()
            return partial + (isAlert ? 1 : 0)
        }
    }

    var filteredSegments: [SegmentItem] {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        return segments.filter { item in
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
                if lhs.status.sortOrder != rhs.status.sortOrder {
                    return lhs.status.sortOrder < rhs.status.sortOrder
                }
                return (lhs.updatedAt ?? .distantPast) > (rhs.updatedAt ?? .distantPast)
            }
            return GroupSection(id: groupId, name: name, items: sortedItems)
        }
        .sorted { lhs, rhs in
            let lActive = lhs.runningChunks > 0 || lhs.failedChunks > 0
            let rActive = rhs.runningChunks > 0 || rhs.failedChunks > 0
            if lActive != rActive { return lActive && !rActive }
            return (lhs.lastUpdated ?? .distantPast) > (rhs.lastUpdated ?? .distantPast)
        }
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
        segments.reduce(0) { partial, item in
            if selectedGroupId != "all" && item.groupId != selectedGroupId {
                return partial
            }
            return partial + (item.status == status ? 1 : 0)
        }
    }

    var activeCount: Int {
        segments.filter { $0.status == .inProgress }.count
    }

    var queuedCount: Int {
        segments.filter { $0.status == .queued }.count
    }

    var failedCount: Int {
        segments.filter { $0.status == .failed }.count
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

        let hasCookies = await apiClient.hasSessionCookies()
        guard hasCookies else {
            authState = .needsLogin
            return
        }

        await verifyAndStart()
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
            try await apiClient.updateCookies(cookies)
            isLoginSheetPresented = false
            await verifyAndStart()
        } catch {
            lastError = error.localizedDescription
        }
    }

    func signOut() async {
        stopPollingLoop()
        await apiClient.clearSession()
        segments = []
        filterGroups = []
        credits = nil
        groupDatasets = []
        lastUpdatedAt = nil
        lastError = nil
        transitionDetector.reset()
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
            self.segments = mapped
            self.credits = creditsDTO
            self.filterGroups = groupsDTO
            self.lastUpdatedAt = Date()
            self.lastError = nil

            if forceReset {
                transitionDetector.reset()
            }
            let transitions = transitionDetector.process(segments: mapped)
            NotificationService.shared.send(transitions: transitions, language: self.lang)

            if viewMode == .datasets && selectedGroupId != "all" {
                await loadDatasetsForSelectedGroup()
            }
        } catch APIError.unauthorized, APIError.missingCookies {
            self.authState = .sessionExpired
            self.lastError = APIError.unauthorized.localizedDescription
            stopPollingLoop()
        } catch {
            self.lastError = error.localizedDescription
        }
    }

    func loadDatasetsForSelectedGroup() async {
        guard case .authenticated = authState else { return }
        guard selectedGroupId != "all" else {
            groupDatasets = []
            return
        }

        isLoadingDatasets = true
        defer { isLoadingDatasets = false }

        do {
            let detail = try await apiClient.fetchDatasetGroupDetail(groupId: selectedGroupId)
            let datasets = detail.datasets ?? []

            var summaries: [DatasetAlignmentSummary] = []
            summaries.reserveCapacity(datasets.count)

            await withTaskGroup(of: DatasetAlignmentSummary.self) { group in
                for dataset in datasets {
                    group.addTask { [apiClient] in
                        let alignmentDTOs = (try? await apiClient.fetchAlignments(datasetId: dataset.id)) ?? []
                        let alignmentItems = alignmentDTOs
                            .map { dto in
                                AlignmentItem(
                                    id: dto.id,
                                    datasetId: dataset.id,
                                    name: dto.name ?? dto.dataFlow?.name ?? dto.id,
                                    status: (dto.status ?? "UNKNOWN").uppercased(),
                                    type: dto.type,
                                    dataFlowName: dto.dataFlow?.name,
                                    creatorUsername: dto.creator?.username,
                                    matchedStreamsCount: dto.streams?.matchedStreams?.count,
                                    lastUpdatedAt: DateFormatting.parseUTC(dto.lastUpdatedAt ?? dto.createdAt)
                                )
                            }
                            .sorted { ($0.lastUpdatedAt ?? .distantPast) > ($1.lastUpdatedAt ?? .distantPast) }

                        return DatasetAlignmentSummary(
                            id: dataset.id,
                            name: dataset.name,
                            shortName: DateFormatting.shortDatasetName(dataset.name),
                            status: (dataset.status ?? "UNKNOWN").uppercased(),
                            comment: (dataset.comment ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
                            numberOfFrames: dataset.numberOfFrames,
                            fps: dataset.fps,
                            previewStatus: dataset.currentVideoPreviewDataFlowRunStatus,
                            whiteBalanceStatus: dataset.currentWhiteBalanceDataFlowRunStatus,
                            conversionStatus: dataset.currentDatasetConversionDataFlowRunStatus,
                            lastUpdatedAt: DateFormatting.parseUTC(dataset.lastUpdatedAt),
                            alignments: alignmentItems
                        )
                    }
                }

                for await summary in group {
                    summaries.append(summary)
                }
            }

            groupDatasets = summaries.sorted {
                ($0.lastUpdatedAt ?? .distantPast) > ($1.lastUpdatedAt ?? .distantPast)
            }
        } catch APIError.unauthorized, APIError.missingCookies {
            authState = .sessionExpired
            stopPollingLoop()
        } catch {
            lastError = error.localizedDescription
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
