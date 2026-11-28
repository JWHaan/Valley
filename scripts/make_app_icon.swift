// make_app_icon.swift: draws Valley's app icon (1024 x 1024 PNGs) with CoreGraphics + ImageIO.
//
//   swift scripts/make_app_icon.swift <out-dir>
//
// Writes three files into <out-dir>:
//   ValleyIcon.png         universal (light) icon, opaque
//   ValleyIcon-dark.png    dark appearance, opaque, dark sky
//   ValleyIcon-tinted.png  tinted appearance, grayscale artwork on transparent
//
// The artwork is a valley: two soft overlapping hills form a V, a light path runs up into it, and
// a small sun (Valley accent #DB3C48) sits in the gap. No text, no book or bookmark motif.
// Re-run after changing anything below. The output is deterministic.

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let size = 1024

struct RGBA {
    let r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat

    init(hex: UInt32, alpha: CGFloat = 1) {
        r = CGFloat((hex >> 16) & 0xFF) / 255
        g = CGFloat((hex >> 8) & 0xFF) / 255
        b = CGFloat(hex & 0xFF) / 255
        a = alpha
    }

    init(gray: CGFloat, alpha: CGFloat = 1) {
        r = gray; g = gray; b = gray; a = alpha
    }

    func cg(_ space: CGColorSpace) -> CGColor {
        CGColor(colorSpace: space, components: [r, g, b, a]) ?? CGColor(red: r, green: g, blue: b, alpha: a)
    }

    func with(alpha: CGFloat) -> RGBA {
        RGBA(r: r, g: g, b: b, a: alpha)
    }

    private init(r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat) {
        self.r = r; self.g = g; self.b = b; self.a = a
    }
}

struct Palette {
    /// Nil = transparent background (tinted variant).
    let skyTop: RGBA?
    let skyBottom: RGBA?
    let sun: RGBA
    let glow: RGBA
    let backHill: RGBA
    let backHillShade: RGBA
    let frontHill: RGBA
    let frontHillShade: RGBA
    let path: RGBA
    let opaque: Bool
}

let accent: UInt32 = 0xDB3C48

let light = Palette(
    skyTop: RGBA(hex: 0xFAF4EB),
    skyBottom: RGBA(hex: 0xF2E3D0),
    sun: RGBA(hex: accent),
    glow: RGBA(hex: accent, alpha: 0.20),
    backHill: RGBA(hex: 0x3F8F7F),
    backHillShade: RGBA(hex: 0x2F7768),
    frontHill: RGBA(hex: 0x1F5C51),
    frontHillShade: RGBA(hex: 0x16473F),
    path: RGBA(hex: 0xF7ECDD),
    opaque: true
)

let dark = Palette(
    skyTop: RGBA(hex: 0x0D171C),
    skyBottom: RGBA(hex: 0x1C2E33),
    sun: RGBA(hex: accent),
    glow: RGBA(hex: accent, alpha: 0.28),
    backHill: RGBA(hex: 0x3A8273),
    backHillShade: RGBA(hex: 0x2B6A5D),
    frontHill: RGBA(hex: 0x24635A),
    frontHillShade: RGBA(hex: 0x1A4D45),
    path: RGBA(hex: 0xE6D8C6, alpha: 0.92),
    opaque: true
)

let tinted = Palette(
    skyTop: nil,
    skyBottom: nil,
    sun: RGBA(gray: 1.0),
    glow: RGBA(gray: 1.0, alpha: 0.22),
    backHill: RGBA(gray: 0.50),
    backHillShade: RGBA(gray: 0.44),
    frontHill: RGBA(gray: 0.72),
    frontHillShade: RGBA(gray: 0.64),
    path: RGBA(gray: 0.96),
    opaque: false
)

// MARK: Geometry (CoreGraphics origin is bottom-left)

let sunCenter = CGPoint(x: 512, y: 462)
let sunRadius: CGFloat = 104

/// The valley floor: where the two slopes meet, running from the gap (top) to the viewer (bottom).
/// Both hills share this edge and the path is drawn along it, so there is no visible seam.
let floorTop = CGPoint(x: 512, y: 300)
let floorControl1 = CGPoint(x: 548, y: 214)
let floorControl2 = CGPoint(x: 410, y: 80)
let floorBottom = CGPoint(x: 548, y: -150)

func floorPoint(_ t: CGFloat) -> CGPoint {
    let u = 1 - t
    let a = u * u * u, b = 3 * u * u * t, c = 3 * u * t * t, d = t * t * t
    return CGPoint(x: a * floorTop.x + b * floorControl1.x + c * floorControl2.x + d * floorBottom.x,
                   y: a * floorTop.y + b * floorControl1.y + c * floorControl2.y + d * floorBottom.y)
}

/// Right-hand hill, behind: a soft shoulder from the right edge falling into the valley floor.
func backHillPath() -> CGPath {
    let p = CGMutablePath()
    p.move(to: CGPoint(x: 1024, y: -150))
    p.addLine(to: CGPoint(x: 1024, y: 742))
    p.addCurve(to: floorTop, control1: CGPoint(x: 772, y: 730), control2: CGPoint(x: 616, y: 436))
    p.addCurve(to: floorBottom, control1: floorControl1, control2: floorControl2)
    p.closeSubpath()
    return p
}

