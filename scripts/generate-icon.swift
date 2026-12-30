#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation

let scriptURL = URL(fileURLWithPath: CommandLine.arguments[0]).standardizedFileURL
let rootURL = scriptURL.deletingLastPathComponent().deletingLastPathComponent()

let icnsOutput = rootURL.appendingPathComponent("macos/Resources/AppIcon.icns")
let raycastIconOutput = rootURL.appendingPathComponent("integrations/raycast/extension/assets/icon.png")

func renderIcon(pixelSize: Int) -> Data {
    let s = CGFloat(pixelSize)
    let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
    let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue

    guard let ctx = CGContext(
        data: nil,
        width: pixelSize,
        height: pixelSize,
        bitsPerComponent: 8,
        bytesPerRow: pixelSize * 4,
        space: colorSpace,
        bitmapInfo: bitmapInfo
    ) else {
        fatalError("Failed to create CGContext for size \(pixelSize)")
    }

    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    ctx.interpolationQuality = .high

    // macOS HIG icon canvas: ~82% inner squircle with ~22.5% corner radius
    let inset = s * 0.095
    let rect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let radius = rect.width * 0.225
    let squirclePath = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)

    // Subtle soft shadow under the icon tile
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -s * 0.018),
        blur: s * 0.036,
        color: CGColor(colorSpace: colorSpace, components: [0, 0, 0, 0.42])
    )
    ctx.addPath(squirclePath)
    ctx.setFillColor(CGColor(colorSpace: colorSpace, components: [0.06, 0.08, 0.11, 1.0])!)
    ctx.fillPath()
    ctx.restoreGState()

    // Clip to squircle for internal fills
    ctx.saveGState()
    ctx.addPath(squirclePath)
    ctx.clip()

    // Deep obsidian-slate vertical gradient
    let bgColors = [
        CGColor(colorSpace: colorSpace, components: [0.13, 0.16, 0.22, 1.0])!, // top #212938
        CGColor(colorSpace: colorSpace, components: [0.07, 0.09, 0.13, 1.0])!, // mid #121721
        CGColor(colorSpace: colorSpace, components: [0.04, 0.05, 0.08, 1.0])!, // bot #0A0D14
    ] as CFArray
    let bgGrad = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 0.52, 1.0])!
    ctx.drawLinearGradient(
        bgGrad,
        start: CGPoint(x: s * 0.5, y: rect.maxY),
        end: CGPoint(x: s * 0.5, y: rect.minY),
        options: []
    )

    // Subtle top-center sky-blue ambient glow
    let glowColors = [
        CGColor(colorSpace: colorSpace, components: [0.22, 0.74, 0.97, 0.20])!,
        CGColor(colorSpace: colorSpace, components: [0.22, 0.74, 0.97, 0.0])!,
    ] as CFArray
    let glowGrad = CGGradient(colorsSpace: colorSpace, colors: glowColors, locations: [0.0, 1.0])!
    ctx.drawRadialGradient(
        glowGrad,
        startCenter: CGPoint(x: s * 0.5, y: rect.maxY - rect.height * 0.18),
        startRadius: 0,
        endCenter: CGPoint(x: s * 0.5, y: rect.maxY - rect.height * 0.18),
        endRadius: rect.width * 0.62,
        options: []
    )

    // Top specular glass highlight
    let highlightRect = CGRect(x: rect.minX, y: rect.maxY - rect.height * 0.45, width: rect.width, height: rect.height * 0.45)
    let hlColors = [
        CGColor(colorSpace: colorSpace, components: [1.0, 1.0, 1.0, 0.09])!,
        CGColor(colorSpace: colorSpace, components: [1.0, 1.0, 1.0, 0.0])!,
    ] as CFArray
    let hlGrad = CGGradient(colorsSpace: colorSpace, colors: hlColors, locations: [0.0, 1.0])!
    ctx.drawLinearGradient(
        hlGrad,
        start: CGPoint(x: s * 0.5, y: highlightRect.maxY),
        end: CGPoint(x: s * 0.5, y: highlightRect.minY),
        options: []
    )

    // Crisp metallic inner rim
    let rimInset = max(1.0, s * 0.008)
    let rimRect = rect.insetBy(dx: rimInset, dy: rimInset)
    let rimRadius = max(1.0, radius - rimInset)
    let rimPath = CGPath(roundedRect: rimRect, cornerWidth: rimRadius, cornerHeight: rimRadius, transform: nil)
    ctx.addPath(rimPath)
    ctx.setStrokeColor(CGColor(colorSpace: colorSpace, components: [1.0, 1.0, 1.0, 0.13])!)
    ctx.setLineWidth(max(1.0, s * 0.012))
    ctx.strokePath()

    // Emblem: crisp white geometric code brackets "<" and ">" flanking a sky-blue slash-link pill
    let cx = s * 0.5
    let cy = s * 0.5
    let strokeW = s * 0.068

    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)

    // Left bracket "<"
    let leftBracket = CGMutablePath()
    leftBracket.move(to: CGPoint(x: cx - s * 0.13, y: cy + s * 0.165))
    leftBracket.addLine(to: CGPoint(x: cx - s * 0.275, y: cy))
    leftBracket.addLine(to: CGPoint(x: cx - s * 0.13, y: cy - s * 0.165))

    // Right bracket ">"
    let rightBracket = CGMutablePath()
    rightBracket.move(to: CGPoint(x: cx + s * 0.13, y: cy + s * 0.165))
    rightBracket.addLine(to: CGPoint(x: cx + s * 0.275, y: cy))
    rightBracket.addLine(to: CGPoint(x: cx + s * 0.13, y: cy - s * 0.165))

    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -s * 0.01),
        blur: s * 0.025,
        color: CGColor(colorSpace: colorSpace, components: [0, 0, 0, 0.45])
    )
    ctx.setStrokeColor(CGColor(colorSpace: colorSpace, components: [0.97, 0.98, 0.99, 1.0])!)
    ctx.setLineWidth(strokeW)
    ctx.addPath(leftBracket)
    ctx.strokePath()
    ctx.addPath(rightBracket)
    ctx.strokePath()
    ctx.restoreGState()

    // Center sky-blue diagonal slash-link (gradient stroked via path outline)
    let slashPath = CGMutablePath()
    slashPath.move(to: CGPoint(x: cx - s * 0.055, y: cy - s * 0.185))
    slashPath.addLine(to: CGPoint(x: cx + s * 0.055, y: cy + s * 0.185))
    let strokedSlash = slashPath.copy(
        strokingWithWidth: strokeW * 1.06,
        lineCap: .round,
        lineJoin: .round,
        miterLimit: 4
    )

    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: 0),
        blur: s * 0.04,
        color: CGColor(colorSpace: colorSpace, components: [0.22, 0.74, 0.97, 0.55])
    )
    ctx.addPath(strokedSlash)
    ctx.setFillColor(CGColor(colorSpace: colorSpace, components: [0.22, 0.74, 0.97, 1.0])!)
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(strokedSlash)
    ctx.clip()
    let accentColors = [
        CGColor(colorSpace: colorSpace, components: [0.49, 0.87, 1.0, 1.0])!,  // #7DDDFC
        CGColor(colorSpace: colorSpace, components: [0.15, 0.65, 0.95, 1.0])!, // #26A6F2
    ] as CFArray
    let accentGrad = CGGradient(colorsSpace: colorSpace, colors: accentColors, locations: [0.0, 1.0])!
    ctx.drawLinearGradient(
        accentGrad,
        start: CGPoint(x: cx, y: cy + s * 0.22),
        end: CGPoint(x: cx, y: cy - s * 0.22),
        options: []
    )
    ctx.restoreGState()

    ctx.restoreGState() // end squircle clip

    guard let cgImage = ctx.makeImage() else {
        fatalError("Failed to make CGImage for size \(pixelSize)")
    }
    let rep = NSBitmapImageRep(cgImage: cgImage)
    rep.size = NSSize(width: pixelSize, height: pixelSize)
    guard let pngData = rep.representation(using: .png, properties: [:]) else {
        fatalError("Failed to encode PNG for size \(pixelSize)")
    }
    return pngData
}

