import Foundation

public final class NotesStore: @unchecked Sendable {
    private let defaults: UserDefaults
    private let key = "com.erikrikka.gracia-monitor.segment-notes"
    private let lock = NSLock()

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func loadAll() -> [String: String] {
        lock.lock()
        defer { lock.unlock() }
        return defaults.dictionary(forKey: key) as? [String: String] ?? [:]
    }

    public func setNote(_ note: String, for segmentId: String) {
        lock.lock()
        defer { lock.unlock() }
        var all = defaults.dictionary(forKey: key) as? [String: String] ?? [:]
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            all.removeValue(forKey: segmentId)
        } else {
            all[segmentId] = trimmed
        }
        defaults.set(all, forKey: key)
    }
}
