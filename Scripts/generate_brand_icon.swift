#!/usr/bin/env swift
//
// generate_brand_icon.swift
//
// Draws the Prompts Pro brand mark — a "thinking" brain/thought-bubble
// (scalloped cloud outline) with a 3-dot ellipsis and a speech tail, in the
// warm orange brand gradient — and exports:
//   • iOS app icon: light / dark / tinted 1024 PNGs
//   • a transparent in-app logo PNG (BrandLogo)
// The macOS sizes are downscaled from the light icon by the caller (sips).
//
// Run from repo root:  swift Scripts/generate_brand_icon.swift

import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let fm = FileManager.default
let cwd = fm.currentDirectoryPath

// MARK: - Output helpers

func makeContext(_ px: Int) -> CGContext {
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let c = CGContext(data: nil, width: px, height: px, bitsPerComponent: 8,
                      bytesPerRow: 0, space: cs,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.interpolationQuality = .high
    c.setAllowsAntialiasing(true)
    c.setShouldAntialias(true)
    return c
}

func save(_ image: CGImage, to path: String) {
    let url = URL(fileURLWithPath: path)
    try? fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        print("✖︎ cannot create \(path)"); return
    }
    CGImageDestinationAddImage(dest, image, nil)
    CGImageDestinationFinalize(dest)
    print("✓ \(path)")
}

func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
    CGColor(red: r/255, green: g/255, blue: b/255, alpha: a)
}

// MARK: - Brand colours (warm orange gradient, matches the reference mark)
let orangeTop = rgb(255, 165, 40)   // #FFA528
let orangeBot = rgb(240, 78,  28)   // #F04E1C

// MARK: - The mark geometry

/// Scalloped "thought cloud / brain" outline centred in a CxC canvas.
func cloudPath(_ C: CGFloat) -> CGPath {
    let cx = C/2, cy = C*0.545      // sit the cloud a touch high to leave room for the tail
    let baseR = C * 0.250
    let rPeak = baseR * 1.16
    let rValley = baseR * 0.88
    let M = 11
    func pt(_ ang: CGFloat, _ rad: CGFloat) -> CGPoint {
        CGPoint(x: cx + cos(ang) * rad, y: cy + sin(ang) * rad)
    }
    var valleys: [CGPoint] = [], peaks: [CGPoint] = []
    for j in 0..<M {
        peaks.append(pt(CGFloat(2*j) * .pi / CGFloat(M), rPeak))
        valleys.append(pt(CGFloat(2*j+1) * .pi / CGFloat(M), rValley))
    }
    let p = CGMutablePath()
    p.move(to: valleys[M-1])
    for j in 0..<M { p.addQuadCurve(to: valleys[j], control: peaks[j]) }
    p.closeSubpath()
    return p
}

/// Speech-bubble tail — a small pointer hanging from the lower-centre of the cloud.
func tailPath(_ C: CGFloat) -> CGPath {
    let cx = C/2, cy = C*0.545
    let baseR = C * 0.250
    let bottom = cy - baseR * 0.96
    let p = CGMutablePath()
    p.move(to: CGPoint(x: cx - C*0.055, y: bottom + C*0.02))
    p.addLine(to: CGPoint(x: cx - C*0.085, y: bottom - C*0.115)) // tip, slightly left
    p.addLine(to: CGPoint(x: cx + C*0.030, y: bottom + C*0.02))
    return p
}

/// Three-dot ellipsis, centred.
func dotsPath(_ C: CGFloat) -> CGPath {
    let cx = C/2, cy = C*0.545
    let r = C * 0.030
    let gap = C * 0.105
    let p = CGMutablePath()
    for dx in [-gap, 0, gap] {
        p.addEllipse(in: CGRect(x: cx + dx - r, y: cy - r, width: 2*r, height: 2*r))
    }
    return p
}

