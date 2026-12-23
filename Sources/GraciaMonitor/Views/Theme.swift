import SwiftUI
import GraciaMonitorCore

enum Theme {
    // Exact Ghost Finder "Darkroom Light Table" neutral ladder
    static let ground = Color(hex: 0x0A0A0A)
    static let rail = Color(hex: 0x0D0D0E)
    static let well = Color(hex: 0x111114)
    static let panel = Color(hex: 0x141416)
    static let surface = Color(hex: 0x1A1A1D)
    static let raised = Color(hex: 0x212126)
    static let line = Color(hex: 0x26262C)
    static let lineStrong = Color(hex: 0x34343C)
    static let ink = Color(hex: 0xF4F4F5)
    static let muted = Color(hex: 0x8A8A94)
    static let dim = Color(hex: 0x5A5A64)

    // Backwards-compatible aliases
    static let background = ground
    static let card = surface
    static let cardHover = raised
    static let border = line
    static let borderStrong = lineStrong
    static let textPrimary = ink
    static let textSecondary = muted
    static let textMuted = dim

    // Signature Ghost Finder accents
    static let magenta = Color(hex: 0xFF2D92)
    static let magentaMid = Color(hex: 0xD4157D)
    static let magentaDeep = Color(hex: 0x7C0F4D)
    static let flagAmber = Color(hex: 0xFFB020)
    static let errorRed = Color(hex: 0xFF5F57)
    static let okGreen = Color(hex: 0x54D18A)
    static let runningBlue = Color(hex: 0x4C9AFF)

    // Status mappings
    static let statusDone = okGreen
    static let statusRunning = runningBlue
    static let statusFailed = errorRed
    static let statusQueued = muted
    static let statusCancelled = dim
    static let warning = flagAmber

    static let magentaGradient = LinearGradient(
        colors: [Color(hex: 0x690C41), magentaMid, magenta],
        startPoint: .leading,
        endPoint: .trailing
    )

    static let railActiveFill = magentaDeep.opacity(0.42)

    static let motion = Animation.timingCurve(0.32, 0.72, 0, 1, duration: 0.24)

    static func color(for status: EffectiveStatus) -> Color {
        switch status {
        case .successful: return statusDone
        case .inProgress: return statusRunning
        case .failed: return statusFailed
        case .queued: return statusQueued
        case .cancelled: return statusCancelled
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
            .font(FontLoader.mono(size: size, weight: weight))
            .monospacedDigit()
    }
}

extension View {
    func tabularMono(size: CGFloat = 11, weight: Font.Weight = .regular) -> some View {
        modifier(TabularMonoModifier(size: size, weight: weight))
    }
}

struct MagentaPrimaryButtonStyle: ButtonStyle {
    var height: CGFloat = 34

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(.white)
            .padding(.leading, 14)
            .padding(.trailing, 5)
            .frame(height: height)
            .background(
                Capsule(style: .continuous)
                    .fill(Theme.magentaGradient)
                    .brightness(configuration.isPressed ? -0.06 : 0)
            )
            .contentShape(Capsule(style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .animation(Theme.motion, value: configuration.isPressed)
    }
}

struct GhostControlButtonStyle: ButtonStyle {
    var height: CGFloat = 32

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11.5, weight: .medium))
            .foregroundColor(Theme.ink)
            .padding(.horizontal, 11)
            .frame(height: height)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(configuration.isPressed ? Theme.surface : Theme.raised.opacity(0.65))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .stroke(configuration.isPressed ? Theme.lineStrong : Theme.line, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.985 : 1.0)
            .animation(Theme.motion, value: configuration.isPressed)
    }
}

struct DarkroomCheckboxStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(spacing: 7) {
                ZStack {
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(configuration.isOn ? Theme.magenta : Theme.surface)
                        .frame(width: 15, height: 15)
                        .overlay(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .stroke(configuration.isOn ? Theme.magenta : Theme.lineStrong, lineWidth: 1)
                        )

                    if configuration.isOn {
                        CheckmarkShape()
                            .stroke(Color.white, style: StrokeStyle(lineWidth: 1.7, lineCap: .round, lineJoin: .round))
                            .frame(width: 10, height: 10)
                    }
                }

                configuration.label
            }
            .padding(.vertical, 3)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contentShape(Rectangle())
    }
}

struct DarkroomPillToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            withAnimation(Theme.motion) {
                configuration.isOn.toggle()
            }
        } label: {
            HStack(spacing: 8) {
                configuration.label
                Spacer(minLength: 8)
                ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                    Capsule(style: .continuous)
                        .fill(configuration.isOn ? Theme.magenta : Color(hex: 0x262630))
                        .frame(width: 34, height: 18)
                        .overlay(
                            Capsule(style: .continuous)
                                .stroke(Color.white.opacity(configuration.isOn ? 0.14 : 0.06), lineWidth: 1)
                        )
                    Circle()
                        .fill(Color.white)
                        .frame(width: 14, height: 14)
                        .padding(2)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contentShape(Rectangle())
    }
}
