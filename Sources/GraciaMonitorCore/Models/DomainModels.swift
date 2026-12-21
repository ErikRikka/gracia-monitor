import Foundation

public enum EffectiveStatus: String, CaseIterable, Sendable, Codable, Identifiable {
    case inProgress
    case queued
    case failed
    case successful
    case cancelled

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .inProgress: return "В работе"
        case .queued: return "В очереди"
        case .failed: return "Ошибка"
        case .successful: return "Готово"
        case .cancelled: return "Отменён"
        }
    }

    public var sortOrder: Int {
        switch self {
        case .failed: return 0
        case .inProgress: return 1
        case .queued: return 2
        case .successful: return 3
        case .cancelled: return 4
        }
    }

    public var isTerminal: Bool {
        switch self {
        case .failed, .successful, .cancelled: return true
        case .inProgress, .queued: return false
        }
    }
}

public struct ChunkSummary: Sendable, Equatable {
    public let totalChunks: Int
    public let doneChunks: Int
    public let runningChunks: Int
    public let failedChunks: Int
    public let queuedChunks: Int
    public let effectiveChunks: [ChildProgressDTO]

    public var isParallelized: Bool {
        totalChunks > 0
    }

    public var progressText: String {
        "\(doneChunks)/\(totalChunks)"
    }

    public var completionFraction: Double {
        guard totalChunks > 0 else { return 0 }
        return Double(doneChunks) / Double(totalChunks)
    }

    private static let activeStatuses: Set<String> = ["INITIALIZED", "QUEUED", "IN_PROGRESS"]

    public static func build(from dto: TrainedSegmentDTO) -> ChunkSummary {
        let rawChildren = dto.childProgress ?? []
        let deduped = deduplicateRetries(rawChildren)
        let sorted = deduped.sorted { lhs, rhs in
            let lStart = lhs.rangeStart ?? Int.max
            let rStart = rhs.rangeStart ?? Int.max
            if lStart != rStart { return lStart < rStart }
            return lhs.id < rhs.id
        }

        let total = max(dto.childrenCount ?? 0, sorted.count)
        var done = 0
        var running = 0
        var failed = 0
        var queued = 0

        for chunk in sorted {
            switch chunk.status.uppercased() {
            case "SUCCESSFUL":
                done += 1
            case "IN_PROGRESS":
                running += 1
            case "FAILED", "DELETING_FAILED":
                failed += 1
            default:
                queued += 1
            }
        }

        if total > sorted.count {
            queued += total - sorted.count
        }

        return ChunkSummary(
            totalChunks: total,
            doneChunks: done,
            runningChunks: running,
            failedChunks: failed,
            queuedChunks: queued,
            effectiveChunks: sorted
        )
    }

    public static func deduplicateRetries(_ children: [ChildProgressDTO]) -> [ChildProgressDTO] {
        var grouped: [String: [ChildProgressDTO]] = [:]
        for child in children {
            let rootKey = child.retryRootSegmentId ?? child.id
            grouped[rootKey, default: []].append(child)
        }

        return grouped.values.compactMap { attempts in
            let sortedAttempts = attempts.sorted { lhs, rhs in
                let lAttempt = lhs.attemptNumber ?? 1
                let rAttempt = rhs.attemptNumber ?? 1
                if lAttempt != rAttempt { return lAttempt > rAttempt }
                return lhs.id > rhs.id
            }

            if let successful = sortedAttempts.first(where: { $0.status.uppercased() == "SUCCESSFUL" }) {
                return successful
            }
            if let active = sortedAttempts.first(where: { activeStatuses.contains($0.status.uppercased()) }) {
                return active
            }
            return sortedAttempts.first
        }
    }
}

public struct SegmentItem: Sendable, Identifiable, Equatable {
    public let id: String
    public let rawStatus: String
    public let status: EffectiveStatus
    public let datasetId: String?
    public let datasetName: String
    public let shortDatasetName: String
    public let groupId: String
    public let groupName: String
    public let alignmentId: String?
    public let alignmentName: String?
    public let creatorUsername: String
    public let comment: String
    public let rangeStart: Int?
    public let rangeEnd: Int?
    public let rangeStride: Int?
    public let rangeFormatted: String
    public let lastValidFrame: Int?
    public let chunks: ChunkSummary
    public let updatedAt: Date?
    public let createdAt: Date?
    public let poolQueue: Bool
    public let configName: String?
    public let maxVmCount: Int?
    public let hasMint: Bool
    public let autoWarning: String?

