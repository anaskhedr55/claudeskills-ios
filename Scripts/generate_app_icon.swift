#!/usr/bin/env swift

// generate_app_icon.swift
//
// Renders the Claude Skills app icon as a 12-ray sunburst on a warm
// terracotta gradient. Produces Light, Dark, and Tinted (monochrome)
// variants at 1024×1024 each, then writes a single-size iOS 26
// Contents.json that lets Xcode resize for every slot automatically.
//
// Run from repo root:
//   swift Scripts/generate_app_icon.swift

import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

// MARK: - Paths

let fm = FileManager.default
let cwd = fm.currentDirectoryPath
let iconRoot = "\(cwd)/ClaudeSkills/Assets.xcassets/AppIcon.appiconset"
let brandColorset = "\(cwd)/ClaudeSkills/Assets.xcassets/BrandAccent.colorset/Contents.json"

guard fm.fileExists(atPath: iconRoot) else {
    print("✖︎ AppIcon.appiconset not found at \(iconRoot)")
    exit(1)
}

// MARK: - Brand color

struct ColorComponents { let r: CGFloat; let g: CGFloat; let b: CGFloat }

func readBrandColor() -> ColorComponents {
    guard let data = fm.contents(atPath: brandColorset),
          let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          let colors = json["colors"] as? [[String: Any]],
          let any = colors.first(where: { ($0["appearances"] as? [Any])?.isEmpty != false }),
          let color = any["color"] as? [String: Any],
          let comps = color["components"] as? [String: String],
          let r = Double(comps["red"] ?? ""),
          let g = Double(comps["green"] ?? ""),
          let b = Double(comps["blue"] ?? "")
    else {
        return ColorComponents(r: 0.851, g: 0.467, b: 0.341)
    }
    return ColorComponents(r: CGFloat(r), g: CGFloat(g), b: CGFloat(b))
}

let brand = readBrandColor()
print("Brand color: R=\(brand.r) G=\(brand.g) B=\(brand.b)")

// MARK: - Icon variant

enum IconVariant: String, CaseIterable {
    case light, dark, tinted

    var filename: String {
        switch self {
        case .light:  return "AppIcon-1024.png"
        case .dark:   return "AppIcon-1024-dark.png"
        case .tinted: return "AppIcon-1024-tinted.png"
        }
    }
}

// MARK: - Render 1024 master for a variant

func render(_ variant: IconVariant) -> CGImage? {
    let size: CGFloat = 1024
    let bytesPerRow = 4 * Int(size)
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil,
        width: Int(size),
        height: Int(size),
        bitsPerComponent: 8,
        bytesPerRow: bytesPerRow,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        return nil
    }

    // Background per variant
    switch variant {
    case .light:
        let top = CGColor(red: min(brand.r + 0.06, 1), green: min(brand.g + 0.06, 1), blue: min(brand.b + 0.06, 1), alpha: 1)
        let bot = CGColor(red: max(brand.r - 0.16, 0), green: max(brand.g - 0.18, 0), blue: max(brand.b - 0.18, 0), alpha: 1)
        fillVerticalGradient(ctx: ctx, size: size, top: top, bottom: bot, colorSpace: colorSpace)

    case .dark:
        // Darker, richer terracotta with a deeper bottom for OLED contrast.
        let top = CGColor(red: max(brand.r - 0.18, 0), green: max(brand.g - 0.20, 0), blue: max(brand.b - 0.22, 0), alpha: 1)
        let bot = CGColor(red: 0.08, green: 0.06, blue: 0.05, alpha: 1)
        fillVerticalGradient(ctx: ctx, size: size, top: top, bottom: bot, colorSpace: colorSpace)

    case .tinted:
        // System provides the tint — render on transparent so the symbol
        // gets tinted automatically.
        ctx.clear(CGRect(x: 0, y: 0, width: size, height: size))
    }

    // Top-center inner highlight (skip for tinted)
    if variant != .tinted {
        let highlight = [
            CGColor(red: 1, green: 1, blue: 1, alpha: 0.18),
            CGColor(red: 1, green: 1, blue: 1, alpha: 0.0)
        ] as CFArray
        if let hl = CGGradient(colorsSpace: colorSpace, colors: highlight, locations: [0, 1]) {
            ctx.drawRadialGradient(
                hl,
                startCenter: CGPoint(x: size / 2, y: size * 0.80),
                startRadius: 0,
                endCenter: CGPoint(x: size / 2, y: size * 0.80),
                endRadius: size * 0.55,
                options: []
            )
        }
    }

    // 12-ray sunburst.
    let rayColor: CGColor = (variant == .tinted)
        ? CGColor(red: 1, green: 1, blue: 1, alpha: 1)
        : CGColor(red: 0.99, green: 0.97, blue: 0.94, alpha: 1)
    drawSunburst(
        ctx: ctx,
        center: CGPoint(x: size / 2, y: size / 2),
        outerRadius: size * 0.36,
        innerRadius: size * 0.10,
        rayCount: 12,
        rayHalfWidth: size * 0.025,
        color: rayColor
    )

    // Center cap circle for a clean focal point.
    ctx.setFillColor(rayColor)
    let capR: CGFloat = size * 0.06
    ctx.fillEllipse(in: CGRect(x: size / 2 - capR, y: size / 2 - capR, width: capR * 2, height: capR * 2))

    return ctx.makeImage()
}

