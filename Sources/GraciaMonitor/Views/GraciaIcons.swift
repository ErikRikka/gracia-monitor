import AppKit
import SwiftUI
import GraciaMonitorCore

enum MenuBarIconFactory {
    static let normalIcon: NSImage = makeIcon(hasAlert: false)
    static let alertIcon: NSImage = makeIcon(hasAlert: true)

    static func icon(hasAlert: Bool) -> NSImage {
        hasAlert ? alertIcon : normalIcon
    }

    private static func makeIcon(hasAlert: Bool) -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size, flipped: false) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.setAllowsAntialiasing(true)
            ctx.setShouldAntialias(true)

            let center = CGPoint(x: 9.0, y: 9.0)

            // Outer unified Gracia diamond silhouette + hollow visor aperture (even-odd)
            let diamondSide: CGFloat = 11.8
            let diamondRadius: CGFloat = 3.55
            let baseRect = CGRect(x: -diamondSide / 2, y: -diamondSide / 2, width: diamondSide, height: diamondSide)
            let diamondBase = CGPath(
                roundedRect: baseRect,
                cornerWidth: diamondRadius,
                cornerHeight: diamondRadius,
                transform: nil
            )
            var transform = CGAffineTransform(translationX: center.x, y: center.y).rotated(by: .pi / 4)
            let diamondPath = diamondBase.copy(using: &transform)!

            let visorW: CGFloat = 12.6
            let visorH: CGFloat = 5.4
            let visorRect = CGRect(x: center.x - visorW / 2, y: center.y - visorH / 2, width: visorW, height: visorH)
            let visorPath = CGPath(
                roundedRect: visorRect,
                cornerWidth: visorH / 2,
                cornerHeight: visorH / 2,
                transform: nil
            )

            ctx.setFillColor(NSColor.black.cgColor)
            ctx.addPath(diamondPath)
            ctx.addPath(visorPath)
            ctx.fillPath(using: .evenOdd)

            // 3 crisp miniature vertical telemetry chunk pills centered inside the visor
            let count = 3
            let pillW: CGFloat = 1.65
            let pillH: CGFloat = 3.1
            let gap: CGFloat = 1.15
            let totalW = CGFloat(count) * pillW + CGFloat(count - 1) * gap
            let startX = center.x - totalW / 2
            let pillY = center.y - pillH / 2

            for i in 0..<count {
                let x = startX + CGFloat(i) * (pillW + gap)
                let pRect = CGRect(x: x, y: pillY, width: pillW, height: pillH)
                let pPath = CGPath(roundedRect: pRect, cornerWidth: 0.65, cornerHeight: 0.65, transform: nil)
                ctx.addPath(pPath)
                ctx.fillPath()
            }

            // Optional small corner alert dot in top-right negative space (Y-up coords)
            if hasAlert {
                let dotDiameter: CGFloat = 3.8
                let dotRect = CGRect(
                    x: 15.4 - dotDiameter / 2,
                    y: 15.2 - dotDiameter / 2,
                    width: dotDiameter,
                    height: dotDiameter
                )
                ctx.fillEllipse(in: dotRect)
            }

            return true
        }
        image.isTemplate = true
        return image
    }
}

private struct VisorSheenShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX - rect.width * 0.05, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX + rect.width * 0.11, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX - rect.width * 0.07, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX - rect.width * 0.05, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

enum MonitorLogoStyle {
    case monochrome
    case appIcon
}

struct MonitorLogoMark: View {
    var size: CGFloat = 32
    var style: MonitorLogoStyle = .monochrome

    var body: some View {
        switch style {
        case .monochrome:
            monochromeMark
        case .appIcon:
            appIconMark
        }
    }

    private var monochromeMark: some View {
        // Option 01: quiet brushed monochrome Gracia silhouette without outer tile
        let diamondSide = size * 0.72
        let diamondRadius = size * 0.216
        let visorW = size * 0.77
        let visorH = size * 0.31
        let pillW = visorW * 0.125
        let pillH = visorH * 0.54
        let gap = visorW * 0.085

        return ZStack {
            RoundedRectangle(cornerRadius: diamondRadius, style: .circular)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: 0xA2A8B8), Color(hex: 0x747A8A)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: diamondRadius, style: .circular)
                        .stroke(
                            LinearGradient(
                                colors: [Color.white.opacity(0.22), Color.clear],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: max(0.65, size * 0.02)
                        )
                )
                .frame(width: diamondSide, height: diamondSide)
                .rotationEffect(.degrees(45))

