import Foundation

public enum DateFormatting {
    private static let isoWithFractional: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    private static let isoBasic: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()

    private static let localTimeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.timeZone = .current
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    private static let localTimeWithSecondsFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.timeZone = .current
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.dateFormat = "HH:mm:ss"
        return formatter
    }()

    private static let localDayTimeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.timeZone = .current
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.dateFormat = "d MMM, HH:mm"
        return formatter
    }()

    private static let timestampPrefixRegex = try? NSRegularExpression(
        pattern: #"^\d{4}-\d{2}-\d{2}-\d{6}\s+"#
    )

    public static func parseUTC(_ raw: String?) -> Date? {
        guard let raw, !raw.isEmpty else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)

        let normalized: String
        if trimmed.hasSuffix("Z") || trimmed.range(of: #"[+-]\d{2}:\d{2}$"#, options: .regularExpression) != nil {
            normalized = trimmed
        } else {
            normalized = trimmed + "Z"
        }

        if let date = isoWithFractional.date(from: normalized) {
            return date
        }

        if let dotIndex = normalized.firstIndex(of: "."),
           let tzIndex = normalized[dotIndex...].firstIndex(where: { $0 == "Z" || $0 == "+" || $0 == "-" }) {
            let prefix = normalized[..<dotIndex]
            let fractional = normalized[normalized.index(after: dotIndex)..<tzIndex]
            let suffix = normalized[tzIndex...]
            let clamped = String(fractional.prefix(3))
            let padded = clamped.padding(toLength: 3, withPad: "0", startingAt: 0)
            let candidate = "\(prefix).\(padded)\(suffix)"
            if let date = isoWithFractional.date(from: candidate) {
                return date
            }
        }

        return isoBasic.date(from: normalized)
    }

    private static let localDayTimeFormatterEN: DateFormatter = {
        let formatter = DateFormatter()
        formatter.timeZone = .current
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "d MMM, HH:mm"
        return formatter
    }()

    public static func formatLocalShort(
        _ date: Date?,
        now: Date = Date(),
        calendar: Calendar = .current,
        language: ResolvedLanguage = .ru
    ) -> String {
        guard let date else { return "—" }
        if calendar.isDate(date, inSameDayAs: now) {
            return localTimeFormatter.string(from: date)
        }
        return (language == .ru ? localDayTimeFormatter : localDayTimeFormatterEN).string(from: date)
    }

    public static func formatLocalTimestamp(_ date: Date?) -> String {
        guard let date else { return "—" }
        return localTimeWithSecondsFormatter.string(from: date)
    }

    public static func formatFrameRange(start: Int?, end: Int?, stride: Int?) -> String {
        guard let start, let end else { return "—" }
        if let stride, stride > 1 {
            return "\(start)-\(end):\(stride)"
        }
        return "\(start)-\(end)"
    }

    public static func shortDatasetName(_ fullName: String) -> String {
        guard let regex = timestampPrefixRegex else { return fullName }
        let range = NSRange(fullName.startIndex..., in: fullName)
        return regex.stringByReplacingMatches(in: fullName, range: range, withTemplate: "")
    }

    public static func formatCredits(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = " "
        formatter.decimalSeparator = "."
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = value.rounded() == value ? 0 : 1
        return formatter.string(from: NSNumber(value: value)) ?? String(format: "%.0f", value)
    }

    public static func formatElapsed(_ seconds: TimeInterval, language: ResolvedLanguage = .en) -> String {
        let clamped = max(0, seconds)
        if clamped < 60 {
            return language == .ru ? "<1м" : "<1m"
        }
        if clamped < 3600 {
            let mins = Int(clamped / 60)
            return language == .ru ? "\(mins)м" : "\(mins)m"
        }
        let hours = Int(clamped / 3600)
        let mins = Int((clamped.truncatingRemainder(dividingBy: 3600)) / 60)
        if mins == 0 {
            return language == .ru ? "\(hours)ч" : "\(hours)h"
        }
        return language == .ru ? "\(hours)ч \(mins)м" : "\(hours)h \(mins)m"
    }

    public static func formatETA(_ seconds: TimeInterval, language: ResolvedLanguage = .en) -> String {
        let mins = max(1, Int((max(0, seconds) / 60).rounded()))
        if mins < 60 {
            return language == .ru ? "~\(mins)м" : "~\(mins)m"
        }
        let hours = mins / 60
        let remMins = mins % 60
        if remMins == 0 {
            return language == .ru ? "~\(hours)ч" : "~\(hours)h"
        }
        return language == .ru ? "~\(hours)ч \(remMins)м" : "~\(hours)h \(remMins)m"
    }
}
