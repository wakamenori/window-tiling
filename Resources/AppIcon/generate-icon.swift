#!/usr/bin/env swift

// Generates Resources/AppIcon.icns for Window Tiling.
// Usage: swift Resources/AppIcon/generate-icon.swift [output.icns] [preview-dir]
//
// Concept: two half-windows fitting side by side on a deep indigo body, split
// by a glowing snap guide. The left window is cool white, the right is warm
// amber (the half you fill from the picker). Below 128 px the guide and content
// lines drop out, at 16 px the title bars too, and the gap is snapped to whole pixels
// so the silhouette stays two crisp tiles.
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

func color(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}

/// Superellipse ("continuous corner") rounded rect, the macOS icon body shape.
func squircle(_ r: CGRect, radius: CGFloat) -> CGPath {
    let p = CGMutablePath()
    let k: CGFloat = 1.18  // extends the curve past the radius for a smoother shoulder
    let c = min(radius * k, min(r.width, r.height) / 2)
    let (x0, y0, x1, y1) = (r.minX, r.minY, r.maxX, r.maxY)
    p.move(to: CGPoint(x: x0 + c, y: y0))
    p.addLine(to: CGPoint(x: x1 - c, y: y0))
    p.addCurve(
        to: CGPoint(x: x1, y: y0 + c), control1: CGPoint(x: x1 - c * 0.30, y: y0),
        control2: CGPoint(x: x1, y: y0 + c * 0.30))
    p.addLine(to: CGPoint(x: x1, y: y1 - c))
    p.addCurve(
        to: CGPoint(x: x1 - c, y: y1), control1: CGPoint(x: x1, y: y1 - c * 0.30),
        control2: CGPoint(x: x1 - c * 0.30, y: y1))
    p.addLine(to: CGPoint(x: x0 + c, y: y1))
    p.addCurve(
        to: CGPoint(x: x0, y: y1 - c), control1: CGPoint(x: x0 + c * 0.30, y: y1),
        control2: CGPoint(x: x0, y: y1 - c * 0.30))
    p.addLine(to: CGPoint(x: x0, y: y0 + c))
    p.addCurve(
        to: CGPoint(x: x0 + c, y: y0), control1: CGPoint(x: x0, y: y0 + c * 0.30),
        control2: CGPoint(x: x0 + c * 0.30, y: y0))
    p.closeSubpath()
    return p
}

func linear(_ ctx: CGContext, _ path: CGPath, _ top: CGColor, _ bottom: CGColor, _ rect: CGRect) {
    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()
    let g = CGGradient(
        colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [top, bottom] as CFArray, locations: [0, 1])!
    // y grows downward (flipped context): top color at minY.
    ctx.drawLinearGradient(
        g, start: CGPoint(x: rect.midX, y: rect.minY), end: CGPoint(x: rect.midX, y: rect.maxY), options: [])
    ctx.restoreGState()
}

