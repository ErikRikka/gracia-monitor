import SwiftUI
import GraciaMonitorCore

struct MonitorLogoMark: View {
    var size: CGFloat = 30

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(Theme.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                        .stroke(Theme.lineStrong, lineWidth: 1)
                )

            Grid2x2Shape()
                .stroke(Theme.ink, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                .frame(width: size * 0.56, height: size * 0.56)

            RoundedRectangle(cornerRadius: 2.2, style: .continuous)
                .fill(Theme.magenta)
                .frame(width: size * 0.2, height: size * 0.2)
                .offset(x: size * 0.14, y: -size * 0.14)
        }
        .frame(width: size, height: size)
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