/// Left-hand hill, in front: a lower shoulder from the left edge falling into the valley floor.
func frontHillPath() -> CGPath {
    let p = CGMutablePath()
    p.move(to: CGPoint(x: 0, y: -150))
    p.addLine(to: CGPoint(x: 0, y: 676))
    p.addCurve(to: floorTop, control1: CGPoint(x: 262, y: 664), control2: CGPoint(x: 404, y: 420))
    p.addCurve(to: floorBottom, control1: floorControl1, control2: floorControl2)
    p.closeSubpath()
    return p
}

/// The path: a tapered stroke along the valley floor, a few pixels wide at the gap and wide at
/// the bottom edge (nearest the viewer). Drawn as overlapping discs so the taper is smooth.
func drawPath(_ ctx: CGContext, color: CGColor) {
    ctx.saveGState()
    ctx.setFillColor(color)
    let steps = 600
    let path = CGMutablePath()
    for i in 12...steps {   // starts just below the gap, so the path never touches the sky
        let t = CGFloat(i) / CGFloat(steps)
        let point = floorPoint(t)
        let radius = 3 + 120 * pow(t, 1.6)
        path.addEllipse(in: CGRect(x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2))
    }
    ctx.addPath(path)
    ctx.fillPath(using: .winding)
    ctx.restoreGState()
}

// MARK: Drawing

func linearGradient(_ space: CGColorSpace, _ top: RGBA, _ bottom: RGBA) -> CGGradient? {
    CGGradient(colorsSpace: space, colors: [bottom.cg(space), top.cg(space)] as CFArray, locations: [0, 1])
}

func fill(_ ctx: CGContext, _ path: CGPath, top: RGBA, bottom: RGBA, from y0: CGFloat, to y1: CGFloat,
          space: CGColorSpace) {
    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()
    if let gradient = linearGradient(space, top, bottom) {
        ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: y0), end: CGPoint(x: 0, y: y1),
                               options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    } else {
        ctx.setFillColor(top.cg(space))
        ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))
    }
    ctx.restoreGState()
}

func draw(_ palette: Palette) -> CGImage? {
    guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
    let alphaInfo: CGImageAlphaInfo = palette.opaque ? .noneSkipLast : .premultipliedLast
    guard let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                              space: space, bitmapInfo: alphaInfo.rawValue) else { return nil }
    ctx.setShouldAntialias(true)
    ctx.interpolationQuality = .high
    let canvas = CGRect(x: 0, y: 0, width: size, height: size)

    // Sky
    if let top = palette.skyTop, let bottom = palette.skyBottom,
       let sky = linearGradient(space, top, bottom) {
        ctx.drawLinearGradient(sky, start: .zero, end: CGPoint(x: 0, y: size), options: [])
    } else {
        ctx.clear(canvas)
    }

    // Sun glow, then sun
    if let glow = CGGradient(colorsSpace: space,
                             colors: [palette.glow.cg(space), palette.glow.with(alpha: 0).cg(space)] as CFArray,
                             locations: [0, 1]) {
        ctx.drawRadialGradient(glow, startCenter: sunCenter, startRadius: sunRadius * 0.9,
                               endCenter: sunCenter, endRadius: sunRadius * 2.5, options: [])
    }
    ctx.setFillColor(palette.sun.cg(space))
    ctx.fillEllipse(in: CGRect(x: sunCenter.x - sunRadius, y: sunCenter.y - sunRadius,
                               width: sunRadius * 2, height: sunRadius * 2))

    // Hills: back (right) first, then front (left), each lit from above
    fill(ctx, backHillPath(), top: palette.backHill, bottom: palette.backHillShade, from: 0, to: 742, space: space)
    fill(ctx, frontHillPath(), top: palette.frontHill, bottom: palette.frontHillShade, from: 0, to: 676, space: space)

    // Path along the valley floor
    drawPath(ctx, color: palette.path.cg(space))

    return ctx.makeImage()
}

func writePNG(_ image: CGImage, to url: URL) -> Bool {
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        return false
    }
    CGImageDestinationAddImage(dest, image, nil)
    return CGImageDestinationFinalize(dest)
}

// MARK: Main

let args = CommandLine.arguments
guard args.count == 2 else {
    FileHandle.standardError.write(Data("usage: swift make_app_icon.swift <out-dir>\n".utf8))
    exit(2)
}
let outDir = URL(fileURLWithPath: args[1], isDirectory: true)
do {
    try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
} catch {
    FileHandle.standardError.write(Data("cannot create \(outDir.path): \(error.localizedDescription)\n".utf8))
    exit(1)
}

let variants: [(String, Palette)] = [
    ("ValleyIcon.png", light),
    ("ValleyIcon-dark.png", dark),
    ("ValleyIcon-tinted.png", tinted),
]

var failed = false
for (name, palette) in variants {
    let url = outDir.appendingPathComponent(name)
    if let image = draw(palette), writePNG(image, to: url) {
        print("wrote \(url.path)")
    } else {
        FileHandle.standardError.write(Data("failed to draw or write \(name)\n".utf8))
        failed = true
    }
}
exit(failed ? 1 : 0)