let fm = FileManager.default
let tempDir = fm.temporaryDirectory.appendingPathComponent("odt-icon-\(UUID().uuidString)")
let iconsetDir = tempDir.appendingPathComponent("AppIcon.iconset")

try fm.createDirectory(at: iconsetDir, withIntermediateDirectories: true)
try fm.createDirectory(at: icnsOutput.deletingLastPathComponent(), withIntermediateDirectories: true)
try fm.createDirectory(at: raycastIconOutput.deletingLastPathComponent(), withIntermediateDirectories: true)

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
    ("icon_512x512@2x.png", 1024),
]

var cache: [Int: Data] = [:]
for (filename, px) in specs {
    let data = cache[px] ?? renderIcon(pixelSize: px)
    cache[px] = data
    try data.write(to: iconsetDir.appendingPathComponent(filename))
}

// Save 512x512 PNG for Raycast extension
if let png512 = cache[512] {
    try png512.write(to: raycastIconOutput)
}

// Compile .icns via macOS iconutil
let proc = Process()
proc.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
proc.arguments = ["-c", "icns", iconsetDir.path, "-o", icnsOutput.path]
try proc.run()
proc.waitUntilExit()

try? fm.removeItem(at: tempDir)

if proc.terminationStatus != 0 {
    fputs("iconutil failed with status \(proc.terminationStatus)\n", stderr)
    exit(proc.terminationStatus)
}

print("Generated \(icnsOutput.path)")
print("Generated \(raycastIconOutput.path)")
