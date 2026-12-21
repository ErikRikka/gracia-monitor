import SwiftUI
import GraciaMonitorCore

enum Theme {
    static let background = Color(hex: 0x0B0D10)
    static let surface = Color(hex: 0x111419)
    static let card = Color(hex: 0x161A22)
    static let cardHover = Color(hex: 0x1C212B)
    static let border = Color(hex: 0x262C38)
    static let borderStrong = Color(hex: 0x343C4D)
    static let textPrimary = Color(hex: 0xF3F4F6)
    static let textSecondary = Color(hex: 0x9CA3AF)
    static let textMuted = Color(hex: 0x6B7280)

    static let statusDone = Color(hex: 0x22C55E)
    static let statusRunning = Color(hex: 0x3B82F6)
    static let statusFailed = Color(hex: 0xEF4444)
    static let statusQueued = Color(hex: 0x6B7280)
    static let statusCancelled = Color(hex: 0x4B5563)
    static let warning = Color(hex: 0xF59E0B)

    static func color(for status: EffectiveStatus) -> Color {
        switch status {
        case .successful: return statusDone
        case .inProgress: return statusRunning
        case .failed: return statusFailed
        case .queued: return statusQueued
        case .cancelled: return statusCancelled
        }
    }

    static func color(forRawStatus raw: String?) -> Color {
        switch raw?.uppercased() {
        case "SUCCESSFUL", "COMPLETED", "DONE":
            return statusDone
        case "IN_PROGRESS", "RUNNING", "PROCESSING":
            return statusRunning
        case "FAILED", "ERROR", "DELETING_FAILED":
            return statusFailed
        case "QUEUED", "INITIALIZED", "PENDING":
            return statusQueued
        default:
            return statusCancelled
        }
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}

struct TabularMonoModifier: ViewModifier {
    let size: CGFloat
    let weight: Font.Weight

    func body(content: Content) -> some View {
        content
            .font(.system(size: size, weight: weight, design: .monospaced))
            .monospacedDigit()
    }
}

extension View {
    func tabularMono(size: CGFloat = 11, weight: Font.Weight = .regular) -> some View {
        modifier(TabularMonoModifier(size: size, weight: weight))
    }
}