// MARK: - Helpers

func fillVerticalGradient(ctx: CGContext, size: CGFloat, top: CGColor, bottom: CGColor, colorSpace: CGColorSpace) {
    let colors = [top, bottom] as CFArray
    guard let g = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0, 1]) else { return }
    ctx.drawLinearGradient(
        g,
        start: CGPoint(x: size / 2, y: size),
        end: CGPoint(x: size / 2, y: 0),
        options: []
    )
}

func drawSunburst(ctx: CGContext, center c: CGPoint, outerRadius outer: CGFloat, innerRadius inner: CGFloat, rayCount n: Int, rayHalfWidth w: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.setFillColor(color)
    for i in 0..<n {
        let angle = (CGFloat(i) / CGFloat(n)) * .pi * 2 - .pi / 2 // start at 12 o'clock
        let perp  = angle + .pi / 2

        let tip       = CGPoint(x: c.x + cos(angle) * outer, y: c.y + sin(angle) * outer)
        let baseLeft  = CGPoint(x: c.x + cos(angle) * inner + cos(perp) * w, y: c.y + sin(angle) * inner + sin(perp) * w)
        let baseRight = CGPoint(x: c.x + cos(angle) * inner - cos(perp) * w, y: c.y + sin(angle) * inner - sin(perp) * w)
        let tipLeft   = CGPoint(x: tip.x + cos(perp) * w * 0.42, y: tip.y + sin(perp) * w * 0.42)
        let tipRight  = CGPoint(x: tip.x - cos(perp) * w * 0.42, y: tip.y - sin(perp) * w * 0.42)

        let path = CGMutablePath()
        path.move(to: baseLeft)
        path.addLine(to: tipLeft)
        path.addQuadCurve(to: tipRight, control: tip) // rounded tip
        path.addLine(to: baseRight)
        path.addQuadCurve(to: baseLeft, control: c)   // rounded base toward center
        path.closeSubpath()
        ctx.addPath(path)
        ctx.fillPath()
    }
    ctx.restoreGState()
}

// MARK: - PNG writer

func writePNG(_ image: CGImage, to path: String) throws {
    guard let dest = CGImageDestinationCreateWithURL(
        URL(fileURLWithPath: path) as CFURL,
        UTType.png.identifier as CFString,
        1,
        nil
    ) else {
        throw NSError(domain: "icon", code: 1, userInfo: [NSLocalizedDescriptionKey: "Cannot create CGImageDestination at \(path)"])
    }
    CGImageDestinationAddImage(dest, image, nil)
    guard CGImageDestinationFinalize(dest) else {
        throw NSError(domain: "icon", code: 2, userInfo: [NSLocalizedDescriptionKey: "Failed to finalize PNG at \(path)"])
    }
}

// MARK: - Clean up old sliced files

let oldSlicedFiles = [
    "AppIcon-20.png", "AppIcon-20@2x.png", "AppIcon-20@3x.png",
    "AppIcon-29.png", "AppIcon-29@2x.png", "AppIcon-29@3x.png",
    "AppIcon-40.png", "AppIcon-40@2x.png", "AppIcon-40@3x.png",
    "AppIcon-60@2x.png", "AppIcon-60@3x.png",
    "AppIcon-76.png", "AppIcon-76@2x.png",
    "AppIcon-83.5@2x.png"
]
for name in oldSlicedFiles {
    let p = "\(iconRoot)/\(name)"
    if fm.fileExists(atPath: p) {
        try? fm.removeItem(atPath: p)
        print("× removed legacy slice \(name)")
    }
}

// MARK: - Generate all 3 variants

for variant in IconVariant.allCases {
    guard let image = render(variant) else {
        print("✖︎ Failed to render \(variant)")
        exit(1)
    }
    let out = "\(iconRoot)/\(variant.filename)"
    do {
        try writePNG(image, to: out)
        print("✓ Wrote \(variant.filename) (\(variant))")
    } catch {
        print("✖︎ \(variant): \(error.localizedDescription)")
    }
}

// MARK: - Contents.json (iOS 26 single-size universal + dark + tinted)

let contents: [String: Any] = [
    "info": ["author": "xcode", "version": 1],
    "images": [
        // Light (default)
        [
            "idiom": "universal",
            "platform": "ios",
            "size": "1024x1024",
            "filename": "AppIcon-1024.png"
        ],
        // Dark
        [
            "idiom": "universal",
            "platform": "ios",
            "size": "1024x1024",
            "filename": "AppIcon-1024-dark.png",
            "appearances": [
                ["appearance": "luminosity", "value": "dark"]
            ]
        ],
        // Tinted (monochrome — system applies tint)
        [
            "idiom": "universal",
            "platform": "ios",
            "size": "1024x1024",
            "filename": "AppIcon-1024-tinted.png",
            "appearances": [
                ["appearance": "luminosity", "value": "tinted"]
            ]
        ]
    ]
]

if let data = try? JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys]),
   let str = String(data: data, encoding: .utf8) {
    let outPath = "\(iconRoot)/Contents.json"
    try? str.write(toFile: outPath, atomically: true, encoding: .utf8)
    print("✓ Wrote Contents.json with Light/Dark/Tinted variants")
}

print("Done.")
