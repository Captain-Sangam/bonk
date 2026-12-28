import AppKit
import Combine
import SwiftUI

/// One display of the jellyfish away-screen: the sea on black, and on the main display the details
/// panel over it.
struct JellyfishDisplayView: View {
    let showsDetails: Bool
    /// Passed through only; AwayScreenView observes it. Observing here too would rebuild the
    /// away-screen on every agent scan.
    let monitor: AgentMonitor
    let name: String
    let sea: JellySea
    let finishes: AgentFinishLog
    let screenFrame: CGRect
    let sessionStartedAt: TimeInterval

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            JellySeaView(sea: sea, finishes: finishes, screenFrame: screenFrame, sessionStartedAt: sessionStartedAt)
            if showsDetails {
                AwayScreenView(monitor: monitor, name: name, drawsBackground: false)
            }
        }
    }
}

/// Session times at which an agent left the running list; each one blooms a new jellyfish.
@MainActor
final class AgentFinishLog {
    private(set) var times: [TimeInterval] = []
    /// Every finish this session, including those trimmed from `times`.
    private(set) var total = 0
    private var running: [String] = []
    private var subscription: AnyCancellable?

    init() {}

    init(monitor: AgentMonitor, sessionStartedAt: TimeInterval) {
        running = monitor.agents
        subscription = monitor.$agents.sink { [weak self] agents in
            MainActor.assumeIsolated {
                self?.record(agents, at: Date.timeIntervalSinceReferenceDate - sessionStartedAt)
            }
        }
    }

    func record(_ agents: [String], at t: TimeInterval) {
        var left = agents
        for name in running {
            if let i = left.firstIndex(of: name) {
                left.remove(at: i)
            } else {
                times.append(t)
                total += 1
            }
        }
        running = agents
        if times.count > 24 { times.removeFirst(times.count - 24) }
    }
}

