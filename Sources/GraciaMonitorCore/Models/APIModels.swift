import Foundation

public struct UserInfoDTO: Codable, Sendable, Equatable {
    public let id: String
    public let username: String
    public let email: String?
    public let roles: [String]?

    public init(id: String, username: String, email: String? = nil, roles: [String]? = nil) {
        self.id = id
        self.username = username
        self.email = email
        self.roles = roles
    }
}

public struct TrainedSegmentsPageDTO: Codable, Sendable {
    public let list: [TrainedSegmentDTO]
    public let total: Int?

    public init(list: [TrainedSegmentDTO], total: Int? = nil) {
        self.list = list
        self.total = total
    }
}

public struct TrainedSegmentDTO: Codable, Sendable, Identifiable {
    public let id: String
    public let status: String
    public let dataset: DatasetRefDTO?
    public let alignment: NamedRefDTO?
    public let creatorId: String?
    public let creator: CreatorRefDTO?
    public let comment: String?
    public let rangeStart: Int?
    public let rangeEnd: Int?
    public let rangeStride: Int?
    public let lastValidFrame: Int?
    public let childrenCount: Int?
    public let childProgress: [ChildProgressDTO]?
    public let createdAt: String?
    public let updatedAt: String?
    public let poolQueue: Bool?
    public let priority: Int?
    public let sourceAvailable: Bool?
    public let mint: MintRefDTO?
    public let trainingConfiguration: NamedRefDTO?
    public let parallelizationSettings: ParallelizationSettingsDTO?

    public init(
        id: String,
        status: String,
        dataset: DatasetRefDTO? = nil,
        alignment: NamedRefDTO? = nil,
        creatorId: String? = nil,
        creator: CreatorRefDTO? = nil,
        comment: String? = nil,
        rangeStart: Int? = nil,
        rangeEnd: Int? = nil,
        rangeStride: Int? = nil,
        lastValidFrame: Int? = nil,
        childrenCount: Int? = nil,
        childProgress: [ChildProgressDTO]? = nil,
        createdAt: String? = nil,
        updatedAt: String? = nil,
        poolQueue: Bool? = nil,
        priority: Int? = nil,
        sourceAvailable: Bool? = nil,
        mint: MintRefDTO? = nil,
        trainingConfiguration: NamedRefDTO? = nil,
        parallelizationSettings: ParallelizationSettingsDTO? = nil
    ) {
        self.id = id
        self.status = status
        self.dataset = dataset
        self.alignment = alignment
        self.creatorId = creatorId
        self.creator = creator
        self.comment = comment
        self.rangeStart = rangeStart
        self.rangeEnd = rangeEnd
        self.rangeStride = rangeStride
        self.lastValidFrame = lastValidFrame
        self.childrenCount = childrenCount
        self.childProgress = childProgress
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.poolQueue = poolQueue
        self.priority = priority
        self.sourceAvailable = sourceAvailable
        self.mint = mint
        self.trainingConfiguration = trainingConfiguration
        self.parallelizationSettings = parallelizationSettings
    }
}

public struct DatasetRefDTO: Codable, Sendable, Equatable {
    public let id: String
    public let name: String
    public let datasetGroup: NamedRefDTO?

    public init(id: String, name: String, datasetGroup: NamedRefDTO? = nil) {
        self.id = id
        self.name = name
        self.datasetGroup = datasetGroup
    }
}

public struct NamedRefDTO: Codable, Sendable, Equatable {
    public let id: String
    public let name: String

    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }
}

public struct CreatorRefDTO: Codable, Sendable, Equatable {
    public let id: String?
    public let username: String?
    public let email: String?

    public init(id: String? = nil, username: String? = nil, email: String? = nil) {
        self.id = id
        self.username = username
        self.email = email
    }
}

public struct MintRefDTO: Codable, Sendable, Equatable {
    public let id: String

    public init(id: String) {
        self.id = id
    }
}

public struct ParallelizationSettingsDTO: Codable, Sendable, Equatable {
    public let targetFramesCountPerSegment: Int?
    public let maxVmCount: Int?

    public init(targetFramesCountPerSegment: Int? = nil, maxVmCount: Int? = nil) {
        self.targetFramesCountPerSegment = targetFramesCountPerSegment
        self.maxVmCount = maxVmCount
    }
}

public struct ChildProgressDTO: Codable, Sendable, Equatable, Identifiable {
    public let id: String
    public let rangeStart: Int?
    public let rangeEnd: Int?
    public let rangeStride: Int?
    public let status: String
    public let lastValidFrame: Int?
    public let retryRootSegmentId: String?
    public let attemptNumber: Int?

