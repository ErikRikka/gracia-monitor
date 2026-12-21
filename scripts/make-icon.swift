import AppKit
import CoreGraphics
import Foundation
import SwiftUI

guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: make-icon.swift <output-iconset-dir>\n", stderr)
    exit(1)
}

let outputDir = URL(fileURLWithPath: CommandLine.arguments[1])
let fm = FileManager.default
try fm.createDirectory(at: outputDir, withIntermediateDirectories: true)

func makeDiamondPath(center: CGPoint, side: CGFloat, cornerRadius: CGFloat) -> CGPath {
    let rect = CGRect(x: -side / 2, y: -side / 2, width: side, height: side)
    let base = CGPath(roundedRect: rect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)
    var transform = CGAffineTransform(translationX: center.x, y: center.y).rotated(by: .pi / 4)
    return base.copy(using: &transform)!
}

func drawIcon(size: Int) -> Data {
    let s = CGFloat(size)
    let cs = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil,
        width: size,
        height: size,
        bitsPerComponent: 8,
        bytesPerRow: size * 4,
        space: cs,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        fatalError("Failed to create CGContext")
    }

    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    ctx.interpolationQuality = .high

    let center = CGPoint(x: s / 2, y: s / 2)

    // 1. Exact Apple HIG continuous squircle matched to official Gracia.app (824x824 at 100px inset on 1024x1024)
    let inset = s * (100.0 / 1024.0)
    let bgSize = s * (824.0 / 1024.0)
    let bgRect = CGRect(x: inset, y: inset, width: bgSize, height: bgSize)
    let bgPath = RoundedRectangle(cornerRadius: bgSize * 0.225, style: .continuous).path(in: bgRect).cgPath

    // Subtle Apple HIG drop shadow under squircle (CoreGraphics Y-up: negative height casts downward)
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -s * 0.010),
        blur: s * 0.016,
        color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.28)
    )
    ctx.addPath(bgPath)
    ctx.setFillColor(CGColor(red: 0.863, green: 0.878, blue: 0.910, alpha: 1.0))
    ctx.fillPath()
    ctx.restoreGState()

    // Matte Pearl-Platinum Ceramic base fill
    ctx.saveGState()
    ctx.addPath(bgPath)
    ctx.clip()

    let bgColors = [
        CGColor(red: 0.933, green: 0.945, blue: 0.965, alpha: 1.0), // #EEF1F6 top
        CGColor(red: 0.863, green: 0.878, blue: 0.910, alpha: 1.0), // #DCE0E8 mid
        CGColor(red: 0.769, green: 0.792, blue: 0.839, alpha: 1.0)  // #C4CAD6 bottom
    ] as CFArray
    if let grad = CGGradient(colorsSpace: cs, colors: bgColors, locations: [0.0, 0.52, 1.0]) {
        ctx.drawLinearGradient(
            grad,
            start: CGPoint(x: s / 2, y: bgRect.maxY),
            end: CGPoint(x: s / 2, y: bgRect.minY),
            options: []
        )
    }

    // Soft radial studio top light
    let topGlow = [
        CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.45),
        CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.0)
    ] as CFArray
    if let rad = CGGradient(colorsSpace: cs, colors: topGlow, locations: [0.0, 1.0]) {
        ctx.drawRadialGradient(
            rad,
            startCenter: CGPoint(x: s / 2, y: s * 0.84),
            startRadius: 0,
            endCenter: CGPoint(x: s / 2, y: s * 0.76),
            endRadius: s * 0.52,
            options: []
        )
    }

    // Crisp subtle inner squircle rim (white top catchlight fading to cool-gray bottom bevel)
    ctx.saveGState()
    ctx.addPath(bgPath)
    ctx.setLineWidth(max(1.0, s * 0.010))
    ctx.replacePathWithStrokedPath()
    ctx.clip()
    let bgRimColors = [
        CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.72),
        CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.10),
        CGColor(red: 0.549, green: 0.580, blue: 0.643, alpha: 0.30) // #8C94A4
    ] as CFArray
    if let rimGrad = CGGradient(colorsSpace: cs, colors: bgRimColors, locations: [0.0, 0.45, 1.0]) {
        ctx.drawLinearGradient(
            rimGrad,
            start: CGPoint(x: s / 2, y: bgRect.maxY),
            end: CGPoint(x: s / 2, y: bgRect.minY),
            options: []
        )
    }
    ctx.restoreGState()
    ctx.restoreGState()

    // 2. Sculpted dark gunmetal-graphite Gracia diamond (exact official Gracia.app geometry: 714x714 outer bbox)
    let diamondSide = s * (612.4 / 1024.0)
    let diamondRadius = s * (183.5 / 1024.0)
    let diamondPath = makeDiamondPath(center: center, side: diamondSide, cornerRadius: diamondRadius)

    // Soft grounding drop shadow on the pearl-platinum surface
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -s * 0.011),
        blur: s * 0.024,
        color: CGColor(red: 0.05, green: 0.07, blue: 0.12, alpha: 0.30)
    )
    ctx.addPath(diamondPath)
    ctx.setFillColor(CGColor(red: 0.118, green: 0.133, blue: 0.169, alpha: 1.0))
    ctx.fillPath()
    ctx.restoreGState()

    // Diamond surface fill gradient
    ctx.saveGState()
    ctx.addPath(diamondPath)
    ctx.clip()
    let diamondColors = [
        CGColor(red: 0.180, green: 0.200, blue: 0.247, alpha: 1.0), // #2E333F top
        CGColor(red: 0.118, green: 0.133, blue: 0.169, alpha: 1.0), // #1E222B mid
        CGColor(red: 0.075, green: 0.086, blue: 0.114, alpha: 1.0)  // #13161D bottom
    ] as CFArray
    if let dGrad = CGGradient(colorsSpace: cs, colors: diamondColors, locations: [0.0, 0.50, 1.0]) {
        ctx.drawLinearGradient(
            dGrad,
            start: CGPoint(x: s / 2, y: s * (869.0 / 1024.0)),
            end: CGPoint(x: s / 2, y: s * (155.0 / 1024.0)),
            options: []
        )
    }

    // Subtle inner top bevel specular highlight clipped to diamond
    ctx.saveGState()
    ctx.addPath(diamondPath)
    ctx.setLineWidth(max(1.0, s * 0.010))
    ctx.replacePathWithStrokedPath()
    ctx.clip()
    let specColors = [
        CGColor(red: 0.365, green: 0.400, blue: 0.478, alpha: 0.40), // #5D667A
        CGColor(red: 0.365, green: 0.400, blue: 0.478, alpha: 0.0)
    ] as CFArray
    if let sGrad = CGGradient(colorsSpace: cs, colors: specColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            sGrad,
            start: CGPoint(x: s / 2, y: s * (869.0 / 1024.0)),
            end: CGPoint(x: s / 2, y: s * 0.50),
            options: []
        )
    }
    ctx.restoreGState()
    ctx.restoreGState()

    // 3. Recessed glossy dark glass visor (exact official Gracia.app aperture: 657x264)
    let visorW = s * (657.0 / 1024.0)
    let visorH = s * (264.0 / 1024.0)
    let visorRect = CGRect(x: center.x - visorW / 2, y: center.y - visorH / 2, width: visorW, height: visorH)
    let visorPath = CGPath(roundedRect: visorRect, cornerWidth: visorH / 2, cornerHeight: visorH / 2, transform: nil)

    // Subtle machined outer bezel stroke (top dark, bottom cool-steel catchlight)
    ctx.saveGState()
    ctx.addPath(visorPath)
    ctx.setLineWidth(max(1.0, s * 0.014))
    ctx.replacePathWithStrokedPath()
    ctx.clip()
    let bezelColors = [
        CGColor(red: 0.047, green: 0.055, blue: 0.075, alpha: 1.0), // #0C0E13 top
        CGColor(red: 0.290, green: 0.322, blue: 0.392, alpha: 0.80) // #4A5264 bottom catchlight
    ] as CFArray
    if let bGrad = CGGradient(colorsSpace: cs, colors: bezelColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            bGrad,
            start: CGPoint(x: s / 2, y: visorRect.maxY + s * 0.01),
            end: CGPoint(x: s / 2, y: visorRect.minY - s * 0.01),
            options: []
        )
    }
    ctx.restoreGState()

    // Deep glossy obsidian interior
    ctx.saveGState()
    ctx.addPath(visorPath)
    ctx.clip()
    let wellColors = [
        CGColor(red: 0.035, green: 0.043, blue: 0.059, alpha: 1.0), // #090B0F top
        CGColor(red: 0.082, green: 0.094, blue: 0.129, alpha: 1.0)  // #151821 bottom
    ] as CFArray
    if let wGrad = CGGradient(colorsSpace: cs, colors: wellColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            wGrad,
            start: CGPoint(x: s / 2, y: visorRect.maxY),
            end: CGPoint(x: s / 2, y: visorRect.minY),
            options: []
        )
    }

    // Subtle inner top shadow rim
    ctx.saveGState()
    ctx.addPath(visorPath)
    ctx.setLineWidth(max(1.0, s * 0.018))
    ctx.replacePathWithStrokedPath()
    ctx.clip()
    let innerShadowColors = [
        CGColor(red: 0.0, green: 0.0, blue: 0.0, alpha: 0.65),
        CGColor(red: 0.0, green: 0.0, blue: 0.0, alpha: 0.0)
    ] as CFArray
    if let isGrad = CGGradient(colorsSpace: cs, colors: innerShadowColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            isGrad,
            start: CGPoint(x: s / 2, y: visorRect.maxY),
            end: CGPoint(x: s / 2, y: visorRect.midY),
            options: []
        )
    }
    ctx.restoreGState()

    // 4. Five luminous telemetry chunk pills inside the visor
    let count = 5
    let padX = visorW * 0.135
    let gap = visorW * 0.042
    let usableW = visorW - padX * 2 - gap * CGFloat(count - 1)
    let pillW = usableW / CGFloat(count)
    let pillH = visorH * 0.56
    let pillR = pillW * 0.42
    let pillY = center.y - pillH / 2

    struct PillStyle {
        let top: CGColor
        let bottom: CGColor
        let glow: CGColor?
    }

    let greenStyle = PillStyle(
        top: CGColor(red: 0.275, green: 0.918, blue: 0.624, alpha: 1.0),    // #46EA9F
        bottom: CGColor(red: 0.141, green: 0.722, blue: 0.447, alpha: 1.0), // #24B872
        glow: CGColor(red: 0.22, green: 0.85, blue: 0.56, alpha: 0.42)
    )
    let blueStyle = PillStyle(
        top: CGColor(red: 0.322, green: 0.647, blue: 1.000, alpha: 1.0),    // #52A5FF
        bottom: CGColor(red: 0.141, green: 0.455, blue: 0.941, alpha: 1.0), // #2474F0
        glow: CGColor(red: 0.24, green: 0.56, blue: 1.00, alpha: 0.50)
    )
    let dimStyle = PillStyle(
        top: CGColor(red: 0.204, green: 0.227, blue: 0.275, alpha: 1.0),    // #343A46
        bottom: CGColor(red: 0.137, green: 0.153, blue: 0.188, alpha: 1.0), // #232730
        glow: nil
    )

    let styles = [greenStyle, greenStyle, greenStyle, blueStyle, dimStyle]

    for i in 0..<count {
        let x = visorRect.minX + padX + CGFloat(i) * (pillW + gap)
        let pRect = CGRect(x: x, y: pillY, width: pillW, height: pillH)
        let pPath = CGPath(roundedRect: pRect, cornerWidth: pillR, cornerHeight: pillR, transform: nil)
        let style = styles[i]

        if let glowColor = style.glow {
            ctx.saveGState()
            ctx.setShadow(offset: .zero, blur: s * 0.020, color: glowColor)
            ctx.addPath(pPath)
            ctx.setFillColor(style.bottom)
            ctx.fillPath()
            ctx.restoreGState()
        }

        ctx.saveGState()
        ctx.addPath(pPath)
        ctx.clip()
        if let pGrad = CGGradient(colorsSpace: cs, colors: [style.top, style.bottom] as CFArray, locations: [0.0, 1.0]) {
            ctx.drawLinearGradient(
                pGrad,
                start: CGPoint(x: pRect.midX, y: pRect.maxY),
                end: CGPoint(x: pRect.midX, y: pRect.minY),
                options: []
            )
        }
        ctx.restoreGState()
    }

    // 5. Variant 06 diagonal dark glass specular reflection clipped to visor
    ctx.saveGState()
    let sheen = CGMutablePath()
    sheen.move(to: CGPoint(x: visorRect.minX - visorW * 0.05, y: visorRect.maxY + visorH * 0.05))
    sheen.addLine(to: CGPoint(x: visorRect.midX + visorW * 0.11, y: visorRect.maxY + visorH * 0.05))
    sheen.addLine(to: CGPoint(x: visorRect.midX - visorW * 0.07, y: visorRect.minY - visorH * 0.05))
    sheen.addLine(to: CGPoint(x: visorRect.minX - visorW * 0.05, y: visorRect.minY - visorH * 0.05))
    sheen.closeSubpath()
    ctx.addPath(sheen)
    ctx.clip()
    let sheenColors = [
        CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.16),
        CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.02)
    ] as CFArray
    if let shGrad = CGGradient(colorsSpace: cs, colors: sheenColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            shGrad,
            start: CGPoint(x: visorRect.midX + visorW * 0.07, y: visorRect.maxY),
            end: CGPoint(x: visorRect.minX, y: visorRect.minY),
            options: []
        )
    }
    ctx.restoreGState()

    // Crisp hairline inner glass highlight along upper edge of visor
    ctx.saveGState()
    ctx.addPath(visorPath)
    ctx.setLineWidth(max(1.0, s * 0.006))
    ctx.replacePathWithStrokedPath()
    ctx.clip()
    let topEdgeColors = [
        CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.18),
        CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.0)
    ] as CFArray
    if let teGrad = CGGradient(colorsSpace: cs, colors: topEdgeColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            teGrad,
            start: CGPoint(x: s / 2, y: visorRect.maxY),
            end: CGPoint(x: s / 2, y: visorRect.midY),
            options: []
        )
    }
    ctx.restoreGState()

    ctx.restoreGState() // end visor clip

    guard let image = ctx.makeImage() else {
        fatalError("Failed to create CGImage")
    }
    let rep = NSBitmapImageRep(cgImage: image)
    guard let png = rep.representation(using: .png, properties: [:]) else {
        fatalError("Failed to encode PNG")
    }
    return png
}

let specs: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (name, size) in specs {
    let data = drawIcon(size: size)
    try data.write(to: outputDir.appendingPathComponent(name))
}
