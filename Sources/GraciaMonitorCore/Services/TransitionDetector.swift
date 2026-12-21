import Foundation

public struct StatusTransition: Sendable, Equatable {
    public let segment: SegmentItem
    public let previousStatus: EffectiveStatus?
    public let newStatus: EffectiveStatus

    public init(segment: SegmentItem, previousStatus: EffectiveStatus?, newStatus: EffectiveStatus) {
        self.segment = segment
        self.previousStatus = previousStatus
        self.newStatus = newStatus
    }
}

public final class TransitionDetector: @unchecked Sendable {
    private var previousStates: [String: EffectiveStatus] = [:]
    private var hasSeeded = false

    public init() {}

    public func reset() {
        previousStates.removeAll()
        hasSeeded = false
    }

    public func process(segments: [SegmentItem]) -> [StatusTransition] {
        var currentStates: [String: EffectiveStatus] = [:]
        currentStates.reserveCapacity(segments.count)
        for segment in segments {
            currentStates[segment.id] = segment.status
        }

        guard hasSeeded else {
            previousStates = currentStates
            hasSeeded = true
            return []
        }

        var transitions: [StatusTransition] = []

        for segment in segments {
            let newStatus = segment.status
            let oldStatus = previousStates[segment.id]

            if let oldStatus {
                if !oldStatus.isTerminal && (newStatus == .failed || newStatus == .successful) {
                    transitions.append(
                        StatusTransition(segment: segment, previousStatus: oldStatus, newStatus: newStatus)
                    )
                }
            } else if newStatus == .failed {
                transitions.append(
                    StatusTransition(segment: segment, previousStatus: nil, newStatus: newStatus)
                )
            }
        }

        for (id, status) in currentStates {
            previousStates[id] = status
        }

        return transitions
    }
}
