import AppKit
import CoreGraphics
import Foundation

guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: make-icon.swift <output-iconset-dir>\n", stderr)
    exit(1)
}

let outputDir = URL(fileURLWithPath: CommandLine.arguments[1])
let fm = FileManager.default
try fm.createDirectory(at: outputDir, withIntermediateDirectories: true)

func drawIcon(size: Int) -> Data {
    let s = CGFloat(size)
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
    guard let ctx = CGContext(
        data: nil,
        width: size,
        height: size,
        bitsPerComponent: 8,
        bytesPerRow: size * 4,
        space: colorSpace,
        bitmapInfo: bitmapInfo
    ) else {
        fatalError("Failed to create CGContext")
    }

    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    let inset = s * 0.08
    let rect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let corner = s * 0.22
    let bgPath = CGPath(roundedRect: rect, cornerWidth: corner, cornerHeight: corner, transform: nil)

    // Ghost Finder darkroom base (#0a0a0a -> #141416)
    ctx.saveGState()
    ctx.addPath(bgPath)
    ctx.clip()

    let bgColors = [
        CGColor(red: 0.078, green: 0.078, blue: 0.086, alpha: 1.0),
        CGColor(red: 0.039, green: 0.039, blue: 0.039, alpha: 1.0)
    ] as CFArray
    if let gradient = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            gradient,
            start: CGPoint(x: s / 2, y: s - inset),
            end: CGPoint(x: s / 2, y: inset),
            options: []
        )
    }
    ctx.restoreGState()

    ctx.addPath(bgPath)
    ctx.setStrokeColor(CGColor(red: 0.204, green: 0.204, blue: 0.235, alpha: 1.0)) // #34343c
    ctx.setLineWidth(max(1.0, s * 0.015))
    ctx.strokePath()

    // 2x2 machined monitor grid with Signal Magenta active tile
    let tileGap = s * 0.068
    let pad = s * 0.255
    let tileSize = (s - pad * 2 - tileGap) / 2
    let tileRadius = tileSize * 0.24

    // Subtle magenta glow behind top-right active tile
    let glowCenter = CGPoint(x: pad + tileSize * 1.5 + tileGap, y: pad + tileSize * 1.5 + tileGap)
    let glowColors = [
        CGColor(red: 1.0, green: 0.176, blue: 0.573, alpha: 0.36),
        CGColor(red: 1.0, green: 0.176, blue: 0.573, alpha: 0.0)
    ] as CFArray
    if let glow = CGGradient(colorsSpace: colorSpace, colors: glowColors, locations: [0.0, 1.0]) {
        ctx.drawRadialGradient(
            glow,
            startCenter: glowCenter,
            startRadius: 0,
            endCenter: glowCenter,
            endRadius: s * 0.36,
            options: []
        )
    }

    let tiles: [(Int, Int, CGColor)] = [
        (0, 1, CGColor(red: 0.329, green: 0.820, blue: 0.541, alpha: 1.0)), // ok-green #54d18a
        (1, 1, CGColor(red: 1.000, green: 0.176, blue: 0.573, alpha: 1.0)), // signal magenta #ff2d92
        (0, 0, CGColor(red: 0.129, green: 0.129, blue: 0.149, alpha: 1.0)), // raised #212126
        (1, 0, CGColor(red: 0.204, green: 0.204, blue: 0.235, alpha: 1.0))  // line-strong #34343c
    ]

    for (col, row, color) in tiles {
        let x = pad + CGFloat(col) * (tileSize + tileGap)
        let y = pad + CGFloat(row) * (tileSize + tileGap)
        let tRect = CGRect(x: x, y: y, width: tileSize, height: tileSize)
        let tPath = CGPath(roundedRect: tRect, cornerWidth: tileRadius, cornerHeight: tileRadius, transform: nil)
        ctx.addPath(tPath)
        ctx.setFillColor(color)
        ctx.fillPath()
    }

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
