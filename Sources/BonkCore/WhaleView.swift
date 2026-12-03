import AppKit
import SwiftUI

/// One display of the agents screen: the full away-screen on the main display, a black playground
/// elsewhere, and the whale's part of the shared swim over either.
struct AgentsDisplayView: View {
    let showsDetails: Bool
    /// Passed through only; AwayScreenView observes it. Observing here too would rebuild the
    /// away-screen on every agent scan.
    let monitor: AgentMonitor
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

/// This display's part of the whale's swim, breaches and splashes. The whale is one object in
/// global coordinates; each display's camera is its own frame, so halves meet exactly at a seam.
struct WhaleView: View {
    let path: WhalePath
    let screenIndex: Int
    let screenFrame: CGRect
    let sessionStartedAt: TimeInterval

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.pinnedRenderDate) private var pinnedRenderDate

    private let accent = Color(red: 0.486, green: 0.549, blue: 1.0)   // #7c8cff

    var body: some View {
        // Reduce Motion: no whale and no splash; the screen stays still.
        if !reduceMotion {
            // ponytail: ticks at 60 Hz for the whole session, as the whale is always on some display;
            // a display it is not on draws only splashes. Cap at 30 Hz if measured energy use is high.
            TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
                let elapsed = (pinnedRenderDate ?? timeline.date).timeIntervalSinceReferenceDate - sessionStartedAt
                let pose = path.pose(elapsed: elapsed).flatMap { path.isVisible($0, in: screenFrame) ? $0 : nil }
                let splash = path.splash(elapsed: elapsed)
                if pose != nil || splash != nil {
                    Canvas { context, size in
                        if let splash { drawGlass(&context, size: size, splash: splash) }
                        if let pose { drawWhale(&context, pose: pose) }
                        if let splash { drawPlume(&context, splash: splash) }
                    }
                }
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
        }
    }

    /// Global screen point (y up) to this display's local point (y down).
    private func local(_ p: CGPoint) -> CGPoint {
        CGPoint(x: p.x - screenFrame.minX, y: screenFrame.maxY - p.y)
    }

    private func drawWhale(_ context: inout GraphicsContext, pose: WhalePath.Pose) {
        let e = WhalePath.elevation, (ce, se) = (cos(e), sin(e))
        var whale = context
        whale.blendMode = .plusLighter
        whale.opacity = min(1, pose.brightness)
        WhaleModel.render(&whale, pose: pose, glow: accent.opacity(0.6)) { w in
            (local(CGPoint(x: w.x, y: w.y * ce - w.z * se)), w.y * se + w.z * ce)
        }
    }

    /// Spray thrown up where the whale lands.
    private func drawPlume(_ context: inout GraphicsContext, splash: WhalePath.Splash) {
        let age = splash.age, origin = local(splash.point)
        guard age < 2.4, CGRect(origin: .zero, size: screenFrame.size).insetBy(dx: -520, dy: -520).contains(origin) else { return }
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
                let rw = WhalePath.length * (0.7 + 0.9 * ring), rh = 18 + 28 * ring
                layer.stroke(Path(ellipseIn: CGRect(x: origin.x - rw / 2, y: origin.y - rh / 2, width: rw, height: rh)),
                             with: .color(.white.opacity(0.32 * (1 - ring))), lineWidth: 1.2)
                layer.stroke(Path(ellipseIn: CGRect(x: origin.x - rw * 0.36, y: origin.y - rh * 0.32, width: rw * 0.72, height: rh * 0.64)),
                             with: .color(accent.opacity(0.4 * (1 - ring))), lineWidth: 1)
            }
            for i in 0..<64 {
                let r = { (salt: Int) in WhalePath.unit(path.seed, splash.slot, 100 + i * 8 + salt) }
                let t = age - 0.18 * r(0)
                guard t > 0, t < 1.9 else { continue }
                let angle = (r(1) - 0.5) * 2.1
                let speed = 260 + 400 * r(2)
                let p = CGPoint(x: origin.x + CGFloat((r(3) - 0.5) * Double(WhalePath.length) * 0.9 + sin(angle) * speed * t),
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
                let r = { (salt: Int) in WhalePath.unit(path.seed, splash.slot, 1_000 + screenIndex * 4_096 + i * 8 + salt) }
                let t = age - 0.35 * r(0)
                guard t > 0 else { continue }
                let fade = 1 - WhalePath.smooth(1.8, 3.0, t)
                guard fade > 0 else { continue }
                let radius = CGFloat(3 + 9 * r(1) * r(1))
                // Typed in Double: inside CGFloat(...) older compilers time out type-checking it.
                let popValue: Double = t < 0.12 ? 1.25 * t / 0.12 : 1 + 0.25 * max(0, 1 - (t - 0.12) / 0.12)
                let pop = CGFloat(popValue)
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
