// make_app_icon.swift: draws Valley's app icon (1024 x 1024 PNGs) with CoreGraphics + ImageIO.
//
//   swift scripts/make_app_icon.swift <out-dir>
//
// Writes three files into <out-dir>:
//   ValleyIcon.png         universal (light) icon, opaque, cream sky
//   ValleyIcon-dark.png    dark appearance, opaque, dark sky
//   ValleyIcon-tinted.png  tinted appearance, grayscale artwork on transparent
//
// The artwork is dawn over a valley, seen from across it: a large sun (Valley accent #DB3C48) half
// risen behind a far sage ridge, with a deep green near ridge in front. The skyline is the far
// ridge's crest alone, one smooth curve rising to the right, and the sun sits on that slope, right of
// centre. Four shapes, each a clear step in value, so it still reads at 40 px.
// No text, no book, no rays (a rayed red sun echoes the Rising Sun flag), and no V, gap or pair of
// mounds in the silhouette (at icon size those read as something else).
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
    /// Halo around the sun; `reach` is its outer edge as a multiple of the sun's radius.
    /// Nil in the tinted variant, where a soft halo would only show as a grey smudge.
    let glow: (color: RGBA, reach: CGFloat)?
    let sunTop: RGBA
    let sunBottom: RGBA
    /// Each ridge goes from its crest colour along the top edge to its floor colour lower down.
    /// The far ridge is paler at the floor, like morning mist, so the near ridge stands clear of it.
    let farRidgeCrest: RGBA
    let farRidgeFloor: RGBA
    let nearRidgeCrest: RGBA
    let nearRidgeFloor: RGBA
    let opaque: Bool
}

let accent: UInt32 = 0xDB3C48

let light = Palette(
    skyTop: RGBA(hex: 0xFAF4EB),
    skyBottom: RGBA(hex: 0xF2E3D0),
    glow: (RGBA(hex: accent, alpha: 0.14), 1.9),
    sunTop: RGBA(hex: 0xE24B57),
    sunBottom: RGBA(hex: 0xCD3340),
    farRidgeCrest: RGBA(hex: 0x93BCAB),
    farRidgeFloor: RGBA(hex: 0xBCD7C9),
    nearRidgeCrest: RGBA(hex: 0x1F5C51),
    nearRidgeFloor: RGBA(hex: 0x184A42),
    opaque: true
)

let dark = Palette(
    skyTop: RGBA(hex: 0x0B1317),
    skyBottom: RGBA(hex: 0x1C2D32),
    glow: (RGBA(hex: accent, alpha: 0.30), 2.0),
    sunTop: RGBA(hex: 0xE8545F),
    sunBottom: RGBA(hex: 0xD03844),
    farRidgeCrest: RGBA(hex: 0x2F665B),
    farRidgeFloor: RGBA(hex: 0x3C7769),
    nearRidgeCrest: RGBA(hex: 0x173F38),
    nearRidgeFloor: RGBA(hex: 0x10302A),
    opaque: true
)

/// The system colours a tinted icon by brightness, so the three shapes are three flat greys:
/// the sun brightest, then the far ridge, then the near ridge.
let tinted = Palette(
    skyTop: nil,
    skyBottom: nil,
    glow: nil,
    sunTop: RGBA(gray: 1.0),
    sunBottom: RGBA(gray: 1.0),
    farRidgeCrest: RGBA(gray: 0.60),
    farRidgeFloor: RGBA(gray: 0.60),
    nearRidgeCrest: RGBA(gray: 0.30),
    nearRidgeFloor: RGBA(gray: 0.30),
    opaque: false
)

// MARK: Geometry (CoreGraphics origin is bottom-left)

let sunCenter = CGPoint(x: 626, y: 610)
let sunRadius: CGFloat = 262

/// A ridge's crest: one cubic Bezier that starts and ends just past the left and right edges.
struct Crest {
    let start: CGPoint, control1: CGPoint, control2: CGPoint, end: CGPoint
}

/// Far ridge: the whole skyline, rising gently from left to right and crossing the sun's lower half.
let farCrest = Crest(start: CGPoint(x: -40, y: 424), control1: CGPoint(x: 330, y: 420),
                     control2: CGPoint(x: 620, y: 662), end: CGPoint(x: 1064, y: 650))

/// Near ridge: low and in front, falling away to the right. It stays well below the skyline.
let nearCrest = Crest(start: CGPoint(x: -40, y: 360), control1: CGPoint(x: 300, y: 384),
                      control2: CGPoint(x: 640, y: 214), end: CGPoint(x: 1064, y: 222))

/// Heights each ridge's gradient runs between: floor colour at `low`, crest colour at `high`.
let farShade = (low: CGFloat(312), high: CGFloat(650))
let nearShade = (low: CGFloat(0), high: CGFloat(372))

/// A ridge as a closed shape: along the crest, then straight down past the bottom edge.
func ridgePath(_ crest: Crest) -> CGPath {
    let p = CGMutablePath()
    p.move(to: CGPoint(x: crest.start.x, y: -60))
    p.addLine(to: crest.start)
    p.addCurve(to: crest.end, control1: crest.control1, control2: crest.control2)
    p.addLine(to: CGPoint(x: crest.end.x, y: -60))
    p.closeSubpath()
    return p
}

func sunPath() -> CGPath {
    CGPath(ellipseIn: CGRect(x: sunCenter.x - sunRadius, y: sunCenter.y - sunRadius,
                             width: sunRadius * 2, height: sunRadius * 2), transform: nil)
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

    // Glow, filled in under the sun as well, so the sun's antialiased edge sits on the glow, not the sky
    if let glow = palette.glow,
       let gradient = CGGradient(colorsSpace: space,
                                 colors: [glow.color.cg(space), glow.color.with(alpha: 0).cg(space)] as CFArray,
                                 locations: [0, 1]) {
        ctx.drawRadialGradient(gradient, startCenter: sunCenter, startRadius: sunRadius * 0.92,
                               endCenter: sunCenter, endRadius: sunRadius * glow.reach,
                               options: [.drawsBeforeStartLocation])
    }

    // Sun, then the far ridge across its lower half, then the near ridge in front
    fill(ctx, sunPath(), top: palette.sunTop, bottom: palette.sunBottom,
         from: sunCenter.y - sunRadius, to: sunCenter.y + sunRadius, space: space)
    fill(ctx, ridgePath(farCrest), top: palette.farRidgeCrest, bottom: palette.farRidgeFloor,
         from: farShade.low, to: farShade.high, space: space)
    fill(ctx, ridgePath(nearCrest), top: palette.nearRidgeCrest, bottom: palette.nearRidgeFloor,
         from: nearShade.low, to: nearShade.high, space: space)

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