    public var displayChunkDone: Int {
        if chunks.isParallelized { return chunks.doneChunks }
        return status == .successful ? 1 : 0
    }

    public var displayChunkTotal: Int {
        if chunks.isParallelized { return chunks.totalChunks }
        return 1
    }

    public var displayChunkRunning: Int {
        if chunks.isParallelized { return chunks.runningChunks }
        return status == .inProgress ? 1 : 0
    }

    public var displayChunkFailed: Int {
        if chunks.isParallelized { return chunks.failedChunks }
        return status == .failed ? 1 : 0
    }

    public var displayChunkQueued: Int {
        if chunks.isParallelized { return chunks.queuedChunks }
        return status == .queued ? 1 : 0
    }

    public var frameProgressFraction: Double? {
        guard !chunks.isParallelized,
              let start = rangeStart,
              let end = rangeEnd,
              end > start,
              let last = lastValidFrame else {
            return nil
        }
        let ratio = Double(last - start) / Double(end - start)
        return min(1.0, max(0.0, ratio))
    }

    public func isStalled(now: Date = Date(), thresholdSeconds: TimeInterval = 45 * 60) -> Bool {
        guard status == .inProgress, let updatedAt else { return false }
        return now.timeIntervalSince(updatedAt) >= thresholdSeconds
    }

    public func stalledMinutes(now: Date = Date(), thresholdSeconds: TimeInterval = 45 * 60) -> Int? {
        guard isStalled(now: now, thresholdSeconds: thresholdSeconds), let updatedAt else { return nil }
        return max(1, Int(now.timeIntervalSince(updatedAt) / 60))
    }

    public var webURL: URL? {
        URL(string: "https://gracia.ai/training-segment/\(id)")
    }

    public var datasetWebURL: URL? {
        guard let datasetId else { return nil }
        return URL(string: "https://gracia.ai/dataset/\(datasetId)")
    }

    public var alignmentWebURL: URL? {
        guard let datasetId, let alignmentId else { return nil }
        return URL(string: "https://gracia.ai/dataset/\(datasetId)/alignment/\(alignmentId)")
    }

    public var groupWebURL: URL? {
        guard groupId != "ungrouped" else { return nil }
        return URL(string: "https://gracia.ai/dataset-group/\(groupId)")
    }

    public init(dto: TrainedSegmentDTO) {
        self.id = dto.id
        self.rawStatus = dto.status.uppercased()

        let chunkSummary = ChunkSummary.build(from: dto)
        self.chunks = chunkSummary

        let derivedStatus = Self.deriveEffectiveStatus(
            rawStatus: dto.status,
            runningChunks: chunkSummary.runningChunks
        )
        self.status = derivedStatus

        let fullDatasetName = dto.dataset?.name ?? "Без датасета"
        self.datasetId = dto.dataset?.id
        self.datasetName = fullDatasetName
        self.shortDatasetName = DateFormatting.shortDatasetName(fullDatasetName)
        self.groupId = dto.dataset?.datasetGroup?.id ?? "ungrouped"
        self.groupName = dto.dataset?.datasetGroup?.name ?? "Без группы"
        self.alignmentId = dto.alignment?.id
        self.alignmentName = dto.alignment?.name
        self.creatorUsername = dto.creator?.username ?? "—"
        self.comment = (dto.comment ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        self.rangeStart = dto.rangeStart
        self.rangeEnd = dto.rangeEnd
        self.rangeStride = dto.rangeStride
        self.rangeFormatted = DateFormatting.formatFrameRange(
            start: dto.rangeStart,
            end: dto.rangeEnd,
            stride: dto.rangeStride
        )
        self.lastValidFrame = dto.lastValidFrame
        self.updatedAt = DateFormatting.parseUTC(dto.updatedAt)
        self.createdAt = DateFormatting.parseUTC(dto.createdAt)
        self.poolQueue = dto.poolQueue ?? false
        self.configName = dto.trainingConfiguration?.name
        self.maxVmCount = dto.parallelizationSettings?.maxVmCount
        self.hasMint = dto.mint != nil

        if (derivedStatus == .inProgress || derivedStatus == .queued) && chunkSummary.failedChunks > 0 {
            self.autoWarning = "Упавших чанков: \(chunkSummary.failedChunks)"
        } else if self.poolQueue && derivedStatus == .queued {
            self.autoWarning = "В пуле ожидания"
        } else {
            self.autoWarning = nil
        }
    }

    public static func deriveEffectiveStatus(rawStatus: String, runningChunks: Int) -> EffectiveStatus {
        switch rawStatus.uppercased() {
        case "FAILED", "DELETING_FAILED":
            return .failed
        case "SUCCESSFUL":
            return .successful
        case "CANCELLED", "DELETED", "WAITING_FOR_DELETION", "DELETING_IN_PROGRESS":
            return .cancelled
        case "IN_PROGRESS":
            return .inProgress
        case "QUEUED", "INITIALIZED":
            return runningChunks > 0 ? .inProgress : .queued
        default:
            return runningChunks > 0 ? .inProgress : .queued
        }
    }
}

public struct GroupSection: Sendable, Identifiable, Equatable {
    public let id: String
    public let name: String
    public let items: [SegmentItem]
    public let doneChunks: Int
    public let runningChunks: Int
    public let failedChunks: Int
    public let queuedChunks: Int
    public let totalChunks: Int
    public let lastUpdated: Date?