/// The full mark as a single fillable path (outline stroked to fill + dots).
func markFillPath(_ C: CGFloat) -> CGPath {
    let strokeW = C * 0.052
    let combined = CGMutablePath()
    combined.addPath(cloudPath(C).copy(strokingWithWidth: strokeW, lineCap: .round, lineJoin: .round, miterLimit: 10))
    combined.addPath(tailPath(C).copy(strokingWithWidth: strokeW, lineCap: .round, lineJoin: .round, miterLimit: 10))
    combined.addPath(dotsPath(C))
    return combined
}

/// Fill the mark with a vertical gradient (or a flat colour for tinted/mono).
func drawMark(_ ctx: CGContext, _ C: CGFloat, mono: CGColor? = nil) {
    ctx.saveGState()
    ctx.addPath(markFillPath(C))
    ctx.clip()
    if let mono {
        ctx.setFillColor(mono)
        ctx.fill(CGRect(x: 0, y: 0, width: C, height: C))
    } else {
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        let grad = CGGradient(colorsSpace: cs, colors: [orangeTop, orangeBot] as CFArray, locations: [0, 1])!
        ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: C), end: CGPoint(x: 0, y: C*0.12), options: [])
    }
    ctx.restoreGState()
}

// MARK: - Backgrounds (liquid-glass feel)

func fillVerticalGradient(_ ctx: CGContext, _ C: CGFloat, _ top: CGColor, _ bottom: CGColor) {
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let grad = CGGradient(colorsSpace: cs, colors: [top, bottom] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: C), end: CGPoint(x: 0, y: 0), options: [])
}

/// A soft top-left glass highlight sweep.
func glassSheen(_ ctx: CGContext, _ C: CGFloat, strength: CGFloat) {
    ctx.saveGState()
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let grad = CGGradient(colorsSpace: cs,
                          colors: [CGColor(gray: 1, alpha: strength), CGColor(gray: 1, alpha: 0)] as CFArray,
                          locations: [0, 1])!
    ctx.drawRadialGradient(grad,
                           startCenter: CGPoint(x: C*0.32, y: C*0.80), startRadius: 0,
                           endCenter: CGPoint(x: C*0.32, y: C*0.80), endRadius: C*0.75,
                           options: [])
    ctx.restoreGState()
}

// MARK: - Renderers

enum Style { case light, dark, tinted, transparentMark }

func render(_ px: Int, _ style: Style) -> CGImage {
    let C = CGFloat(px)
    let ctx = makeContext(px)
    switch style {
    case .light:
        fillVerticalGradient(ctx, C, rgb(255, 249, 244), rgb(255, 233, 216)) // warm white glass
        glassSheen(ctx, C, strength: 0.55)
        drawMark(ctx, C)
    case .dark:
        fillVerticalGradient(ctx, C, rgb(38, 30, 25), rgb(12, 11, 10))       // warm near-black glass
        glassSheen(ctx, C, strength: 0.10)
        drawMark(ctx, C)
    case .tinted:
        // Apple tinted spec: greyscale content on black; the system applies the tint.
        ctx.setFillColor(CGColor(gray: 0, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: C, height: C))
        drawMark(ctx, C, mono: CGColor(gray: 0.92, alpha: 1))
    case .transparentMark:
        drawMark(ctx, C) // just the orange mark on transparency
    }
    return ctx.makeImage()!
}

// MARK: - Emit

let iosIcon = "\(cwd)/ClaudeSkills/Assets.xcassets/AppIcon.appiconset"
let logoSet = "\(cwd)/ClaudeSkills/Assets.xcassets/BrandLogo.imageset"

save(render(1024, .light),           to: "\(iosIcon)/AppIcon-1024.png")
save(render(1024, .dark),            to: "\(iosIcon)/AppIcon-1024-dark.png")
save(render(1024, .tinted),          to: "\(iosIcon)/AppIcon-1024-tinted.png")
save(render(1024, .transparentMark), to: "\(logoSet)/BrandLogo.png")

// Preview copy for quick inspection
save(render(1024, .light), to: "/tmp/brand_preview_light.png")
save(render(1024, .dark),  to: "/tmp/brand_preview_dark.png")
save(render(512,  .transparentMark), to: "/tmp/brand_preview_mark.png")
print("done")
