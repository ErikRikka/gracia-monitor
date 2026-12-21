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

    ctx.saveGState()
    ctx.addPath(bgPath)
    ctx.clip()

    let bgColors = [
        CGColor(red: 0.08, green: 0.095, blue: 0.125, alpha: 1.0),
        CGColor(red: 0.043, green: 0.051, blue: 0.067, alpha: 1.0)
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
    ctx.setStrokeColor(CGColor(red: 0.20, green: 0.24, blue: 0.30, alpha: 1.0))
    ctx.setLineWidth(max(1.0, s * 0.015))
    ctx.strokePath()

    // 2x2 minimalist monitoring grid (done, running, queued, done)
    let tileGap = s * 0.065
    let pad = s * 0.255
    let tileSize = (s - pad * 2 - tileGap) / 2
    let tileRadius = tileSize * 0.24

    let tiles: [(Int, Int, CGColor)] = [
        (0, 1, CGColor(red: 0.133, green: 0.773, blue: 0.369, alpha: 1.0)), // green
        (1, 1, CGColor(red: 0.231, green: 0.510, blue: 0.965, alpha: 1.0)), // blue
        (0, 0, CGColor(red: 0.420, green: 0.447, blue: 0.502, alpha: 0.85)), // gray
        (1, 0, CGColor(red: 0.961, green: 0.620, blue: 0.043, alpha: 0.95))  // amber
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