/// This display's part of the sea, drawn like the whale: black fills hide what is behind each
/// shape, white outlines and indigo details sit over a blurred indigo glow.
struct JellySeaView: View {
    let sea: JellySea
    let finishes: AgentFinishLog
    let screenFrame: CGRect
    let sessionStartedAt: TimeInterval

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.pinnedRenderDate) private var pinnedRenderDate

    private let accent = Color(red: 0.486, green: 0.549, blue: 1.0)   // #7c8cff

    var body: some View {
        // Reduce Motion: one still frame, no surprises and no new jellyfish.
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { timeline in
            let elapsed = reduceMotion ? 30 : (pinnedRenderDate ?? timeline.date).timeIntervalSinceReferenceDate - sessionStartedAt
            let scene = sea.scene(at: elapsed, finishes: reduceMotion ? [] : finishes.times, surprises: !reduceMotion)
            Canvas { context, _ in
                draw(&context, scene: scene, elapsed: elapsed)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private enum Op {
        case hide(Path)
        /// Path, colour, line width and glow strength.
        case line(Path, Color, CGFloat, Double)
        /// A jellyfish's own light: path, colour and line width, haloed in the same colour.
        case light(Path, Color, CGFloat)
        /// Light filling a body, without a halo.
        case wash(Path, Color)
    }

    /// Global point (y up) to this display's local point (y down).
    private func local(_ p: CGPoint) -> CGPoint {
        CGPoint(x: p.x - screenFrame.minX, y: screenFrame.maxY - p.y)
    }

    private func onScreen(_ r: CGRect) -> Bool {
        r.intersects(screenFrame.insetBy(dx: -24, dy: -24))
    }

    private func draw(_ context: inout GraphicsContext, scene: JellySea.Scene, elapsed: TimeInterval) {
        drawWater(&context, lights: scene.lights)
        drawShafts(&context, elapsed: elapsed)
        drawSnow(&context, elapsed: elapsed, lights: scene.lights)
        if let pose = scene.whale { drawWhale(&context, pose: pose) }
        var ops: [Op] = []
        for jelly in scene.far where onScreen(jelly.bounds) { addJelly(jelly, to: &ops) }
        if let giant = scene.giant, onScreen(giant.bounds) { addJelly(giant, to: &ops) }
        for jelly in scene.jellies where onScreen(jelly.bounds) { addJelly(jelly, to: &ops) }
        for baby in scene.babies where onScreen(baby.bounds) { addJelly(baby, to: &ops) }
        for bloom in scene.blooms where onScreen(bloom.jelly.bounds.insetBy(dx: -200, dy: -200)) {
            if bloom.flash > 0 {
                let c = local(bloom.jelly.center), r = 40 * sea.unit * CGFloat(1 + 3 * (1 - bloom.flash))
                ops.append(.line(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r * 0.6, width: 2 * r, height: 1.2 * r)),
                                 accent.opacity(0.8 * bloom.flash), 1.2, bloom.flash))
            }
            addJelly(bloom.jelly, to: &ops)
        }
        for fish in scene.fish where screenFrame.insetBy(dx: -40, dy: -40).contains(fish.center) { addFish(fish, to: &ops) }

        context.drawLayer { glow in
            glow.addFilter(.blur(radius: 7))
            for case let .line(path, _, width, strength) in ops where strength > 0 {
                // Past 1 (the glow wave), the halo widens as well as brightens.
                glow.stroke(path, with: .color(accent.opacity(min(1, 0.55 * strength))),
                            style: StrokeStyle(lineWidth: width * (2.4 + 2.5 * max(0, strength - 1)), lineCap: .round, lineJoin: .round))
            }
            for case let .light(path, color, width) in ops {
                glow.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width * 4, lineCap: .round, lineJoin: .round))
            }
        }
        for op in ops {
            switch op {
            case let .hide(path):
                context.fill(path, with: .color(.black))
            case let .line(path, color, width, _), let .light(path, color, width):
                context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
            case let .wash(path, color):
                context.fill(path, with: .color(color))
            }
        }
    }

    /// How strongly the lights reach a global point, 0 to 1, and the colour of the strongest.
    private func lit(_ p: CGPoint, by lights: [JellySea.Light]) -> (Double, JellySea.Jelly.Glow) {
        var best = (0.0, JellySea.Jelly.Glow.green)
        for light in lights {
            let d = Double(hypot(light.center.x - p.x, light.center.y - p.y) / light.reach)
            guard d < 1 else { continue }
            let level = light.strength * (1 - d * d) * (1 - d * d)
            if level > best.0 { best = (level, light.glow) }
        }
        return best
    }

    /// The water lit by flashing jellyfish: a glow round each, and the whole display tinted toward
    /// its colour by as much of the display as the light reaches.
    private func drawWater(_ context: inout GraphicsContext, lights: [JellySea.Light]) {
        let screen = CGRect(origin: .zero, size: screenFrame.size)
        var tint: [JellySea.Jelly.Glow: Double] = [:]
        for light in lights {
            let c = local(light.center), r = light.reach
            let box = CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)
            guard box.intersects(screen) else { continue }
            let color = glowColor(light.glow)
            context.fill(Path(ellipseIn: box), with: .radialGradient(
                Gradient(stops: [.init(color: color.opacity(0.2 * light.strength), location: 0),
                                 .init(color: color.opacity(0.07 * light.strength), location: 0.35),
                                 .init(color: color.opacity(0), location: 1)]),
                center: c, startRadius: 0, endRadius: r))
            tint[light.glow, default: 0] += light.strength * Double(min(1, 2 * r / max(screen.width, screen.height)))
        }
        for (glow, amount) in tint where amount > 0.01 {
            context.fill(Path(screen), with: .color(glowColor(glow).opacity(min(0.08, 0.07 * amount))))
        }
    }

    /// Faint light falling from above the whole arrangement, leaning one way and swaying slowly.
    /// Each shaft is four nested quads, so its edges soften without a blur.
    private func drawShafts(_ context: inout GraphicsContext, elapsed t: TimeInterval) {
        let b = sea.bounds, lean: CGFloat = 0.3, reach = b.height * 0.85
        let count = max(3, Int(b.width / 650))
        for k in 0..<count {
            let u = { (salt: Int) in CGFloat(WhalePath.unit(sea.seed, k, 140 + salt)) }
            let x = b.minX + b.width * (CGFloat(k) + 0.2 + 0.6 * u(0)) / CGFloat(count) + 80 * CGFloat(sin(0.04 * t + Double(k) * 2.1))
            let width = (70 + 110 * u(1)) * sea.unit
            let strength = 0.6 + 0.4 * sin(0.3 * t + Double(k) * 1.3)
            let top = local(CGPoint(x: x, y: b.maxY)), foot = local(CGPoint(x: x + reach * lean, y: b.maxY - reach))
            let box = CGRect(x: min(top.x, foot.x) - 2.2 * width, y: top.y - 20, width: abs(foot.x - top.x) + 4.4 * width, height: foot.y - top.y + 20)
            guard box.intersects(CGRect(origin: .zero, size: screenFrame.size)) else { continue }
            let shading = GraphicsContext.Shading.linearGradient(
                Gradient(colors: [accent.opacity(0.018 * strength), accent.opacity(0)]), startPoint: top, endPoint: foot)
            for layer in 0..<4 {
                let w = width * (1 - 0.22 * CGFloat(layer))
                var path = Path()
                path.addLines([CGPoint(x: top.x - w / 2, y: top.y - 20), CGPoint(x: top.x + w / 2, y: top.y - 20),
                               CGPoint(x: foot.x + w * 1.1, y: foot.y), CGPoint(x: foot.x - w * 1.1, y: foot.y)])
                path.closeSubpath()
                context.fill(path, with: shading)
            }
        }
    }

    /// Marine snow sinking through the whole arrangement; the few larger flakes are nearer and fall
    /// faster. Flakes in a jellyfish's light sparkle in its colour.
    private func drawSnow(_ context: inout GraphicsContext, elapsed t: TimeInterval, lights: [JellySea.Light]) {
        let b = sea.bounds
        let count = min(500, Int(b.width * b.height / 18_000))
        for k in 0..<count {
            let u = { (salt: Int) in CGFloat(WhalePath.unit(sea.seed, k, 120 + salt)) }
            let near = u(5) > 0.85
            var y = (b.height * u(1) - CGFloat(t) * (near ? 9 + 6 * u(2) : 3 + 4 * u(2))).truncatingRemainder(dividingBy: b.height)
            if y < 0 { y += b.height }
            y += b.minY
            let x = b.minX + b.width * u(0) + 10 * CGFloat(sin(t * 0.2 + Double(k)))
            guard screenFrame.contains(CGPoint(x: x, y: y)) else { continue }
            let p = local(CGPoint(x: x, y: y)), r = near ? 1.3 + 0.9 * u(3) : 0.5 + 0.5 * u(3)
            context.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)),
                         with: .color(accent.opacity(near ? 0.16 + 0.14 * u(4) : 0.25 + 0.25 * u(4))))
            guard !lights.isEmpty else { continue }
            let (level, glow) = lit(CGPoint(x: x, y: y), by: lights)
            guard level > 0.02 else { continue }
            let twinkle = 0.6 + 0.4 * sin(t * 7 + Double(k) * 1.7), g = r * 1.8
            context.fill(Path(ellipseIn: CGRect(x: p.x - g, y: p.y - g, width: 2 * g, height: 2 * g)),
                         with: .color(glowColor(glow).opacity(min(1, 0.9 * level * twinkle))))
        }
    }

    /// The whale, scaled down about its own centre so it reads as far behind the jellyfish.
    private func drawWhale(_ context: inout GraphicsContext, pose: WhalePath.Pose) {
        let k = Double(JellySea.whaleScale), reach = WhalePath.length * JellySea.whaleScale
        guard screenFrame.insetBy(dx: -reach, dy: -reach).contains(CGPoint(x: pose.x, y: pose.y)) else { return }
        let e = WhalePath.elevation, ce = cos(e), se = sin(e)
        let px = Double(pose.x), py = Double(pose.y), pz = Double(pose.z)
        var whale = context
        whale.blendMode = .plusLighter
        whale.opacity = pose.brightness
        WhaleModel.render(&whale, pose: pose, glow: accent.opacity(0.6)) { w in
            let y = (w.y - py) * k, z = (w.z - pz) * k
            return (local(CGPoint(x: px + (w.x - px) * k, y: py + y * ce - z * se)), y * se + z * ce)
        }
    }

    private func addJelly(_ j: JellySea.Jelly, to ops: inout [Op]) {
        if j.species == .comb { addComb(j, to: &ops) } else { addBell(j, to: &ops) }
    }

    private func glowColor(_ glow: JellySea.Jelly.Glow) -> Color {
        glow == .green ? Color(red: 0.42, green: 1.0, blue: 0.74) : Color(red: 0.38, green: 0.84, blue: 1.0)
    }

    private func glowColor(_ j: JellySea.Jelly) -> Color { glowColor(j.glow) }

    /// A body in the water's light: the light shows through it, and its edge catches it, so it is
    /// never darker than the water round it.
    private func addCaught(_ outline: Path, _ j: JellySea.Jelly, weight: CGFloat, to ops: inout [Op]) {
        if j.light > 0.01 { ops.append(.wash(outline, glowColor(j).opacity(0.2 * j.light))) }
        guard j.caught > 0.02 else { return }
        ops.append(.wash(outline, glowColor(j.caughtGlow).opacity(0.14 * j.caught)))
        ops.append(.light(outline, glowColor(j.caughtGlow).opacity(0.5 * j.caught), 1.1 * weight))
    }

    /// Round dots at the points, as strokes a hair long.
    private func dots(_ points: [CGPoint]) -> Path {
        var path = Path()
        for p in points {
            path.move(to: p)
            path.addLine(to: CGPoint(x: p.x + 0.01, y: p.y))
        }
        return path
    }

    /// Light running down a tentacle from where it joins the body: a band a fifth of its length.
    private func beam(_ points: [CGPoint], _ j: JellySea.Jelly, _ n: Int, into path: inout Path) {
        let head = CGFloat((j.sway * 0.5 + Double(n) * 0.13).truncatingRemainder(dividingBy: 1.3))
        let last = CGFloat(points.count - 1)
        let band = points.indices.filter { CGFloat($0) / last <= head && CGFloat($0) / last >= head - 0.2 }.map { points[$0] }
        if band.count > 1 { path.addLines(band) }
    }

    /// Lit points split into three levels of brightness, each drawn as one path of dots.
    private func addSparks(_ sparks: [(CGPoint, Double)], _ j: JellySea.Jelly, size: CGFloat, to ops: inout [Op]) {
        var levels = [[CGPoint]](repeating: [], count: 3)
        for (p, level) in sparks { levels[min(2, max(0, Int(level * 3)))].append(p) }
        for (k, points) in levels.enumerated() where !points.isEmpty {
            ops.append(.light(dots(points), glowColor(j).opacity(min(1, j.light * (0.6 + 0.2 * Double(k)))), size))
        }
    }

    /// Light filling a body from the middle out, as four nested ellipses.
    private func addWash(_ center: CGPoint, _ rx: CGFloat, _ ry: CGFloat, _ j: JellySea.Jelly, to ops: inout [Op]) {
        for k in 0..<4 {
            let f = 1 - 0.22 * CGFloat(k)
            ops.append(.wash(Path(ellipseIn: CGRect(x: center.x - rx * f, y: center.y - ry * f, width: 2 * rx * f, height: 2 * ry * f)),
                             glowColor(j).opacity(0.1 * j.light)))
        }
    }

    /// How much fine detail a jellyfish this size can carry: none below a radius of 14 points, all from 34.
    private func detail(_ radius: CGFloat) -> Double {
        Double(min(1, max(0, (radius - 14) / 20)))
    }

    /// A polyline over a surface through `at(t)` for t from 0 to 1, lifted wherever it passes
    /// round the far side.
    private func trace(_ path: inout Path, _ steps: Int, point: (CGFloat, CGFloat) -> CGPoint,
                       facing: (CGFloat, CGFloat) -> Bool, _ at: (CGFloat) -> (CGFloat, CGFloat)) {
        var pen = false
        for i in 0...steps {
            let (u, f) = at(CGFloat(i) / CGFloat(steps))
            guard facing(u, f) else { pen = false; continue }
            let p = point(u, f)
            if pen { path.addLine(to: p) } else { path.move(to: p); pen = true }
        }
    }

    /// Whether the surface `point(u, f)` faces the viewer: the (u, f) grid keeps its orientation on
    /// screen there and flips where the surface turns away.
    private func facing(_ point: @escaping (CGFloat, CGFloat) -> CGPoint) -> (CGFloat, CGFloat) -> Bool {
        { u, f in
            let e: CGFloat = 0.01
            let a = point(u + e, f), b = point(max(0.001, u - e), f), p = point(u, f + e), q = point(u, f - e)
            return (a.x - b.x) * (p.y - q.y) - (a.y - b.y) * (p.x - q.x) < 1e-6
        }
    }

    /// Tentacles as three paths, thinning and fading toward their tips.
    private struct Taper {
        var parts = [Path(), Path(), Path()]

        mutating func add(_ points: [CGPoint]) {
            guard points.count > 1 else { return }
            var part = -1
            for (i, p) in points.enumerated().dropFirst() {
                let q = CGFloat(i) / CGFloat(points.count - 1)
                let next = q <= 0.4 ? 0 : q <= 0.75 ? 1 : 2
                if next != part { parts[next].move(to: points[i - 1]); part = next }
                parts[next].addLine(to: p)
            }
        }
    }

    /// A moon jelly or a sea nettle.
    private func addBell(_ j: JellySea.Jelly, to ops: inout [Op]) {
        let nettle = j.species == .nettle
        let c = local(j.center), pulse = CGFloat(j.pulse), s = j.radius / 64, spin = CGFloat(j.spin)
        let radius = j.radius * (1 - 0.14 * pulse)
        let height = j.radius * (nettle ? 1.05 : 0.906) * (1 + 0.12 * pulse)
        let tilt: CGFloat = 0.26, profile: CGFloat = nettle ? 0.65 : 0.8
        func rho(_ u: CGFloat) -> CGFloat { radius * pow(sin(u * .pi / 2), profile) * (1 + 0.12 * u * u * u * u * (1 - pulse)) }
        func rise(_ u: CGFloat) -> CGFloat { -height * cos(u * .pi / 2) }
        func point(_ u: CGFloat, _ f: CGFloat) -> CGPoint {
            let r = rho(u)
            return CGPoint(x: c.x + r * sin(f), y: c.y + rise(u) + r * tilt * cos(f))
        }
        let faces = facing(point)
        func over(_ path: inout Path, _ steps: Int, _ at: (CGFloat) -> (CGFloat, CGFloat)) {
            trace(&path, steps, point: point, facing: faces, at)
        }
        let bright = j.brightness, weight = min(1, 0.55 + j.radius / 160), fine = detail(j.radius)
        let white = { (a: Double) in Color.white.opacity(min(1, a * bright)) }
        let indigo = { (a: Double) in accent.opacity(min(1, a * bright)) }
        let lappets = nettle ? 24 : 16, depth = (nettle ? 0.07 : 0.045) * radius
        // Each lappet hangs as a rounded lobe, with a notch between neighbours.
        func lobe(_ f: CGFloat) -> CGFloat { depth * sqrt(abs(sin(CGFloat(lappets) / 2 * (f - spin)))) }

        var taper = Taper(), beams = Path()
        let lit = j.light > 0.01
        let count = fine > 0 ? j.tentacles : min(j.tentacles, 6), steps = fine > 0 ? 22 : 10
        let ease = (0...steps).map { pow(CGFloat($0) / CGFloat(steps), 1.2) }
        for n in 0..<count {
            let f = spin + (CGFloat(n) + 0.5) / CGFloat(count) * 2 * .pi
            let share = (Double(n) * 0.618 + j.seed).truncatingRemainder(dividingBy: 1)
            let length = j.tentacleLength * CGFloat(nettle ? 0.75 + 0.25 * share : 0.55 + 0.45 * share), base = point(1, f)
            let points = (0...steps).map { i in
                let q = CGFloat(i) / CGFloat(steps)
                let swing = 14 * s * CGFloat(sin(j.sway * 1.2 - Double(q) * 6.6 + Double(n))) * ease[i]
                return CGPoint(x: base.x + swing - 0.25 * (base.x - c.x) * q, y: base.y + length * q)
            }
            taper.add(points)
            if lit { beam(points, j, n, into: &beams) }
        }
        if !nettle && fine > 0 {
            for n in 0..<32 {
                let f = spin + CGFloat(n) / 32 * 2 * .pi
                let base = CGPoint(x: point(1, f).x, y: point(1, f).y + lobe(f))
                let length = 0.28 * j.radius * CGFloat(0.7 + 0.3 * sin(Double(n) * 2.3))
                taper.add((0...5).map { i in
                    let q = CGFloat(i) / 5
                    return CGPoint(x: base.x + 0.2 * (base.x - c.x) * q + 3 * s * CGFloat(sin(j.sway * 1.6 + Double(n))) * q,
                                   y: base.y + length * q)
                })
            }
        }
        for (k, (alpha, width)) in [(0.6, 0.95), (0.45, 0.7), (0.3, 0.45)].enumerated() {
            ops.append(.line(taper.parts[k], white(alpha), width * weight, alpha * bright))
        }
        if lit { ops.append(.light(beams, glowColor(j).opacity(0.9 * j.light), 1.3 * weight)) }

        // Oral arms, the far ones first so the near ones cover them.
        let armLength = (nettle ? 2.5 : 0.9) * j.radius, armWidth = (nettle ? 0.11 : 0.09) * j.radius
        let ruffles: CGFloat = nettle ? 14 : 6
        let arms: [CGFloat] = (0..<4).map { (n: Int) -> CGFloat in spin + CGFloat(n) * .pi / 2 + .pi / 4 }
            .sorted { (x: CGFloat, y: CGFloat) -> Bool in cos(x) < cos(y) }
        for (n, a) in arms.enumerated() {
            let anchor = CGPoint(x: c.x + 0.1 * radius * sin(a), y: c.y - 0.05 * j.radius + 0.1 * radius * tilt * cos(a))
            let armSteps = fine > 0 ? Int(ruffles) * 6 : 12
            var left: [CGPoint] = [], right: [CGPoint] = [], middle: [CGPoint] = []
            for i in 0...armSteps {
                let q = CGFloat(i) / CGFloat(armSteps)
                let sway = (nettle ? 26 : 10) * s * CGFloat(sin(j.sway * 0.9 - Double(q) * (nettle ? 9 : 6) + Double(n) * 1.7)) * q
                let mid = CGPoint(x: anchor.x + 0.22 * radius * sin(a) * q + sway, y: anchor.y + armLength * q)
                let w = armWidth * (0.5 + 0.5 * sin(.pi * q)) * (1 - 0.5 * q)
                let ripple = CGFloat(j.sway * 0.8) + CGFloat(n)
                left.append(CGPoint(x: mid.x - w * (0.55 + 0.45 * abs(sin(.pi * ruffles * q + ripple))), y: mid.y))
                right.append(CGPoint(x: mid.x + w * (0.55 + 0.45 * abs(sin(.pi * ruffles * q + ripple + 1.4))), y: mid.y))
                middle.append(mid)
            }
            if fine > 0 {
                var ribbon = Path()
                ribbon.addLines(left + right.reversed())
                ribbon.closeSubpath()
                var spine = Path()
                spine.addLines(middle)
                ops.append(.hide(ribbon))
                ops.append(.line(ribbon, indigo(0.85), 1.0 * weight, 0.8 * bright))
                ops.append(.line(spine, white(0.3 * fine), 0.6 * weight, 0))
            } else {
                var line = Path()
                line.addLines(middle)
                ops.append(.line(line, indigo(0.85), 1.2 * weight, bright))
            }
        }

        // The bell's outline: over the top from left to right, then back along the scalloped near
        // rim. Seen from a little above, the rings near the crown rise past the side profile, so the
        // top is the highest point of any ring at each x.
        var bell = Path()
        let rim = rho(1), columns = fine > 0 ? 32 : 16, rings = fine > 0 ? 40 : 16
        let ringRadii = (1...rings).map { rho(CGFloat($0) / CGFloat(rings)) }
        let ringRises = (1...rings).map { rise(CGFloat($0) / CGFloat(rings)) }
        for i in 0...columns {
            let x = rim * (2 * CGFloat(i) / CGFloat(columns) - 1)
            var y = c.y
            for (ring, lift) in zip(ringRadii, ringRises) where ring >= abs(x) && ring > 0 {
                let across = x / ring
                y = min(y, c.y + lift - ring * tilt * sqrt(max(0, 1 - across * across)))
            }
            if i == 0 { bell.move(to: CGPoint(x: c.x + x, y: y)) } else { bell.addLine(to: CGPoint(x: c.x + x, y: y)) }
        }
        let rimSteps = fine > 0 ? lappets * 4 : 24
        for i in 0...rimSteps {
            let f = .pi / 2 - .pi * CGFloat(i) / CGFloat(rimSteps), p = point(1, f)
            bell.addLine(to: CGPoint(x: p.x, y: p.y + (fine > 0 ? lobe(f) : 0)))
        }
        bell.closeSubpath()
        ops.append(.hide(bell))
        addCaught(bell, j, weight: weight, to: &ops)
        ops.append(.line(bell, white(0.92), 1.4 * weight, bright))
        if lit {
            // Lit from inside, strongest under the crown, with the edge of the bell catching it and
            // a ring of lights round the rim that a brighter stretch runs round.
            addWash(CGPoint(x: c.x, y: c.y - 0.45 * height), 0.88 * radius, 0.5 * height, j, to: &ops)
            ops.append(.light(bell, glowColor(j).opacity(0.55 * j.light), 1.4 * weight))
            let n = fine > 0 ? lappets : 8
            addSparks((0..<n).map { k in
                let f = spin + CGFloat(k) * 2 * .pi / CGFloat(n)
                let chase = 0.5 + 0.5 * cos(Double(f - spin) - 3 * j.sway)
                return (point(1, f), (cos(f) > 0.05 ? 1 : 0.45) * (0.3 + 0.7 * chase * chase))
            }, j, size: max(2.2, 3.4 * s), to: &ops)
        }

        var canals = Path(), branches = Path()
        over(&canals, 40) { t in (0.94, 2 * .pi * t) }
        for k in 0..<16 {
            let f = spin + CGFloat(k) * .pi / 8
            if nettle {
                // Paired stripes run from the crown to the rim.
                over(&canals, 16) { t in (0.1 + 0.86 * t, f) }
                over(&canals, 16) { t in (0.14 + 0.82 * t, f + 0.11) }
            } else if fine > 0 || k % 3 == 0 {
                over(&canals, 12) { t in (0.56 + 0.38 * t, f + 0.03 * sin(9 * t + CGFloat(k))) }
                if fine > 0 && k % 2 == 1 {
                    for side in [-1.0, 1.0] as [CGFloat] { over(&branches, 6) { t in (0.74 + 0.2 * t, f + side * 0.14 * t) } }
                }
            }
        }
        ops.append(.line(canals, indigo(0.8), 0.85 * weight, 0.6 * bright))
        guard fine > 0 else { return }
        ops.append(.line(branches, indigo(0.55 * fine), 0.7 * weight, 0.3 * bright * fine))

        if !nettle {
            // Four horseshoe gonads in a ring below the crown, open toward it, each drawn as a band.
            var gonads = Path()
            for k in 0..<4 {
                let f0 = spin + .pi / 4 + CGFloat(k) * .pi / 2
                for size in [1.0, 0.72] as [CGFloat] {
                    over(&gonads, 24) { t in
                        let a = 0.28 * .pi + 1.44 * .pi * t
                        return (0.46 - 0.12 * size * cos(a), f0 + 0.42 * size * sin(a))
                    }
                }
            }
            ops.append(.line(gonads, white(0.75 * fine), 0.9 * weight, 0.5 * bright * fine))
        }

        // Sense organs in the notches between lappets.
        var organs = Path()
        for k in 0..<lappets {
            let f = spin + CGFloat(k) * 2 * .pi / CGFloat(lappets)
            guard cos(f) > 0.05 else { continue }
            let p = point(1, f), r = max(0.8, 1.1 * s)
            organs.addEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r))
        }
        ops.append(.line(organs, indigo(0.9 * fine), 0.9, 0.6 * bright * fine))

        // A highlight on the upper left of the bell, fixed to the viewer rather than the bell.
        var sheen = Path()
        sheen.addLines((0...8).map { point(0.18 + 0.26 * CGFloat($0) / 8, -0.85) })
        ops.append(.line(sheen, white(0.5 * fine), 1.2 * weight, 0.4 * bright * fine))
    }

    /// A comb jelly: an egg-shaped body, mouth down, with eight rows of comb plates whose shimmer
    /// runs down the rows in a rainbow, and two tentacles fringed with side branches.
    private func addComb(_ j: JellySea.Jelly, to ops: inout [Op]) {
        let c = local(j.center), s = j.radius / 64, spin = CGFloat(j.spin)
        let width = 0.62 * j.radius, height = 1.25 * j.radius, tilt: CGFloat = 0.2
        func r(_ v: CGFloat) -> CGFloat { width * pow(sin(min(v, 1) * .pi), 0.6) * (1 - 0.12 * v) }
        func point(_ v: CGFloat, _ f: CGFloat) -> CGPoint {
            let radius = r(v)
            return CGPoint(x: c.x + radius * sin(f), y: c.y - height * (1 - v) + radius * tilt * cos(f))
        }
        let faces = facing(point)
        func over(_ path: inout Path, _ steps: Int, _ at: (CGFloat) -> (CGFloat, CGFloat)) {
            trace(&path, steps, point: point, facing: faces, at)
        }
        let bright = j.brightness, weight = min(1, 0.55 + j.radius / 160), fine = detail(j.radius)
        let white = { (a: Double) in Color.white.opacity(min(1, a * bright)) }
        let indigo = { (a: Double) in accent.opacity(min(1, a * bright)) }

        var tentacles = Path(), branches = Path(), beams = Path()
        let shining = j.light > 0.01
        for side in [-1.0, 1.0] as [CGFloat] {
            let base = point(0.55, spin + side * .pi / 2)
            let points = (0...24).map { i -> CGPoint in
                let q = CGFloat(i) / 24
                let swing = 12 * s * CGFloat(sin(j.sway * 1.1 - Double(q) * 5 + Double(side)))
                return CGPoint(x: base.x + side * 0.25 * j.radius * sin(.pi * q) + swing * q, y: base.y + j.tentacleLength * q)
            }
            tentacles.addLines(points)
            if shining { beam(points, j, side > 0 ? 1 : 0, into: &beams) }
            guard fine > 0 else { continue }
            for i in stride(from: 3, to: 24, by: 2) {
                let p = points[i], q = CGFloat(i) / 24, length = 0.16 * j.radius * (1 - 0.5 * q)
                let lift = CGFloat(sin(j.sway * 2 + Double(i)))
                branches.move(to: p)
                branches.addQuadCurve(to: CGPoint(x: p.x + side * length, y: p.y + length * (0.6 + 0.2 * lift)),
                                      control: CGPoint(x: p.x + side * length * 0.8, y: p.y - length * 0.1))
            }
        }
        ops.append(.line(tentacles, white(0.45), 0.8 * weight, 0.4 * bright))
        ops.append(.line(branches, white(0.3 * fine), 0.6 * weight, 0.2 * bright * fine))
        if shining { ops.append(.light(beams, glowColor(j).opacity(0.9 * j.light), 1.1 * weight)) }

        var body = Path()
        body.move(to: point(0, 0))
        for i in 1...24 { let v = 0.94 * CGFloat(i) / 24; body.addLine(to: CGPoint(x: c.x + r(v), y: c.y - height * (1 - v))) }
        for i in 0...16 { body.addLine(to: point(0.94, .pi / 2 - .pi * CGFloat(i) / 16)) }
        for i in 1...24 { let v = 0.94 * (1 - CGFloat(i) / 24); body.addLine(to: CGPoint(x: c.x - r(v), y: c.y - height * (1 - v))) }
        body.closeSubpath()
        ops.append(.hide(body))
        addCaught(body, j, weight: weight, to: &ops)
        ops.append(.line(body, white(0.9), 1.2 * weight, bright))
        if shining {
            // Lit from inside, with light running down the comb rows.
            addWash(CGPoint(x: c.x, y: c.y - 0.5 * height), 0.85 * width, 0.45 * height, j, to: &ops)
            ops.append(.light(body, glowColor(j).opacity(0.5 * j.light), 1.2 * weight))
            let rowCount = fine > 0 ? 8 : 4, plates = fine > 0 ? 16 : 6
            var sparks: [(CGPoint, Double)] = []
            for k in 0..<rowCount {
                let f = spin + CGFloat(k) * 2 * .pi / CGFloat(rowCount)
                for i in 0..<plates {
                    let v = 0.1 + 0.7 * CGFloat(i) / CGFloat(plates - 1)
                    let wave = sin(2 * .pi * (1.4 * Double(v) - 0.7 * j.sway) + Double(k) * 0.8)
                    guard wave > 0.2 else { continue }
                    sparks.append((point(v, f), (faces(v, f) ? 1 : 0.4) * wave))
                }
            }
            addSparks(sparks, j, size: max(1.8, 2.8 * s), to: &ops)
        }

        var rows = Path()
        for k in 0..<8 { over(&rows, 16) { t in (0.08 + 0.76 * t, spin + CGFloat(k) * .pi / 4) } }
        ops.append(.line(rows, indigo(0.35 + 0.25 * (1 - fine)), 0.6 * weight, 0.2 * bright))
        guard fine > 0 else { return }

        // Plates light in a wave running down each row; lit ones take a colour that drifts along the
        // spectrum, the rest stay a dim indigo.
        var lit = Array(repeating: Path(), count: 6), dim = Path()
        for k in 0..<8 {
            let f = spin + CGFloat(k) * .pi / 4
            for i in 0..<16 {
                let v = 0.1 + 0.7 * CGFloat(i) / 15
                guard faces(v, f) else { continue }
                let a = point(v - 0.018, f), b = point(v + 0.018, f)
                let wave = sin(2 * .pi * (1.6 * Double(v) - 0.9 * j.sway) + Double(k) * 0.8)
                if wave > 0.3 {
                    var hue = (Double(v) * 0.9 - 0.15 * j.sway + Double(k) * 0.125).truncatingRemainder(dividingBy: 1)
                    if hue < 0 { hue += 1 }
                    lit[min(5, Int(hue * 6))].move(to: a)
                    lit[min(5, Int(hue * 6))].addLine(to: b)
                } else {
                    dim.move(to: a)
                    dim.addLine(to: b)
                }
            }
        }
        ops.append(.line(dim, indigo(0.4 * fine), 1.4 * weight, 0))
        for (k, path) in lit.enumerated() where !path.isEmpty {
            ops.append(.line(path, Color(hue: (Double(k) + 0.5) / 6, saturation: 0.55, brightness: 1).opacity(min(1, 0.9 * fine * bright)),
                             1.8 * weight, 0.7 * bright * fine))
        }

        // The gut down the middle, the pharynx widening to the mouth, the balance organ on top.
        var gut = Path()
        gut.move(to: CGPoint(x: c.x, y: c.y - 0.9 * height))
        gut.addLine(to: CGPoint(x: c.x, y: c.y - 0.45 * height))
        for side in [-1.0, 1.0] as [CGFloat] {
            gut.move(to: CGPoint(x: c.x + side * 0.02 * j.radius, y: c.y - 0.45 * height))
            gut.addQuadCurve(to: CGPoint(x: c.x + side * 0.13 * j.radius, y: c.y - 0.07 * height),
                             control: CGPoint(x: c.x + side * 0.04 * j.radius, y: c.y - 0.2 * height))
        }
        ops.append(.line(gut, white(0.35 * fine), 0.7 * weight, 0))
        let top = CGPoint(x: c.x, y: c.y - 0.96 * height), dot = max(1, 2.2 * s)
        ops.append(.line(Path(ellipseIn: CGRect(x: top.x - dot, y: top.y - dot, width: 2 * dot, height: 2 * dot)),
                         indigo(0.9 * fine), 0.9, 0.6 * bright * fine))
    }

    private func addFish(_ fish: JellySea.Fish, to ops: inout [Op]) {
        let c = local(fish.center), length = fish.length, a = -fish.heading
        let (ca, sa) = (CGFloat(cos(a)), CGFloat(sin(a)))
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: c.x + (x * ca - y * sa) * length, y: c.y + (x * sa + y * ca) * length)
        }
        var tail = Path()
        tail.move(to: p(-0.3, 0))
        tail.addLine(to: p(-0.58, -0.16))
        tail.addLine(to: p(-0.5, 0))
        tail.addLine(to: p(-0.58, 0.16))
        tail.closeSubpath()
        var fins = Path()
        fins.move(to: p(0.14, -0.15))
        fins.addQuadCurve(to: p(-0.16, -0.14), control: p(-0.06, -0.36))
        fins.move(to: p(0.12, 0.06))
        fins.addLine(to: p(-0.02, 0.17))
        var body = Path()
        body.move(to: p(0.5, 0))
        body.addQuadCurve(to: p(-0.32, 0), control: p(0.05, -0.36))
        body.addQuadCurve(to: p(0.5, 0), control: p(0.05, 0.32))
        body.closeSubpath()
        var marks = Path()
        marks.move(to: p(0.18, -0.12))
        marks.addQuadCurve(to: p(0.18, 0.12), control: p(0.1, 0))
        marks.move(to: p(0.12, 0.0))
        marks.addQuadCurve(to: p(-0.3, 0.0), control: p(-0.1, -0.04))
        let eye = p(0.3, -0.05)
        ops.append(.hide(tail))
        ops.append(.line(tail, .white.opacity(0.9), 1, 1))
        ops.append(.line(fins, .white.opacity(0.7), 0.8, 0.5))
        ops.append(.hide(body))
        ops.append(.line(body, .white.opacity(0.92), 1.1, 1))
        ops.append(.line(marks, accent.opacity(0.85), 0.8, 0.6))
        ops.append(.line(Path(ellipseIn: CGRect(x: eye.x - 1.2, y: eye.y - 1.2, width: 2.4, height: 2.4)), .white, 1, 0.5))
    }
}
