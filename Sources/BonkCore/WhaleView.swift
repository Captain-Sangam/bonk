import AppKit
import SwiftUI

/// The whale's art cut for bending: the body as vertical strips, the near flipper as its own layer.
struct WhaleArt {
    static let stripCount = 64
    /// The flipper's root in the art's pixels (see docs/design/character-prompts.md).
    static let finPivot = CGPoint(x: 1147, y: 205)

    let pixelSize: CGSize
    let strips: [(image: Image, minX: CGFloat, maxX: CGFloat)]
    let fin: Image
    let finRect: CGRect

    static let shipped = WhaleArt(
        body: BonkBrandAssets.whaleBody?.cgImage(forProposedRect: nil, context: nil, hints: nil),
        fin: BonkBrandAssets.whaleFin?.cgImage(forProposedRect: nil, context: nil, hints: nil)
    )

    /// Nil unless both layers exist, match in size, and are at least 3x the drawn width.
    init?(body: CGImage?, fin: CGImage?) {
        guard let body, let fin, body.width == fin.width, body.height == fin.height,
              CGFloat(body.width) >= 3 * WhalePath.width,
              let finRect = Self.opaqueBounds(of: fin), let finImage = fin.cropping(to: finRect)
        else { return nil }
        let width = CGFloat(body.width)
        var strips: [(image: Image, minX: CGFloat, maxX: CGFloat)] = []
        for i in 0..<Self.stripCount {
            let minX = (width * CGFloat(i) / CGFloat(Self.stripCount)).rounded()
            let maxX = (width * CGFloat(i + 1) / CGFloat(Self.stripCount)).rounded()
            // One extra pixel covers the hairline where two anti-aliased strip edges meet.
            let crop = CGRect(x: minX, y: 0, width: min(maxX + 1, width) - minX, height: CGFloat(body.height))
            guard let strip = body.cropping(to: crop) else { return nil }
            strips.append((Image(decorative: strip, scale: 1).interpolation(.high), minX, minX + crop.width))
        }
        pixelSize = CGSize(width: body.width, height: body.height)
        self.strips = strips
        self.fin = Image(decorative: finImage, scale: 1).interpolation(.high)
        self.finRect = finRect
    }

    private static func opaqueBounds(of image: CGImage) -> CGRect? {
        let w = image.width, h = image.height
        var alpha = [UInt8](repeating: 0, count: w * h)
        guard let context = CGContext(data: &alpha, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue)
        else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        var minX = w, minY = h, maxX = -1, maxY = -1
        for y in 0..<h {
            for x in 0..<w where alpha[y * w + x] > 8 {
                minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
            }
        }
        guard maxX >= minX else { return nil }
        return CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
    }
}

/// One display of the agents screen: the full away-screen on the main display, a black playground
/// elsewhere, and the whale's part of the shared swim over either.
struct AgentsDisplayView: View {
    let showsDetails: Bool
    @ObservedObject var monitor: AgentMonitor
    let name: String
    let whale: WhaleView

    var body: some View {
        ZStack {
            if showsDetails {
                AwayScreenView(monitor: monitor, name: name)
            } else {
                Color.black.ignoresSafeArea()
            }
            whale
        }
    }
}