            Capsule(style: .circular)
                .fill(Color(hex: 0x111217))
                .frame(width: visorW, height: visorH)

            HStack(spacing: gap) {
                pill(Color(hex: 0x8E95A6), Color(hex: 0x686E7D), width: pillW, height: pillH)
                pill(Color(hex: 0x8E95A6), Color(hex: 0x686E7D), width: pillW, height: pillH)
                pill(Color(hex: 0x8E95A6), Color(hex: 0x686E7D), width: pillW, height: pillH)
            }
        }
        .frame(width: size, height: size)
    }

    private var appIconMark: some View {
        // Variant 06 ("Matte Pearl-Platinum Ceramic + Glossy Dark Visor") locked to Gracia.app ratios
        let squircleRadius = size * 0.225
        let diamondSide = size * (612.4 / 824.0)
        let diamondRadius = size * (183.5 / 824.0)
        let visorW = size * (657.0 / 824.0)
        let visorH = size * (264.0 / 824.0)
        let useFivePills = size >= 32
        let pillW = visorW * (useFivePills ? 0.112 : 0.135)
        let pillH = visorH * 0.56
        let gap = visorW * (useFivePills ? 0.042 : 0.048)

        return ZStack {
            // Matte pearl-platinum ceramic squircle
            RoundedRectangle(cornerRadius: squircleRadius, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: 0xEEF1F6), Color(hex: 0xDCE0E8), Color(hex: 0xC4CAD6)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: squircleRadius, style: .continuous)
                        .stroke(
                            LinearGradient(
                                colors: [Color.white.opacity(0.65), Color(hex: 0x8C94A4).opacity(0.30)],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: max(0.75, size * 0.015)
                        )
                )

            // Unified tangent gunmetal diamond
            RoundedRectangle(cornerRadius: diamondRadius, style: .circular)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: 0x2E333F), Color(hex: 0x1E222B), Color(hex: 0x13161D)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: diamondSide, height: diamondSide)
                .rotationEffect(.degrees(45))
                .shadow(color: Color.black.opacity(0.25), radius: size * 0.03, y: size * 0.015)

            // Recessed glossy dark glass visor
            Capsule(style: .circular)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: 0x090B0F), Color(hex: 0x151821)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(
                    Capsule(style: .circular)
                        .stroke(
                            LinearGradient(
                                colors: [Color(hex: 0x0C0E13), Color(hex: 0x4A5264).opacity(0.85)],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: max(0.65, size * 0.018)
                        )
                )
                .frame(width: visorW, height: visorH)

            // Telemetry chunk pills
            HStack(spacing: gap) {
                pill(Color(hex: 0x46EA9F), Color(hex: 0x24B872), width: pillW, height: pillH)
                pill(Color(hex: 0x46EA9F), Color(hex: 0x24B872), width: pillW, height: pillH)
                if useFivePills {
                    pill(Color(hex: 0x46EA9F), Color(hex: 0x24B872), width: pillW, height: pillH)
                }
                pill(Color(hex: 0x52A5FF), Color(hex: 0x2474F0), width: pillW, height: pillH)
                pill(Color(hex: 0x343A46), Color(hex: 0x232730), width: pillW, height: pillH)
            }

            // Diagonal dark glass specular reflection
            VisorSheenShape()
                .fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.16), Color.white.opacity(0.02)],
                        startPoint: .topTrailing,
                        endPoint: .bottomLeading
                    )
                )
                .frame(width: visorW, height: visorH)
                .clipShape(Capsule(style: .circular))
                .allowsHitTesting(false)
        }
        .frame(width: size, height: size)
    }

    private func pill(_ top: Color, _ bottom: Color, width: CGFloat, height: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: width * 0.42, style: .continuous)
            .fill(LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom))
            .frame(width: width, height: height)
    }
}

