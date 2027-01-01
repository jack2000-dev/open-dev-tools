#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation

let scriptURL = URL(fileURLWithPath: CommandLine.arguments[0]).standardizedFileURL
let rootURL = scriptURL.deletingLastPathComponent().deletingLastPathComponent()

let masterIconInput = rootURL.appendingPathComponent("assets/icon.png")
let icnsOutput = rootURL.appendingPathComponent("macos/Resources/AppIcon.icns")
let docsIconOutput = rootURL.appendingPathComponent("docs/assets/icon.png")
let raycastIconOutput = rootURL.appendingPathComponent("integrations/raycast/extension/assets/icon.png")

guard let srcData = try? Data(contentsOf: masterIconInput),
      let srcRep = NSBitmapImageRep(data: srcData),
      let masterCG = srcRep.cgImage else {
    fputs("Failed to load master icon at \(masterIconInput.path)\n", stderr)
    exit(1)
}

func renderIcon(pixelSize: Int) -> Data {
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
    ctx.draw(masterCG, in: CGRect(x: 0, y: 0, width: pixelSize, height: pixelSize))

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
try fm.createDirectory(at: docsIconOutput.deletingLastPathComponent(), withIntermediateDirectories: true)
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

// Save 512x512 PNGs for docs landing page and Raycast extension
if let png512 = cache[512] {
    try png512.write(to: docsIconOutput)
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
print("Generated \(docsIconOutput.path)")
print("Generated \(raycastIconOutput.path)")
