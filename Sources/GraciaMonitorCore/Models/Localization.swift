import Foundation

public enum AppLanguage: String, CaseIterable, Sendable, Identifiable {
    case system
    case ru
    case en

    public var id: String { rawValue }

    public var resolved: ResolvedLanguage {
        switch self {
        case .ru:
            return .ru
        case .en:
            return .en
        case .system:
            let preferred = Locale.preferredLanguages.first?.lowercased() ?? "en"
            return preferred.hasPrefix("ru") ? .ru : .en
        }
    }

    public func menuLabel(in lang: ResolvedLanguage) -> String {
        switch self {
        case .system: return lang == .ru ? "Авто (система)" : "Auto (System)"
        case .ru: return "Русский"
        case .en: return "English"
        }
    }
}

public enum ResolvedLanguage: String, Sendable {
    case ru
    case en

    public var localeIdentifier: String {
        self == .ru ? "ru_RU" : "en_US_POSIX"
    }
}

public extension EffectiveStatus {
    func title(in lang: ResolvedLanguage) -> String {
        switch (self, lang) {
        case (.inProgress, .ru): return "В работе"
        case (.inProgress, .en): return "Running"
        case (.queued, .ru): return "В очереди"
        case (.queued, .en): return "Queued"
        case (.failed, .ru): return "Ошибка"
        case (.failed, .en): return "Failed"
        case (.successful, .ru): return "Готово"
        case (.successful, .en): return "Done"
        case (.cancelled, .ru): return "Отменён"
        case (.cancelled, .en): return "Cancelled"
        }
    }
}

public enum L10n {
    public static func failedChunks(_ count: Int, in lang: ResolvedLanguage) -> String {
        lang == .ru ? "Упавших чанков: \(count)" : "Failed chunks: \(count)"
    }

    public static func poolQueueWarning(in lang: ResolvedLanguage) -> String {
        lang == .ru ? "В пуле ожидания" : "In pool queue"
    }

    public static func stalledWarning(minutes: Int, in lang: ResolvedLanguage) -> String {
        if minutes < 60 {
            return lang == .ru ? "Завис \(minutes) мин" : "Stalled \(minutes)m"
        }
        if minutes < 48 * 60 {
            let hours = minutes / 60
            return lang == .ru ? "Завис \(hours) ч" : "Stalled \(hours)h"
        }
        let days = minutes / (24 * 60)
        return lang == .ru ? "Завис \(days) дн" : "Stalled \(days)d"
    }

    public static func stalledThresholdLabel(_ minutes: Int, in lang: ResolvedLanguage) -> String {
        if minutes < 60 {
            return lang == .ru ? "\(minutes) м" : "\(minutes)m"
        }
        let hours = minutes / 60
        return lang == .ru ? "\(hours) ч" : "\(hours)h"
    }

    public static func refreshIntervalLabel(_ seconds: Int, in lang: ResolvedLanguage) -> String {
        if seconds <= 0 {
            return lang == .ru ? "Пауза" : "Paused"
        }
        return lang == .ru ? "\(seconds) с" : "\(seconds)s"
    }

    public static func autoWarning(
        for item: SegmentItem,
        in lang: ResolvedLanguage,
        now: Date = Date(),
        stalledThresholdSeconds: TimeInterval = 45 * 60
    ) -> String? {
        if (item.status == .inProgress || item.status == .queued) && item.chunks.failedChunks > 0 {
            return failedChunks(item.chunks.failedChunks, in: lang)
        }
        if let mins = item.stalledMinutes(now: now, thresholdSeconds: stalledThresholdSeconds) {
            return stalledWarning(minutes: mins, in: lang)
        }
        if item.poolQueue && item.status == .queued {
            return poolQueueWarning(in: lang)
        }
        return nil
    }
}