/// This display's part of the whale's swim, breaches and splashes.
struct WhaleView: View {
    let path: WhalePath
    let screenIndex: Int
    let screenFrame: CGRect
    let sessionStartedAt: TimeInterval
    var art: WhaleArt? = .shipped

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.pinnedRenderDate) private var pinnedRenderDate

    private let accent = Color(red: 0.486, green: 0.549, blue: 1.0)   // #7c8cff

    var body: some View {
        // Reduce Motion: no whale and no splash; the screen stays still.
        if !reduceMotion, let art {
            // ponytail: ticks at 60 Hz and draws nothing between appearances; a schedule that
            // sleeps until the next appearance or splash is the upgrade if energy use matters.
            TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
                let elapsed = (pinnedRenderDate ?? timeline.date).timeIntervalSinceReferenceDate - sessionStartedAt
                let pose = path.pose(elapsed: elapsed).flatMap {
                    path.overlaps(screenIndex: screenIndex, x: $0.center.x, halfWidth: WhalePath.width * 0.62) ? $0 : nil
                }
                let splash = path.splash(elapsed: elapsed)
                if pose != nil || splash != nil {
                    Canvas { context, size in
                        if let splash { drawGlass(&context, size: size, splash: splash) }
                        var water = context
                        water.clip(to: spanMask(height: size.height))
                        if let pose { drawWhale(&water, pose: pose, art: art) }
                        if let splash, path.overlaps(screenIndex: screenIndex, x: splash.point.x, halfWidth: 520) {
                            drawPlume(&water, splash: splash)
                        }
                    }
                }
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
        }
    }

    private func local(_ p: CGPoint) -> CGPoint {
        CGPoint(x: p.x - screenFrame.minX, y: screenFrame.maxY - p.y)
    }

    private func spanMask(height: CGFloat) -> Path {
        Path { mask in
            for span in path.spans(for: screenIndex) {
                mask.addRect(CGRect(x: span.minX - screenFrame.minX, y: 0, width: span.maxX - span.minX, height: height))
            }
        }
    }

    /// The body bends along a wave that runs from head to tail and grows toward the fluke.
    /// Each strip is sheared so its edges sit on the wave, so neighbours meet without gaps.
    private func drawWhale(_ context: inout GraphicsContext, pose: WhalePath.Pose, art: WhaleArt) {
        let width = WhalePath.width, scale = width / art.pixelSize.width, height = art.pixelSize.height * scale
        func lift(_ s: Double) -> CGFloat {   // upward displacement at s (0 tail ... 1 head)
            let u = 1 - s
            return CGFloat((2 + 22 * pow(u, 1.8)) * pose.vigour * sin(pose.stroke - 2 * .pi * u))
        }
        func x(_ px: CGFloat) -> CGFloat { (px / art.pixelSize.width - 0.5) * width }
        func s(_ px: CGFloat) -> Double { Double(px / art.pixelSize.width) }

        var whale = context
        whale.blendMode = .plusLighter
        whale.opacity = pose.brightness
        whale.addFilter(.shadow(color: accent.opacity(0.55), radius: 6))
        let centre = local(pose.center)
        whale.drawLayer { layer in
            layer.translateBy(x: centre.x, y: centre.y)
            layer.rotate(by: .radians(-pose.pitch * Double(pose.facing)))
            layer.scaleBy(x: pose.facing, y: CGFloat(pose.roll))
            for strip in art.strips {
                let left = x(strip.minX), right = x(strip.maxX)
                let topLeft = -lift(s(strip.minX)), topRight = -lift(s(strip.maxX))
                let shear = (topRight - topLeft) / (right - left)
                var piece = layer
                piece.concatenate(CGAffineTransform(a: 1, b: shear, c: 0, d: 1, tx: 0, ty: topLeft - shear * left))
                piece.draw(strip.image, in: CGRect(x: left, y: -height / 2, width: right - left, height: height))
            }
            // The near flipper rides the wave at its root and paddles slowly.
            let root = WhaleArt.finPivot
            let slope = Double(lift(s(root.x) + 0.01) - lift(s(root.x) - 0.01)) / (0.02 * Double(width))
            var fin = layer
            fin.translateBy(x: x(root.x), y: (root.y / art.pixelSize.height - 0.5) * height - lift(s(root.x)))
            fin.rotate(by: .radians(-atan(slope) + 0.16 * sin(pose.stroke + 0.6) * (0.6 + 0.4 * pose.vigour)))
            fin.draw(art.fin, in: CGRect(x: (art.finRect.minX - root.x) * scale, y: (art.finRect.minY - root.y) * scale,
                                         width: art.finRect.width * scale, height: art.finRect.height * scale))
        }
    }

    /// Spray thrown up where the whale lands.
    private func drawPlume(_ context: inout GraphicsContext, splash: WhalePath.Splash) {
        let age = splash.age, origin = local(splash.point)
        guard age < 2.4 else { return }
        var spray = context
        spray.blendMode = .plusLighter
        spray.addFilter(.shadow(color: accent.opacity(0.8), radius: 5))
        spray.drawLayer { layer in
            let flash = max(0, 1 - age / 0.6)
            if flash > 0 {
                let r = 170 * (0.5 + age)
                layer.fill(Path(ellipseIn: CGRect(x: origin.x - r, y: origin.y - r * 0.6, width: 2 * r, height: 1.2 * r)),
                           with: .radialGradient(Gradient(colors: [accent.opacity(0.35 * flash), accent.opacity(0)]),
                                                 center: origin, startRadius: 0, endRadius: r))
            }
            let ring = min(age / 1.3, 1)
            if ring < 1 {
                let rw = WhalePath.width * (0.7 + 0.9 * ring), rh = 18 + 28 * ring
                layer.stroke(Path(ellipseIn: CGRect(x: origin.x - rw / 2, y: origin.y - rh / 2, width: rw, height: rh)),
                             with: .color(.white.opacity(0.32 * (1 - ring))), lineWidth: 1.2)
                layer.stroke(Path(ellipseIn: CGRect(x: origin.x - rw * 0.36, y: origin.y - rh * 0.32, width: rw * 0.72, height: rh * 0.64)),
                             with: .color(accent.opacity(0.4 * (1 - ring))), lineWidth: 1)
            }
            for i in 0..<64 {
                let r = { (salt: Int) in WhalePath.unit(path.seed, splash.lap, 100 + i * 8 + salt) }
                let t = age - 0.18 * r(0)
                guard t > 0, t < 1.9 else { continue }
                let angle = (r(1) - 0.5) * 2.1
                let speed = 260 + 400 * r(2)
                let p = CGPoint(x: origin.x + CGFloat((r(3) - 0.5) * Double(WhalePath.width) * 0.9 + sin(angle) * speed * t),
                                y: origin.y + CGFloat(-cos(angle) * speed * t + 490 * t * t))
                let size = CGFloat(1.2 + 3 * r(4))
                let color = r(5) < 0.35 ? accent : .white
                layer.fill(Path(ellipseIn: CGRect(x: p.x - size, y: p.y - size, width: 2 * size, height: 2 * size)),
                           with: .color(color.opacity(0.9 * (1 - t / 1.9))))
            }
        }
    }

    /// Droplets that land on the glass of every display at the same moment, then run and fade.
    private func drawGlass(_ context: inout GraphicsContext, size: CGSize, splash: WhalePath.Splash) {
        let age = splash.age
        var glass = context
        glass.blendMode = .plusLighter
        let flash = 1 - WhalePath.smooth(0, 0.7, age)
        if flash > 0 {
            glass.fill(Path(CGRect(origin: .zero, size: size)), with: .color(accent.opacity(0.09 * flash)))
        }
        glass.addFilter(.shadow(color: accent.opacity(0.7), radius: 4))
        glass.drawLayer { layer in
            let count = 24 + Int(size.width * size.height / 60_000)
            for i in 0..<count {
                let r = { (salt: Int) in WhalePath.unit(path.seed, splash.lap, 1_000 + screenIndex * 4_096 + i * 8 + salt) }
                let t = age - 0.35 * r(0)
                guard t > 0 else { continue }
                let fade = 1 - WhalePath.smooth(1.8, 3.0, t)
                guard fade > 0 else { continue }
                let radius = CGFloat(3 + 9 * r(1) * r(1))
                let pop = CGFloat(t < 0.12 ? 1.25 * t / 0.12 : 1 + 0.25 * max(0, 1 - (t - 0.12) / 0.12))
                let run = r(2) < 0.4 ? CGFloat(46 * r(3) * WhalePath.smooth(0.5, 3, t)) : 0
                let p = CGPoint(x: CGFloat(r(4)) * size.width, y: (0.05 + 0.9 * CGFloat(r(5))) * size.height + run)
                if run > 1 {
                    layer.stroke(Path { $0.move(to: CGPoint(x: p.x, y: p.y - run)); $0.addLine(to: p) },
                                 with: .color(.white.opacity(0.22 * fade)), lineWidth: radius * 0.45)
                }
                let rr = radius * pop
                let drop = Path(ellipseIn: CGRect(x: p.x - rr, y: p.y - rr, width: 2 * rr, height: 2 * rr))
                layer.fill(drop, with: .color(.white.opacity(0.32 * fade)))
                layer.stroke(drop, with: .color(accent.opacity(0.85 * fade)), lineWidth: 1)
                let hi = rr * 0.28
                layer.fill(Path(ellipseIn: CGRect(x: p.x - rr * 0.35 - hi, y: p.y - rr * 0.35 - hi, width: 2 * hi, height: 2 * hi)),
                           with: .color(.white.opacity(0.9 * fade)))
                let scatter = 1 - WhalePath.smooth(0.4, 1.2, t)
                guard scatter > 0 else { continue }
                for j in 0..<5 {
                    let a = Double(j) / 5 * 2 * .pi + r(6) * 6.28
                    let d = rr * CGFloat(1.6 + 1.2 * WhalePath.smooth(0, 0.15, t))
                    let q = CGPoint(x: p.x + d * CGFloat(cos(a)), y: p.y + d * CGFloat(sin(a)))
                    layer.fill(Path(ellipseIn: CGRect(x: q.x - 0.9, y: q.y - 0.9, width: 1.8, height: 1.8)),
                               with: .color(.white.opacity(0.7 * fade * scatter)))
                }
            }
        }
    }
}

private struct PinnedRenderDateKey: EnvironmentKey {
    static let defaultValue: Date? = nil
}

extension EnvironmentValues {
    /// Offscreen preview renders pin the agents screen's animation clock; nil follows the live timeline.
    var pinnedRenderDate: Date? {
        get { self[PinnedRenderDateKey.self] }
        set { self[PinnedRenderDateKey.self] = newValue }
    }
}