struct ActivityPulseShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height
        path.move(to: CGPoint(x: rect.minX + w * 0.06, y: rect.minY + h * 0.56))
        path.addLine(to: CGPoint(x: rect.minX + w * 0.26, y: rect.minY + h * 0.56))
        path.addLine(to: CGPoint(x: rect.minX + w * 0.40, y: rect.minY + h * 0.16))
        path.addLine(to: CGPoint(x: rect.minX + w * 0.58, y: rect.minY + h * 0.84))
        path.addLine(to: CGPoint(x: rect.minX + w * 0.72, y: rect.minY + h * 0.42))
        path.addLine(to: CGPoint(x: rect.minX + w * 0.80, y: rect.minY + h * 0.56))
        path.addLine(to: CGPoint(x: rect.minX + w * 0.94, y: rect.minY + h * 0.56))
        return path
    }
}

struct BellOutlineShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let cx = rect.midX
        let w = rect.width
        let h = rect.height

        path.move(to: CGPoint(x: rect.minX + w * 0.18, y: rect.minY + h * 0.72))
        path.addLine(to: CGPoint(x: rect.minX + w * 0.25, y: rect.minY + h * 0.62))
        path.addLine(to: CGPoint(x: rect.minX + w * 0.25, y: rect.minY + h * 0.42))
        path.addQuadCurve(
            to: CGPoint(x: cx, y: rect.minY + h * 0.14),
            control: CGPoint(x: rect.minX + w * 0.25, y: rect.minY + h * 0.14)
        )
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + w * 0.75, y: rect.minY + h * 0.42),
            control: CGPoint(x: rect.minX + w * 0.75, y: rect.minY + h * 0.14)
        )
        path.addLine(to: CGPoint(x: rect.minX + w * 0.75, y: rect.minY + h * 0.62))
        path.addLine(to: CGPoint(x: rect.minX + w * 0.82, y: rect.minY + h * 0.72))
        path.closeSubpath()

        path.move(to: CGPoint(x: rect.minX + w * 0.41, y: rect.minY + h * 0.82))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + w * 0.59, y: rect.minY + h * 0.82),
            control: CGPoint(x: cx, y: rect.minY + h * 0.92)
        )
        return path
    }
}

struct SlidersShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let xs: [CGFloat] = [0.22, 0.50, 0.78]
        let knobs: [CGFloat] = [0.64, 0.34, 0.70]
        let knobR = rect.width * 0.09

        for i in 0..<3 {
            let x = rect.minX + rect.width * xs[i]
            let ky = rect.minY + rect.height * knobs[i]
            path.move(to: CGPoint(x: x, y: rect.minY + rect.height * 0.12))
            path.addLine(to: CGPoint(x: x, y: max(rect.minY + rect.height * 0.12, ky - knobR)))
            path.move(to: CGPoint(x: x, y: min(rect.maxY - rect.height * 0.12, ky + knobR)))
            path.addLine(to: CGPoint(x: x, y: rect.maxY - rect.height * 0.12))
            path.addEllipse(in: CGRect(x: x - knobR, y: ky - knobR, width: knobR * 2, height: knobR * 2))
        }
        return path
    }
}

struct ChevronDownShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + rect.width * 0.18, y: rect.minY + rect.height * 0.34))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.minY + rect.height * 0.68))
        path.addLine(to: CGPoint(x: rect.maxX - rect.width * 0.18, y: rect.minY + rect.height * 0.34))
        return path
    }
}

struct Grid2x2Shape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let gap = rect.width * 0.18
        let cell = (rect.width - gap) / 2
        let r = rect.width * 0.1

        let origins: [(CGFloat, CGFloat)] = [
            (rect.minX, rect.minY),
            (rect.minX + cell + gap, rect.minY),
            (rect.minX, rect.minY + cell + gap),
            (rect.minX + cell + gap, rect.minY + cell + gap)
        ]

        for (x, y) in origins {
            path.addRoundedRect(
                in: CGRect(x: x, y: y, width: cell, height: cell),
                cornerSize: CGSize(width: r, height: r)
            )
        }
        return path
    }
}

struct StatusBarsShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let ys: [(CGFloat, CGFloat)] = [
            (0.22, 0.88),
            (0.50, 0.62),
            (0.78, 0.76)
        ]
        for (fy, fw) in ys {
            let y = rect.minY + rect.height * fy
            path.move(to: CGPoint(x: rect.minX + rect.width * 0.12, y: y))
            path.addLine(to: CGPoint(x: rect.minX + rect.width * fw, y: y))
        }
        return path
    }
}

