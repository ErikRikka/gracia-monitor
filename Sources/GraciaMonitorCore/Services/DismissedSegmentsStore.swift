import Foundation

public struct DismissedSegmentRecord: Codable, Sendable, Equatable {
    public let segmentId: String
    public let statusRaw: String
    public let updatedAtEpoch: TimeInterval?
    public let dismissedAt: Date

    public init(item: SegmentItem, dismissedAt: Date = Date()) {
        self.segmentId = item.id
        self.statusRaw = item.status.rawValue
        self.updatedAtEpoch = item.updatedAt?.timeIntervalSince1970
        self.dismissedAt = dismissedAt
    }

    public init(segmentId: String, statusRaw: String, updatedAtEpoch: TimeInterval?, dismissedAt: Date = Date()) {
        self.segmentId = segmentId
        self.statusRaw = statusRaw
        self.updatedAtEpoch = updatedAtEpoch
        self.dismissedAt = dismissedAt
    }

    public func matches(_ item: SegmentItem) -> Bool {
        guard item.id == segmentId, item.status.rawValue == statusRaw else {
            return false
        }
        switch (updatedAtEpoch, item.updatedAt?.timeIntervalSince1970) {
        case (nil, nil):
            return true
        case let (lhs?, rhs?):
            return abs(lhs - rhs) < 1.0
        default:
            return false
        }
    }
}

public final class DismissedSegmentsStore: @unchecked Sendable {
    private let defaults: UserDefaults
    private let key = "com.erikrikka.gracia-monitor.dismissed-segments"
    private let lock = NSLock()
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func loadAll() -> [String: DismissedSegmentRecord] {
        lock.lock()
        defer { lock.unlock() }
        return loadLocked()
    }

    @discardableResult
    public func dismiss(_ item: SegmentItem, now: Date = Date()) -> [String: DismissedSegmentRecord] {
        dismiss([item], now: now)
    }

    @discardableResult
    public func dismiss(_ items: [SegmentItem], now: Date = Date()) -> [String: DismissedSegmentRecord] {
        lock.lock()
        defer { lock.unlock() }
        var all = loadLocked()
        for item in items {
            all[item.id] = DismissedSegmentRecord(item: item, dismissedAt: now)
        }
        saveLocked(all)
        return all
    }

    @discardableResult
    public func restore(segmentId: String) -> [String: DismissedSegmentRecord] {
        lock.lock()
        defer { lock.unlock() }
        var all = loadLocked()
        all.removeValue(forKey: segmentId)
        saveLocked(all)
        return all
    }

    @discardableResult
    public func restoreAll() -> [String: DismissedSegmentRecord] {
        lock.lock()
        defer { lock.unlock() }
        defaults.removeObject(forKey: key)
        return [:]
    }

    public func saveAll(_ records: [String: DismissedSegmentRecord]) {
        lock.lock()
        defer { lock.unlock() }
        saveLocked(records)
    }

    private func loadLocked() -> [String: DismissedSegmentRecord] {
        guard let data = defaults.data(forKey: key) else { return [:] }
        return (try? decoder.decode([String: DismissedSegmentRecord].self, from: data)) ?? [:]
    }

    private func saveLocked(_ records: [String: DismissedSegmentRecord]) {
        if records.isEmpty {
            defaults.removeObject(forKey: key)
            return
        }
        if let data = try? encoder.encode(records) {
            defaults.set(data, forKey: key)
        }
    }
}