func render(px: Int) -> CGImage {
    let s = CGFloat(px)
    let u = s / 1024  // design units are on a 1024 grid
    let ctx = CGContext(
        data: nil, width: px, height: px, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.translateBy(x: 0, y: s)
    ctx.scaleBy(x: 1, y: -1)  // top-left origin
    ctx.interpolationQuality = .high

    let tiny = px <= 16
    let small = px <= 32
    let rich = px >= 128

    // Body: Apple's 824/1024 icon grid, centered slightly high for the shadow.
    let body = CGRect(x: 100 * u, y: 92 * u, width: 824 * u, height: 824 * u)
    let bodyPath = squircle(body, radius: 185 * u)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -10 * u), blur: max(1, 26 * u), color: color(0x000000, 0.35))
    ctx.addPath(bodyPath)
    ctx.setFillColor(color(0x1A2140))
    ctx.fillPath()
    ctx.restoreGState()
    linear(ctx, bodyPath, color(0x33407A), color(0x111733), body)
    if rich {
        // Soft sheen across the top third.
        ctx.saveGState()
        ctx.addPath(bodyPath)
        ctx.clip()
        let sheen = CGRect(x: body.minX, y: body.minY, width: body.width, height: body.height * 0.45)
        linear(ctx, CGPath(rect: sheen, transform: nil), color(0xFFFFFF, 0.10), color(0xFFFFFF, 0), sheen)
        ctx.restoreGState()
        ctx.addPath(squircle(body.insetBy(dx: 1.5 * u, dy: 1.5 * u), radius: 183 * u))
        ctx.setStrokeColor(color(0xFFFFFF, 0.10))
        ctx.setLineWidth(3 * u)
        ctx.strokePath()
    }

    // Two half-windows. Small sizes enlarge them and snap the gap to whole pixels.
    let inset: CGFloat = tiny ? 112 : small ? 118 : 128
    let area = body.insetBy(dx: inset * u, dy: (inset + (tiny ? 70 : small ? 80 : 100)) * u)
    let gap: CGFloat = tiny ? 1.25 : small ? 2 : 30 * u
    let snap = { (v: CGFloat) -> CGFloat in small ? v.rounded() : v }
    let left = CGRect(
        x: snap(area.minX), y: snap(area.minY),
        width: snap(area.midX - gap / 2) - snap(area.minX), height: snap(area.maxY) - snap(area.minY))
    let right = CGRect(x: left.maxX + gap, y: left.minY, width: snap(area.maxX) - left.maxX - gap, height: left.height)
    let r = (tiny ? 60 : small ? 52 : 40) * u
    let bar = 78 * u

    func window(_ rect: CGRect, top: CGColor, bottom: CGColor, barColor: CGColor, lift: CGFloat) {
        let path = CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil)
        ctx.saveGState()
        if !small {
            ctx.setShadow(offset: CGSize(width: 0, height: -lift * u), blur: 30 * u, color: color(0x000000, 0.40))
        }
        ctx.addPath(path)
        ctx.setFillColor(bottom)
        ctx.fillPath()
        ctx.restoreGState()
        linear(ctx, path, top, bottom, rect)
        if !tiny {
            ctx.saveGState()
            ctx.addPath(path)
            ctx.clip()
            ctx.setFillColor(barColor)
            ctx.fill(CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: bar))
            ctx.restoreGState()
        }
    }
    window(left, top: color(0xFFFFFF), bottom: color(0xDCE3F2), barColor: color(0x9FB0D8, 0.55), lift: 8)
    window(right, top: color(0xFFC25A), bottom: color(0xFF6B3D), barColor: color(0xFFFFFF, 0.22), lift: 14)

    if rich {
        // Snap guide: a glowing vertical seam that overshoots both windows.
        let x = (left.maxX + right.minX) / 2
        let ext = 64 * u
        ctx.saveGState()
        ctx.setShadow(offset: .zero, blur: 24 * u, color: color(0x6FE2FF, 0.9))
        ctx.setStrokeColor(color(0x8BE9FF))
        ctx.setLineWidth(10 * u)
        ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: x, y: left.minY - ext))
        ctx.addLine(to: CGPoint(x: x, y: left.minY - 18 * u))
        ctx.move(to: CGPoint(x: x, y: left.maxY + 18 * u))
        ctx.addLine(to: CGPoint(x: x, y: left.maxY + ext))
        ctx.strokePath()
        ctx.restoreGState()
    }
    if rich {
        // Traffic-light dots on the left window, a single grab dot on the right.
        let d = 22 * u
        let cy = left.minY + bar / 2
        for (i, c) in [0xFF6159, 0xFFBD2E, 0x28C941].enumerated() {
            let cx = left.minX + 40 * u + CGFloat(i) * 36 * u
            ctx.setFillColor(color(UInt32(c)))
            ctx.fillEllipse(in: CGRect(x: cx - d / 2, y: cy - d / 2, width: d, height: d))
        }
        // Content lines suggest real windows without becoming texture at mid sizes.
        for (rect, c) in [(left, color(0x7D8FBF, 0.35)), (right, color(0xFFFFFF, 0.40))] {
            for (i, w) in [0.70, 0.52, 0.62].enumerated() {
                let y = rect.minY + bar + 52 * u + CGFloat(i) * 56 * u
                let line = CGRect(x: rect.minX + 40 * u, y: y, width: (rect.width - 80 * u) * w, height: 22 * u)
                ctx.addPath(CGPath(roundedRect: line, cornerWidth: 11 * u, cornerHeight: 11 * u, transform: nil))
                ctx.setFillColor(c)
                ctx.fillPath()
            }
        }
    }
    return ctx.makeImage()!
}

func writePNG(_ img: CGImage, _ url: URL) {
    let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, img, nil)
    precondition(CGImageDestinationFinalize(dest), "failed to write \(url.path)")
}

let args = CommandLine.arguments
let here = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
let output =
    args.count > 1
    ? URL(fileURLWithPath: args[1]) : here.deletingLastPathComponent().appendingPathComponent("AppIcon.icns")
let work = FileManager.default.temporaryDirectory.appendingPathComponent("AppIcon-\(UUID().uuidString)")
let iconset = work.appendingPathComponent("AppIcon.iconset")
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

var rendered: [Int: CGImage] = [:]
for pt in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let px = pt * scale
        let img = rendered[px] ?? render(px: px)
        rendered[px] = img
        writePNG(img, iconset.appendingPathComponent("icon_\(pt)x\(pt)\(scale == 2 ? "@2x" : "").png"))
    }
}
if args.count > 2 {
    let preview = URL(fileURLWithPath: args[2])
    try FileManager.default.createDirectory(at: preview, withIntermediateDirectories: true)
    for (px, img) in rendered { writePNG(img, preview.appendingPathComponent("icon_\(px).png")) }
}
let p = Process()
p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
p.arguments = ["-c", "icns", iconset.path, "-o", output.path]
try p.run()
p.waitUntilExit()
precondition(p.terminationStatus == 0, "iconutil failed")
try? FileManager.default.removeItem(at: work)
print("wrote \(output.path)")