    public var groupWebURL: URL? {
        guard id != "ungrouped" else { return nil }
        return URL(string: "https://gracia.ai/dataset-group/\(id)")
    }

    public init(id: String, name: String, items: [SegmentItem]) {
        self.id = id
        self.name = name
        self.items = items

        var done = 0
        var running = 0
        var failed = 0
        var queued = 0
        var total = 0
        var latest: Date?

        for item in items {
            done += item.displayChunkDone
            running += item.displayChunkRunning
            failed += item.displayChunkFailed
            queued += item.displayChunkQueued
            total += item.displayChunkTotal
            if let date = item.updatedAt {
                if let current = latest {
                    if date > current { latest = date }
                } else {
                    latest = date
                }
            }
        }

        self.doneChunks = done
        self.runningChunks = running
        self.failedChunks = failed
        self.queuedChunks = queued
        self.totalChunks = total
        self.lastUpdated = latest
    }
}

public struct StatusSection: Sendable, Identifiable, Equatable {
    public let status: EffectiveStatus
    public let items: [SegmentItem]
    public var id: String { status.rawValue }

    public init(status: EffectiveStatus, items: [SegmentItem]) {
        self.status = status
        self.items = items
    }
}

public struct DatasetAlignmentSummary: Sendable, Identifiable, Equatable {
    public let id: String
    public let name: String
    public let shortName: String
    public let status: String
    public let comment: String
    public let numberOfFrames: Int?
    public let fps: Double?
    public let previewStatus: String?
    public let whiteBalanceStatus: String?
    public let conversionStatus: String?
    public let lastUpdatedAt: Date?
    public let alignments: [AlignmentItem]

    public var webURL: URL? {
        URL(string: "https://gracia.ai/dataset/\(id)")
    }

    public init(
        id: String,
        name: String,
        shortName: String,
        status: String,
        comment: String,
        numberOfFrames: Int?,
        fps: Double?,
        previewStatus: String?,
        whiteBalanceStatus: String?,
        conversionStatus: String?,
        lastUpdatedAt: Date?,
        alignments: [AlignmentItem]
    ) {
        self.id = id
        self.name = name
        self.shortName = shortName
        self.status = status
        self.comment = comment
        self.numberOfFrames = numberOfFrames
        self.fps = fps
        self.previewStatus = previewStatus
        self.whiteBalanceStatus = whiteBalanceStatus
        self.conversionStatus = conversionStatus
        self.lastUpdatedAt = lastUpdatedAt
        self.alignments = alignments
    }
}

public struct AlignmentItem: Sendable, Identifiable, Equatable {
    public let id: String
    public let datasetId: String
    public let name: String
    public let status: String
    public let type: String?
    public let dataFlowName: String?
    public let creatorUsername: String?
    public let matchedStreamsCount: Int?
    public let lastUpdatedAt: Date?

    public var webURL: URL? {
        URL(string: "https://gracia.ai/dataset/\(datasetId)/alignment/\(id)")
    }

    public init(
        id: String,
        datasetId: String,
        name: String,
        status: String,
        type: String?,
        dataFlowName: String?,
        creatorUsername: String?,
        matchedStreamsCount: Int?,
        lastUpdatedAt: Date?
    ) {
        self.id = id
        self.datasetId = datasetId
        self.name = name
        self.status = status
        self.type = type
        self.dataFlowName = dataFlowName
        self.creatorUsername = creatorUsername
        self.matchedStreamsCount = matchedStreamsCount
        self.lastUpdatedAt = lastUpdatedAt
    }
}