    public init(
        id: String,
        rangeStart: Int? = nil,
        rangeEnd: Int? = nil,
        rangeStride: Int? = nil,
        status: String,
        lastValidFrame: Int? = nil,
        retryRootSegmentId: String? = nil,
        attemptNumber: Int? = nil
    ) {
        self.id = id
        self.rangeStart = rangeStart
        self.rangeEnd = rangeEnd
        self.rangeStride = rangeStride
        self.status = status
        self.lastValidFrame = lastValidFrame
        self.retryRootSegmentId = retryRootSegmentId
        self.attemptNumber = attemptNumber
    }
}

public struct DatasetGroupFilterOptionDTO: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let name: String
    public let datasets: [DatasetFilterItemDTO]?

    public init(id: String, name: String, datasets: [DatasetFilterItemDTO]? = nil) {
        self.id = id
        self.name = name
        self.datasets = datasets
    }
}

public struct DatasetFilterItemDTO: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let name: String
    public let archived: Bool?

    public init(id: String, name: String, archived: Bool? = nil) {
        self.id = id
        self.name = name
        self.archived = archived
    }
}

public struct OrganizationCreditsDTO: Codable, Sendable, Equatable {
    public let id: String?
    public let organization: NamedRefDTO?
    public let creditsBalance: Double
    public let heldCreditsBalance: Double
    public let updatedAt: String?

    public init(
        id: String? = nil,
        organization: NamedRefDTO? = nil,
        creditsBalance: Double,
        heldCreditsBalance: Double,
        updatedAt: String? = nil
    ) {
        self.id = id
        self.organization = organization
        self.creditsBalance = creditsBalance
        self.heldCreditsBalance = heldCreditsBalance
        self.updatedAt = updatedAt
    }
}

public struct DatasetGroupDetailDTO: Codable, Sendable, Identifiable {
    public let id: String
    public let name: String
    public let datasets: [DatasetDetailDTO]?

    public init(id: String, name: String, datasets: [DatasetDetailDTO]? = nil) {
        self.id = id
        self.name = name
        self.datasets = datasets
    }
}

public struct DatasetDetailDTO: Codable, Sendable, Identifiable {
    public let id: String
    public let name: String
    public let status: String?
    public let comment: String?
    public let alignmentCount: Int?
    public let numberOfFrames: Int?
    public let fps: Double?
    public let currentVideoPreviewDataFlowRunStatus: String?
    public let currentWhiteBalanceDataFlowRunStatus: String?
    public let currentDatasetConversionDataFlowRunStatus: String?
    public let lastUpdatedAt: String?
    public let creator: CreatorRefDTO?

    public init(
        id: String,
        name: String,
        status: String? = nil,
        comment: String? = nil,
        alignmentCount: Int? = nil,
        numberOfFrames: Int? = nil,
        fps: Double? = nil,
        currentVideoPreviewDataFlowRunStatus: String? = nil,
        currentWhiteBalanceDataFlowRunStatus: String? = nil,
        currentDatasetConversionDataFlowRunStatus: String? = nil,
        lastUpdatedAt: String? = nil,
        creator: CreatorRefDTO? = nil
    ) {
        self.id = id
        self.name = name
        self.status = status
        self.comment = comment
        self.alignmentCount = alignmentCount
        self.numberOfFrames = numberOfFrames
        self.fps = fps
        self.currentVideoPreviewDataFlowRunStatus = currentVideoPreviewDataFlowRunStatus
        self.currentWhiteBalanceDataFlowRunStatus = currentWhiteBalanceDataFlowRunStatus
        self.currentDatasetConversionDataFlowRunStatus = currentDatasetConversionDataFlowRunStatus
        self.lastUpdatedAt = lastUpdatedAt
        self.creator = creator
    }
}

public struct AlignmentDetailDTO: Codable, Sendable, Identifiable {
    public let id: String
    public let name: String?
    public let status: String?
    public let type: String?
    public let dataFlow: DataFlowRefDTO?
    public let creator: CreatorRefDTO?
    public let createdAt: String?
    public let lastUpdatedAt: String?
    public let streams: AlignmentStreamsDTO?

    public init(
        id: String,
        name: String? = nil,
        status: String? = nil,
        type: String? = nil,
        dataFlow: DataFlowRefDTO? = nil,
        creator: CreatorRefDTO? = nil,
        createdAt: String? = nil,
        lastUpdatedAt: String? = nil,
        streams: AlignmentStreamsDTO? = nil
    ) {
        self.id = id
        self.name = name
        self.status = status
        self.type = type
        self.dataFlow = dataFlow
        self.creator = creator
        self.createdAt = createdAt
        self.lastUpdatedAt = lastUpdatedAt
        self.streams = streams
    }
}

public struct DataFlowRefDTO: Codable, Sendable, Equatable {
    public let id: String?
    public let name: String?

    public init(id: String? = nil, name: String? = nil) {
        self.id = id
        self.name = name
    }
}

public struct AlignmentStreamsDTO: Codable, Sendable, Equatable {
    public let matchedStreams: [String]?

    public init(matchedStreams: [String]? = nil) {
        self.matchedStreams = matchedStreams
    }
}