struct LayersStackShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let cx = rect.midX
        let w = rect.width * 0.78
        let half = w / 2

        let topY = rect.minY + rect.height * 0.16
        let midY = rect.minY + rect.height * 0.36
        let botY = rect.minY + rect.height * 0.56
        path.move(to: CGPoint(x: cx, y: topY))
        path.addLine(to: CGPoint(x: cx + half, y: midY))
        path.addLine(to: CGPoint(x: cx, y: botY))
        path.addLine(to: CGPoint(x: cx - half, y: midY))
        path.closeSubpath()

        let shift1 = rect.height * 0.16
        path.move(to: CGPoint(x: cx - half, y: midY + shift1))
        path.addLine(to: CGPoint(x: cx, y: botY + shift1))
        path.addLine(to: CGPoint(x: cx + half, y: midY + shift1))

        let shift2 = rect.height * 0.31
        path.move(to: CGPoint(x: cx - half, y: midY + shift2))
        path.addLine(to: CGPoint(x: cx, y: botY + shift2))
        path.addLine(to: CGPoint(x: cx + half, y: midY + shift2))
        return path
    }
}

struct RefreshArrowShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) * 0.36
        path.addArc(
            center: center,
            radius: radius,
            startAngle: .degrees(-40),
            endAngle: .degrees(260),
            clockwise: false
        )
        let tip = CGPoint(
            x: center.x + radius * CGFloat(cos(-40.0 * .pi / 180.0)),
            y: center.y + radius * CGFloat(sin(-40.0 * .pi / 180.0))
        )
        path.move(to: CGPoint(x: tip.x - radius * 0.42, y: tip.y - radius * 0.05))
        path.addLine(to: tip)
        path.addLine(to: CGPoint(x: tip.x + radius * 0.04, y: tip.y - radius * 0.42))
        return path
    }
}

struct CheckmarkShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + rect.width * 0.18, y: rect.minY + rect.height * 0.54))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.42, y: rect.minY + rect.height * 0.78))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.82, y: rect.minY + rect.height * 0.24))
        return path
    }
}

struct CrossShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + rect.width * 0.26, y: rect.minY + rect.height * 0.26))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.74, y: rect.minY + rect.height * 0.74))
        path.move(to: CGPoint(x: rect.minX + rect.width * 0.74, y: rect.minY + rect.height * 0.26))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.26, y: rect.minY + rect.height * 0.74))
        return path
    }
}

struct ExternalArrowShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + rect.width * 0.28, y: rect.maxY - rect.height * 0.28))
        path.addLine(to: CGPoint(x: rect.maxX - rect.width * 0.26, y: rect.minY + rect.height * 0.26))
        path.move(to: CGPoint(x: rect.minX + rect.width * 0.40, y: rect.minY + rect.height * 0.26))
        path.addLine(to: CGPoint(x: rect.maxX - rect.width * 0.26, y: rect.minY + rect.height * 0.26))
        path.addLine(to: CGPoint(x: rect.maxX - rect.width * 0.26, y: rect.minY + rect.height * 0.60))
        return path
    }
}

struct StatusGlyphView: View {
    let status: EffectiveStatus
    var size: CGFloat = 11

    var body: some View {
        let color = Theme.color(for: status)
        ZStack {
            switch status {
            case .successful:
                Circle()
                    .fill(color)
                CheckmarkShape()
                    .stroke(Theme.ground, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                    .padding(size * 0.12)
            case .inProgress:
                Circle()
                    .stroke(color, lineWidth: 1.5)
                Circle()
                    .fill(color)
                    .frame(width: size * 0.36, height: size * 0.36)
            case .failed:
                Circle()
                    .fill(color)
                CrossShape()
                    .stroke(Theme.ground, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                    .padding(size * 0.08)
            case .queued:
                Circle()
                    .stroke(Theme.lineStrong, lineWidth: 1.5)
            case .cancelled:
                Circle()
                    .stroke(Theme.dim, lineWidth: 1.2)
                Rectangle()
                    .fill(Theme.dim)
                    .frame(width: size * 0.45, height: 1.2)
            }
        }
        .frame(width: size, height: size)
    }
}
