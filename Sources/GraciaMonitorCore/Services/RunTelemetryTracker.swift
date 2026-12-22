import Foundation

public struct RunTiming: Sendable, Equatable {
    public let elapsedSeconds: TimeInterval?
    public let etaSeconds: TimeInterval?

    public init(elapsedSeconds: TimeInterval?, etaSeconds: TimeInterval?) {
        self.elapsedSeconds = elapsedSeconds
        self.etaSeconds = etaSeconds
    }
}

public final class RunTelemetryTracker {
    private struct ProgressSample {
        let timestamp: Date
        let completedFrames: Int
    }

    private let windowSeconds: TimeInterval
    private let minObservationSeconds: TimeInterval
    private let maxReasonableETASeconds: TimeInterval

    private var lastStatus: [String: EffectiveStatus] = [:]
    private var observedStartedAt: [String: Date] = [:]
    private var samples: [String: [ProgressSample]] = [:]

    public init(
        windowSeconds: TimeInterval = 20 * 60,
        minObservationSeconds: TimeInterval = 45,
        maxReasonableETASeconds: TimeInterval = 72 * 3600
    ) {
        self.windowSeconds = windowSeconds
        self.minObservationSeconds = minObservationSeconds
        self.maxReasonableETASeconds = maxReasonableETASeconds
    }

    public static func frameProgress(for item: SegmentItem) -> (completed: Int, total: Int) {
        if !item.chunks.effectiveChunks.isEmpty {
            var completed = 0
            var total = 0

            for chunk in item.chunks.effectiveChunks {
                let span: Int
                if let start = chunk.rangeStart, let end = chunk.rangeEnd, end > start {
                    span = end - start
                } else {
                    span = 1
                }
                total += span

                switch chunk.status.uppercased() {
                case "SUCCESSFUL":
                    completed += span
                case "IN_PROGRESS":
                    if let start = chunk.rangeStart,
                       let end = chunk.rangeEnd,
                       end > start,
                       let last = chunk.lastValidFrame {
                        completed += min(span, max(0, last - start))
                    }
                default:
                    break
                }
            }

            let unmaterialized = item.chunks.totalChunks - item.chunks.effectiveChunks.count
            if unmaterialized > 0 {
                let averageSpan = max(1, Int((Double(total) / Double(item.chunks.effectiveChunks.count)).rounded()))
                total += unmaterialized * averageSpan
            }

            return (completed, total)
        }

        if let start = item.rangeStart, let end = item.rangeEnd, end > start {
            let span = end - start
            switch item.status {
            case .successful:
                return (span, span)
            case .inProgress:
                if let last = item.lastValidFrame {
                    return (min(span, max(0, last - start)), span)
                }
                return (0, span)
            default:
                return (0, span)
            }
        }

        return (0, 0)
    }

    public func ingest(segments: [SegmentItem], now: Date = Date()) {
        let presentIds = Set(segments.map(\.id))
        lastStatus = lastStatus.filter { presentIds.contains($0.key) }
        observedStartedAt = observedStartedAt.filter { presentIds.contains($0.key) }
        samples = samples.filter { presentIds.contains($0.key) }

        let cutoff = now.addingTimeInterval(-windowSeconds)

        for item in segments {
            let previousStatus = lastStatus[item.id]

            if item.status == .inProgress {
                if previousStatus == .queued {
                    observedStartedAt[item.id] = now
                }

                let (completed, total) = Self.frameProgress(for: item)
                if total > 0 {
                    var history = samples[item.id] ?? []
                    if let last = history.last {
                        if completed < last.completedFrames {
                            history = [ProgressSample(timestamp: now, completedFrames: completed)]
                        } else if completed > last.completedFrames {
                            history.append(ProgressSample(timestamp: now, completedFrames: completed))
                        }
                    } else {
                        history = [ProgressSample(timestamp: now, completedFrames: completed)]
                    }

                    if let latest = history.last {
                        let inWindow = history.filter { $0.timestamp >= cutoff }
                        if inWindow.contains(where: { $0.completedFrames < latest.completedFrames }) {
                            history = inWindow
                        } else if let anchor = history.last(where: { $0.completedFrames < latest.completedFrames }) {
                            history = [anchor] + inWindow
                        } else {
                            history = inWindow.isEmpty ? [latest] : inWindow
                        }
                    }

                    samples[item.id] = history
                } else {
                    samples.removeValue(forKey: item.id)
                }
            } else {
                samples.removeValue(forKey: item.id)
                observedStartedAt.removeValue(forKey: item.id)
            }

            lastStatus[item.id] = item.status
        }
    }

    public func timing(
        for item: SegmentItem,
        now: Date = Date(),
        stalledThresholdSeconds: TimeInterval = 45 * 60
    ) -> RunTiming {
        guard item.status == .inProgress else {
            return RunTiming(elapsedSeconds: nil, etaSeconds: nil)
        }

        let startDate = observedStartedAt[item.id] ?? item.createdAt
        let elapsed = startDate.map { max(0, now.timeIntervalSince($0)) }

        guard !item.isStalled(now: now, thresholdSeconds: stalledThresholdSeconds) else {
            return RunTiming(elapsedSeconds: elapsed, etaSeconds: nil)
        }

        let (completed, total) = Self.frameProgress(for: item)
        let remaining = total - completed
        guard total > 0, remaining > 0 else {
            return RunTiming(elapsedSeconds: elapsed, etaSeconds: nil)
        }

        guard let history = samples[item.id],
              let anchor = history.first(where: { $0.completedFrames < completed }) else {
            return RunTiming(elapsedSeconds: elapsed, etaSeconds: nil)
        }

        let deltaFrames = completed - anchor.completedFrames
        let observedDuration = now.timeIntervalSince(anchor.timestamp)
        guard deltaFrames > 0,
              observedDuration >= minObservationSeconds,
              deltaFrames >= 10 || (Double(deltaFrames) / Double(total)) >= 0.005 else {
            return RunTiming(elapsedSeconds: elapsed, etaSeconds: nil)
        }

        let rate = Double(deltaFrames) / observedDuration
        guard rate > 0 else {
            return RunTiming(elapsedSeconds: elapsed, etaSeconds: nil)
        }

        let rawETA = Double(remaining) / rate
        guard rawETA.isFinite, rawETA > 0, rawETA <= maxReasonableETASeconds else {
            return RunTiming(elapsedSeconds: elapsed, etaSeconds: nil)
        }

        return RunTiming(elapsedSeconds: elapsed, etaSeconds: rawETA)
    }

    public func reset() {
        lastStatus.removeAll()
        observedStartedAt.removeAll()
        samples.removeAll()
    }
}
