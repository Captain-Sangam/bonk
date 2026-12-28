import SwiftUI

/// One display of the cat-and-mouse away-screen: the room on black, and on the main display the
/// details panel over it.
struct ToonDisplayView: View {
    let showsDetails: Bool
    /// Passed through only; AwayScreenView observes it.
    let monitor: AgentMonitor
    let name: String
    let world: ToonWorld
    let finishes: AgentFinishLog
    /// This display's stretch of the floor, from the layout's `frames`.
    let screenFrame: CGRect
    let mirrored: Bool
    let sessionStartedAt: TimeInterval

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            ToonRoomView(world: world, finishes: finishes, screenFrame: screenFrame, mirrored: mirrored,
                         sessionStartedAt: sessionStartedAt)
            if showsDetails {
                AwayScreenView(monitor: monitor, name: name, drawsBackground: false)
            }
        }
    }
}

/// This display's part of the room, drawn like the whale: black fills hide what is behind each
/// shape, and white and indigo lines sit over a blurred indigo glow.
struct ToonRoomView: View {
    let world: ToonWorld
    let finishes: AgentFinishLog
    let screenFrame: CGRect
    var mirrored = false
    let sessionStartedAt: TimeInterval

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.pinnedRenderDate) private var pinnedRenderDate

    var body: some View {
        // Reduce Motion: one still frame of everyone asleep.
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { timeline in
            let frame = reduceMotion ? ToonWorld.restingFrame(world.layout) : step(to: timeline.date)
            let painter = ToonPainter(layout: world.layout, screenFrame: screenFrame, flip: mirrored ? -1 : 1)
            Canvas { context, size in
                if mirrored {
                    context.translateBy(x: size.width, y: 0)
                    context.scaleBy(x: -1, y: 1)
                }
                painter.draw(&context, frame: frame)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    @MainActor
    private func step(to date: Date) -> ToonFrame {
        world.agentsFinished(finishes.times, total: finishes.total)
        world.advance(to: (pinnedRenderDate ?? date).timeIntervalSinceReferenceDate - sessionStartedAt)
        return world.frame
    }
}

/// Draws one frame on one display. Shapes are written in the units of the design sketch, y down,
/// with the feet of whatever is drawn at the origin; `place` maps them onto the display.
struct ToonPainter {
    let layout: ToonLayout
    let screenFrame: CGRect
    /// -1 on a display drawn mirrored, where the marks and z's are flipped back so they read.
    var flip: CGFloat = 1

    private var u: CGFloat { layout.unit }
    private var side: CGFloat { layout.side }

    /// Global point (y up) to this display's local point (y down).
    private func local(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: x - screenFrame.minX, y: screenFrame.maxY - y)
    }

    /// The local point of the floor at x, raised by `lift`, or nil when nothing standing there
    /// reaches this display.
    private func feet(_ x: CGFloat, lift: CGFloat = 0) -> CGPoint? {
        guard let y = layout.floorY(x) else { return nil }
        return near(x, y + lift) ? local(x, y + lift) : nil
    }

    private func near(_ x: CGFloat, _ y: CGFloat) -> Bool {
        let margin = 260 * u
        return screenFrame.insetBy(dx: -margin, dy: -margin).contains(CGPoint(x: x, y: y))
    }

    func draw(_ context: inout GraphicsContext, frame f: ToonFrame) {
        var ink = Ink(lineScale: u)
        room(&ink)
        let t = f.t
        let ds = ToonWorld.dogScale * u
        let flying = (f.capFlight ?? 0) > 0 && (f.capFlight ?? 0) < 1

        if let p = feet(layout.bedX) {
            ink.place(p, side * u, u)
            ink.keyboard(0, 0, 0.9)
        }
        if let p = feet(layout.jarX) {
            ink.place(p, side * u, u)
            ink.rotate(f.jarTilt)
            ink.jar(0, 0, f.cookies)
        }
        for drop in f.drops { self.drop(&ink, drop, t: t) }
        for x in f.loose {
            guard let p = feet(x) else { continue }
            ink.place(p, u, u)
            ink.cookie(0, -7, 7, 1)
        }

        // The cage: its back, then whatever is inside it, then its front bars and door over them.
        let floor = feet(layout.dogX)
        let cage = floor.map { CGPoint(x: $0.x + side * f.cageShake * ds, y: $0.y) }
        if let p = cage {
            ink.place(p, side * ds, ds)
            ink.cageBack()
        }
        if let p = floor {
            ink.place(p, side * ds, ds)
            ink.cushion()
        }
        if let m = f.mouse, m.layer == .behind { mouse(&ink, m, t: t) }
        var d = f.dog
        if flying { d.cap = false }
        if !d.hidden && d.inCage { dog(&ink, d, t: t) }
        if let b = f.ball, b.inCage { ball(&ink, b) }
        if let m = f.mouse, m.layer == .cage { mouse(&ink, m, t: t) }
        if let p = cage {
            ink.place(p, side * ds, ds)
            ink.cageFront(gate: f.gate, bolt: f.bolt)
        }

        cat(&ink, f.cat, cap: f.cat.cap && !flying, t: t)
        if !d.hidden && !d.inCage { dog(&ink, d, t: t) }
        if let m = f.mouse, m.layer == .front { mouse(&ink, m, t: t) }
        if let b = f.ball, !b.inCage { ball(&ink, b) }

        if !d.hidden, let fy = layout.floorY(d.x) {
            let head = d.lying ? CGPoint(x: d.x + side * 73 * ds, y: fy + 100 * ds)
                               : CGPoint(x: d.x + d.dir * (88 + d.lunge) * ds, y: fy + (150 - 16 * d.low) * ds)
            if let mark = d.mark {
                ink.place(local(head.x, head.y), flip * u, u)
                ink.mark(mark, 0, 0, d.markFade)
            }
            if d.dizzy {
                ink.place(local(head.x - (d.lying ? side : d.dir) * 12 * ds, head.y - 14 * ds), u, u)
                ink.dizzy(0, 0, t: t, 1)
            }
        }
        if let k = f.capFlight, flying { capFlight(&ink, k, f) }
        if let b = f.brawl, let fy = layout.floorY(b.x) {
            let c = CGPoint(x: b.x + 14 * u * CGFloat(sin(t * 9)), y: fy + 72 * u)
            if near(c.x, c.y) {
                ink.place(local(c.x, c.y), u, u)
                // It puffs up as the fight starts and shrinks away as it ends.
                let clearing = Self.smooth(b.end, b.end + ToonWorld.Brawl.fade, t)
                ink.alpha = Double(1 - clearing)
                ink.brawl(t: t, grow: Self.smooth(b.t0, b.t0 + 0.25, t) * (1 - clearing))
            }
        }

        for burst in f.bursts where screenFrame.insetBy(dx: -80 * u, dy: -80 * u).contains(burst.at) {
            ink.place(local(burst.at.x, burst.at.y), u, u)
            let k = t - burst.t0
            switch burst.kind {
            case .bang: ink.burst(0, 0, Self.smooth(0, 0.75, k), 1 - Self.smooth(0.35, 0.75, k))
            case .crumbs: ink.crumbs(CGFloat(k / 0.8), 1 - Self.smooth(0.5, 0.8, k))
            }
        }
        ink.render(&context)
    }

    private func dog(_ ink: inout Ink, _ d: ToonWorld.DogPose, t: Double) {
        guard let p = feet(d.x) else { return }
        let ds = ToonWorld.dogScale * u
        if d.lying {
            ink.place(p, side * ds, ds)
            ink.dogLying(d, t: t)
            if d.zees {
                ink.place(local(d.x + side * 84 * ds, (layout.floorY(d.x) ?? 0) + 86 * ds), flip * u, u)
                ink.zees(0, 0, t: t * 0.8, 0.9)
            }
            return
        }
        ink.place(p, d.dir * ds, ds)
        ink.dog(d, t: t)
        if d.speedLines, let q = feet(d.x - d.dir * 50 * ds) {
            ink.place(q, u, u)
            ink.speed(0, -30, dir: d.dir, 3, 0.55)
        }
    }

    private func ball(_ ink: inout Ink, _ b: ToonWorld.Ball) {
        let r = ToonWorld.ballRadius
        guard let p = feet(b.x, lift: b.lift + r * u) else { return }
        ink.place(p, u, u)
        ink.ball(0, 0, r, spin: b.spin)
    }

    /// Points on the curled cat, measured from the middle it rolls about: body, head, ears, cap
    /// brim and tail.
    private static let ballOutline: [CGPoint] = {
        var points = (0..<16).map { i -> CGPoint in
            let g = CGFloat(i) * .pi / 8
            return CGPoint(x: 60 * cos(g), y: 25 * sin(g))
        }
        points += (0..<12).map { i -> CGPoint in
            let g = CGFloat(i) * .pi / 6
            return CGPoint(x: 56 + 27 * cos(g), y: -5 + 27 * sin(g))
        }
        return points + [CGPoint(x: 48, y: -64), CGPoint(x: 72, y: -62), CGPoint(x: 26, y: -35),
                         CGPoint(x: 56, y: -47), CGPoint(x: 92, y: -25), CGPoint(x: 88, y: -16),
                         CGPoint(x: -62, y: 17), CGPoint(x: -72, y: -2)]
    }()

    /// How far below its middle the rolling cat reaches at this angle, so its middle can be lifted
    /// that much and the ball bounces along the floor instead of sinking through it.
    private static func ballDrop(_ angle: CGFloat) -> CGFloat {
        let sn = sin(angle), cs = cos(angle)
        return ballOutline.map { $0.x * sn + $0.y * cs }.max() ?? 0
    }

    private func cat(_ ink: inout Ink, _ c: ToonWorld.CatPose, cap: Bool, t: Double) {
        let s = ToonWorld.catScale * u
        if c.asleep {
            // On the keyboard it faces the cage, so the ball and the dog's sneeze both reach its face.
            let x = c.onFloor ? c.x : layout.bedX
            let dir = c.onFloor ? c.dir : -side
            let base: CGFloat = c.onFloor ? 0 : -17
            guard let p = feet(x) else { return }
            ink.place(p, dir * u, u)
            ink.catCurl(0, base, 0.9, t: t, peek: c.peek, flop: c.flop, face: c.face, cap: cap, lump: c.lump, capPop: c.capPop)
            if c.peek < 0.05 && c.flop == 0 && c.face == .sleep && c.lump < 0.05 {
                ink.place(p, flip * u, u)
                ink.zees(flip * dir * 52, -83 + base, t: t, 0.9)
            }
            ink.place(p, u, u)
            if c.dizzy { ink.dizzy(dir * 43, -75 + base, t: t, 1) }
            return
        }
        guard !c.hidden else { return }
        if let roll = c.roll {
            if let p = feet(c.x, lift: (Self.ballDrop(roll) + 8) * s) {
                ink.place(p, side * s, s)
                ink.catBall(angle: roll, t: t, cap: cap)
            }
            if let p = feet(c.x - side * 50 * u) {
                ink.place(p, u, u)
                ink.speed(0, -14, dir: side, 3, 0.55)
            }
            return
        }
        if let p = feet(c.x, lift: c.lift) {
            ink.place(p, c.dir * s, s)
            ink.cat(c, t: t, cap: cap)
            let head = CGPoint(x: p.x + c.dir * 60 * s, y: p.y - 88 * s * (1 - 0.6 * c.pancake))
            if let mark = c.mark {
                // Behind the ears, not above them: over the bed, above would cover the details.
                ink.place(head, flip * u, u)
                ink.mark(mark, -flip * c.dir * 44 * ToonWorld.catScale, -46 * ToonWorld.catScale, c.markFade)
            }
            if c.dizzy {
                ink.place(head, u, u)
                ink.dizzy(0, -46, t: t, 1)
            }
        }
        if c.speedLines, let p = feet(c.x - c.dir * 40 * s) {
            ink.place(p, u, u)
            ink.speed(0, -20, dir: c.dir, 3, 0.55)
        }
    }

    private func mouse(_ ink: inout Ink, _ m: ToonWorld.MousePose, t: Double) {
        guard m.alpha > 0.01, let p = feet(m.x, lift: m.lift) else { return }
        let ms = ToonWorld.mouseScale * u
        ink.place(p, m.dir * ms, ms)
        ink.alpha = Double(m.alpha)
        ink.mouse(m, t: t)
        if m.speedLines {
            ink.place(p, u, u)
            ink.speed(0, 0, dir: m.dir, 2, 0.6)
        }
    }

    /// The cap on its way from the sleeping dog's head to the cat's, turning over as it goes.
    private func capFlight(_ ink: inout Ink, _ k: CGFloat, _ f: ToonFrame) {
        let ds = ToonWorld.dogScale * u, cs = ToonWorld.catScale * u
        guard let dogFloor = layout.floorY(layout.dogX), let catFloor = layout.floorY(f.cat.x) else { return }
        let from = CGPoint(x: layout.dogX + side * 65 * ds, y: dogFloor + 47 * ds)
        let to = CGPoint(x: f.cat.x + f.cat.dir * 58 * cs, y: catFloor + 82 * cs)
        let x = from.x + (to.x - from.x) * k
        let y = from.y + (to.y - from.y) * k + 50 * u * sin(.pi * k)
        guard near(x, y) else { return }
        let size = 0.88 * ds + (cs - 0.88 * ds) * k
        let flip = side + (f.cat.dir - side) * k
        ink.place(local(x, y), flip * size, size)
        ink.rotate(-0.3 * (1 - k))
        ink.capShape()
    }

    private static func smooth(_ a: Double, _ b: Double, _ x: Double) -> CGFloat { CGFloat(WhalePath.smooth(a, b, x)) }

    /// The back wall's floor and skirting across this display, and at the end of the floor a side
    /// wall with the mouse's port in it.
    private func room(_ ink: inout Ink) {
        let w = screenFrame.width, h = screenFrame.height
        let fy = h * (1 - ToonLayout.floorShare)
        let skirt: CGFloat = 18 * u
        ink.place(.zero, 1, 1)
        let wallHere = layout.host(layout.wallX) == screenFrame
        let wx = layout.wallX - screenFrame.minX, ex = layout.edgeX - screenFrame.minX
        let (a, b): (CGFloat, CGFloat) = wallHere ? (side > 0 ? (0, wx) : (wx, w)) : (0, w)
        ink.line([P(a, fy), P(b, fy)], W(0.55), 1.2)
        ink.line([P(a, fy - skirt), P(b, fy - skirt)], I(0.45), 1)
        for k: CGFloat in [28, 64] { ink.line([P(0, fy + k * u), P(w, fy + k * u)], I(0.18), 1) }
        guard wallHere else { return }
        let drop: CGFloat = abs(ex - wx) * 0.5
        ink.line([P(wx, 0.1 * h), P(wx, fy)], I(0.35), 1)
        ink.line([P(wx, fy), P(ex, fy + drop)], W(0.55), 1.2)
        ink.line([P(wx, fy - skirt), P(ex, fy - skirt + drop)], I(0.45), 1)
        // The port sits in the side wall, which runs along the floor's diagonal.
        let c = local(layout.portX, layout.floorY(layout.portX) ?? 0)
        ink.setTransform(CGAffineTransform(a: side * 0.894 * u, b: 0.447 * u, c: 0, d: u, tx: c.x, ty: c.y))
        ink.line(Sketch.rr(-23, -40, 46, 40, 14), I(0.6), 1, closed: true)
        ink.shape(Sketch.rr(-18, -34, 36, 34, 11), W(0.9), 1.3)
        ink.line(Sketch.rr(-9, -20, 18, 5, 2.4), I(0.7), 1, closed: true)
    }

    /// A cookie on its way down by parachute from above its display, then waiting on the floor.
    private func drop(_ ink: inout Ink, _ drop: ToonWorld.Drop, t: Double) {
        guard let host = layout.host(drop.x), let fy = layout.floorY(drop.x) else { return }
        let since = t - drop.t0
        if let from = drop.from {
            // Knocked out of the jar: up out of its neck and over onto the floor.
            let k = CGFloat(since / ToonWorld.Drop.pop)
            if k < 1, let jy = layout.floorY(from) {
                let y0 = jy + 80 * u, y1 = fy + 7 * u
                let x = from + (drop.x - from) * k, y = y0 + (y1 - y0) * k + 90 * u * 4 * k * (1 - k)
                guard near(x, y) else { return }
                ink.place(local(x, y), u, u)
                ink.rotate(k * 9)
                ink.cookie(0, 0, 7, 1)
            } else if !drop.taken, let p = feet(drop.x) {
                ink.place(p, u, u)
                ink.cookie(0, -7, 7, 1)
            }
            return
        }
        if since < ToonWorld.Drop.fall {
            let e = Self.smooth(0, ToonWorld.Drop.fall, since)
            let top = host.maxY + 40 * u
            let sway = CGFloat(sin(t * 1.4)) * (1 - e)
            let x = drop.x + 22 * u * sway, y = top + (fy - top) * e
            guard near(x, y) else { return }
            ink.place(local(x, y), u, u)
            ink.rotate(0.15 * sway)
            ink.parachute(0, 0, 1)
        } else if let p = feet(drop.x) {
            ink.place(p, u, u)
            let landed = since - ToonWorld.Drop.fall
            if landed < 2 {
                let a = 0.7 * (1 - Self.smooth(1.4, 2, landed))
                ink.line(Sketch.bez(P(-40, 0), P(-30, -14), P(10, -14), P(30, 0), 12), W(a), 1.3)
            }
            if !drop.taken { ink.cookie(0, -7, 7, 1) }
        }
    }
}

private func P(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

private func lerp(_ a: CGFloat, _ b: CGFloat, _ k: CGFloat) -> CGFloat { a + (b - a) * min(1, max(0, k)) }

private func ease(_ a: CGFloat, _ b: CGFloat, _ x: CGFloat) -> CGFloat {
    let k = min(1, max(0, (x - a) / (b - a)))
    return k * k * (3 - 2 * k)
}

/// A stroke colour: white or indigo at a strength from 0 to 1.
private struct Paint {
    let indigo: Bool
    let a: CGFloat
}

private func W(_ a: CGFloat) -> Paint { Paint(indigo: false, a: a) }
private func I(_ a: CGFloat) -> Paint { Paint(indigo: true, a: a) }

/// Point lists for the shapes the characters are built from.
private enum Sketch {
    static func ell(_ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ n: Int = 28,
                    _ a0: CGFloat = 0, _ a1: CGFloat = 2 * .pi) -> [CGPoint] {
        (0...n).map { i in
            let a: CGFloat = a0 + (a1 - a0) * CGFloat(i) / CGFloat(n)
            return P(cx + rx * cos(a), cy + ry * sin(a))
        }
    }

    static func bez(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint, _ d: CGPoint, _ n: Int) -> [CGPoint] {
        (0...n).map { i in
            let t = CGFloat(i) / CGFloat(n), v = 1 - t
            let k0: CGFloat = v * v * v, k1: CGFloat = 3 * v * v * t
            let k2: CGFloat = 3 * v * t * t, k3: CGFloat = t * t * t
            let x: CGFloat = k0 * a.x + k1 * b.x + k2 * c.x + k3 * d.x
            let y: CGFloat = k0 * a.y + k1 * b.y + k2 * c.y + k3 * d.y
            return P(x, y)
        }
    }

    static func rr(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> [CGPoint] {
        let q = CGFloat.pi / 2
        let corners: [(CGFloat, CGFloat, CGFloat)] = [(x + w - r, y + h - r, 0), (x + r, y + h - r, q),
                                                     (x + r, y + r, 2 * q), (x + w - r, y + r, 3 * q)]
        var p: [CGPoint] = []
        for (cx, cy, a0) in corners {
            for i in 0...6 {
                let a: CGFloat = a0 + q * CGFloat(i) / 6
                p.append(P(cx + r * cos(a), cy + r * sin(a)))
            }
        }
        return p
    }

    /// The outline of a tube along a centreline, its radius running from r0 to r1, with a round tip.
    static func tube(_ c: [CGPoint], _ r0: CGFloat, _ r1: CGFloat) -> [CGPoint] {
        var left: [CGPoint] = [], right: [CGPoint] = []
        let n = c.count
        var nx: CGFloat = 0, ny: CGFloat = 0
        for i in 0..<n {
            let a = c[max(0, i - 1)], b = c[min(n - 1, i + 1)]
            nx = -(b.y - a.y)
            ny = b.x - a.x
            let l = max(0.0001, hypot(nx, ny))
            nx /= l
            ny /= l
            let r: CGFloat = r0 + (r1 - r0) * CGFloat(i) / CGFloat(n - 1)
            left.append(P(c[i].x + nx * r, c[i].y + ny * r))
            right.append(P(c[i].x - nx * r, c[i].y - ny * r))
        }
        let tip = c[n - 1], base = atan2(ny, nx)
        let cap: [CGPoint] = (1..<6).map { k in
            let a: CGFloat = base - .pi * CGFloat(k) / 6
            return P(tip.x + r1 * cos(a), tip.y + r1 * sin(a))
        }
        return left + cap + right.reversed()
    }

    /// Corner-cutting smoothing of a closed outline.
    static func chaikin(_ points: [CGPoint], _ n: Int) -> [CGPoint] {
        var p = points
        for _ in 0..<n {
            var q: [CGPoint] = []
            for i in 0..<p.count {
                let a = p[i], b = p[(i + 1) % p.count]
                q.append(P(a.x * 0.75 + b.x * 0.25, a.y * 0.75 + b.y * 0.25))
                q.append(P(a.x * 0.25 + b.x * 0.75, a.y * 0.25 + b.y * 0.75))
            }
            p = q
        }
        return p
    }

    static func star(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat) -> [CGPoint] {
        (0..<10).map { i in
            let a: CGFloat = -.pi / 2 + CGFloat(i) * .pi / 5
            let k: CGFloat = i % 2 == 1 ? r * 0.45 : r
            return P(cx + k * cos(a), cy + k * sin(a))
        }
    }
}

/// Collects one frame's shapes in drawing order, then draws them over their glow.
private struct Ink {
    enum Op {
        case hide(Path, Double)
        /// Path, colour, line width and glow strength.
        case line(Path, Color, CGFloat, Double)
        case fill(Path, Color, Double)
    }

    private static let accent = Color(red: 0.486, green: 0.549, blue: 1.0)   // #7c8cff

    let lineScale: CGFloat
    private(set) var ops: [Op] = []
    private var m = CGAffineTransform.identity
    private var stack: [(CGAffineTransform, Double)] = []
    var alpha: Double = 1

    init(lineScale: CGFloat) {
        self.lineScale = lineScale
    }

    /// Starts a new figure with its origin at `p` on the display, scaled by sx and sy.
    mutating func place(_ p: CGPoint, _ sx: CGFloat, _ sy: CGFloat) {
        stack.removeAll()
        alpha = 1
        m = CGAffineTransform(translationX: p.x, y: p.y).scaledBy(x: sx, y: sy)
    }

    mutating func setTransform(_ transform: CGAffineTransform) { m = transform }
    mutating func save() { stack.append((m, alpha)) }
    mutating func restore() {
        guard let top = stack.popLast() else { return }
        m = top.0
        alpha = top.1
    }
    mutating func translate(_ x: CGFloat, _ y: CGFloat) { m = m.translatedBy(x: x, y: y) }
    mutating func scale(_ x: CGFloat, _ y: CGFloat) { m = m.scaledBy(x: x, y: y) }
    mutating func rotate(_ a: CGFloat) { m = m.rotated(by: a) }

    private func color(_ paint: Paint) -> Color {
        let a = Double(min(1, (paint.indigo ? 0.85 : 0.92) * paint.a)) * alpha
        return paint.indigo ? Self.accent.opacity(a) : Color.white.opacity(a)
    }

    private func path(_ pts: [CGPoint], closed: Bool) -> Path {
        var path = Path()
        path.addLines(pts.map { $0.applying(m) })
        if closed { path.closeSubpath() }
        return path
    }

    mutating func line(_ pts: [CGPoint], _ paint: Paint, _ width: CGFloat, closed: Bool = false) {
        guard pts.count > 1, Double(paint.a) * alpha > 0.005 else { return }
        ops.append(.line(path(pts, closed: closed), color(paint), width * lineScale, Double(paint.a) * alpha))
    }

    mutating func hide(_ pts: [CGPoint]) {
        guard pts.count > 2, alpha > 0.005 else { return }
        ops.append(.hide(path(pts, closed: true), alpha))
    }

    mutating func shape(_ pts: [CGPoint], _ paint: Paint, _ width: CGFloat) {
        hide(pts)
        line(pts, paint, width, closed: true)
    }

    mutating func dot(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ paint: Paint) {
        guard Double(paint.a) * alpha > 0.005 else { return }
        let circle = Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)).applying(m)
        ops.append(.fill(circle, color(paint), Double(paint.a) * alpha))
    }

    func render(_ context: inout GraphicsContext) {
        context.drawLayer { glow in
            glow.addFilter(.blur(radius: 7))
            for op in ops {
                switch op {
                case let .line(path, _, width, strength):
                    glow.stroke(path, with: .color(Self.accent.opacity(min(1, 0.55 * strength))),
                                style: StrokeStyle(lineWidth: width * 2.4, lineCap: .round, lineJoin: .round))
                case let .fill(path, _, strength):
                    glow.fill(path, with: .color(Self.accent.opacity(min(1, 0.55 * strength))))
                case .hide:
                    break
                }
            }
        }
        for op in ops {
            switch op {
            case let .hide(path, a):
                context.fill(path, with: .color(.black.opacity(a)))
            case let .line(path, color, width, _):
                context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
            case let .fill(path, color, _):
                context.fill(path, with: .color(color))
            }
        }
    }
}

// MARK: Props

private extension Ink {
    mutating func cookie(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ a: CGFloat, _ width: CGFloat = 1.2) {
        shape(Sketch.ell(x, y, r, r * 0.96, 18), W(a), width)
        let chips: [(CGFloat, CGFloat)] = [(-0.38, -0.3), (0.3, -0.12), (-0.08, 0.42), (0.44, 0.4)]
        for (dx, dy) in chips { dot(x + dx * r, y + dy * r, max(0.7, r * 0.13), I(a)) }
    }

    /// A glass jar on the floor at x holding n cookies.
    mutating func jar(_ x: CGFloat, _ y: CGFloat, _ n: Int) {
        let body = Sketch.rr(x - 27, y - 62, 54, 62, 12)
        hide(body)
        for i in 0..<n {
            let col = CGFloat(i % 3), row = CGFloat(i / 3)
            cookie(x - 13 + col * 13 + row * 6, y - 10 - row * 12, 6.5, 1)
        }
        line(body, W(0.9), 1.4, closed: true)
        line([P(x + 18, y - 50), P(x + 18, y - 26)], I(0.6), 1.4)
        shape(Sketch.rr(x - 22, y - 74, 44, 11, 5), W(0.9), 1.3)
        shape(Sketch.ell(x, y - 78, 5, 4, 14), W(0.9), 1.2)
    }

    /// The cat's bed: a keyboard seen from the side, centred on x.
    mutating func keyboard(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat) {
        let left = x - 84 * s, right = x + 84 * s, top = y - 10 * s, back = 9 * s
        shape([P(left, y), P(right, y), P(right, top), P(right - back, top - back), P(left + back * 0.4, top - back), P(left, top)], W(0.8), 1.3)
        line([P(left, top), P(right, top)], I(0.5), 1)
        for row in 0..<2 {
            let r = CGFloat(row)
            let yy = top - 2.6 * s - r * 3.6 * s
            var kx = left + (4 + r * 3) * s
            while kx < right - (12 + r * 2) * s {
                line([P(kx, yy), P(kx + 7.5 * s, yy)], I(0.75), 1.4)
                kx += 11.5 * s
            }
        }
    }

    /// A ball centred on (x, y), its seams turned through `spin`.
    mutating func ball(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, spin: CGFloat) {
        shape(Sketch.ell(x, y, r, r, 24), W(1), 1.3)
        save()
        translate(x, y)
        rotate(spin)
        line(Sketch.ell(-r * 1.3, 0, r * 0.8, r * 0.8, 12, -0.95, 0.95), I(1), 1.1)
        line(Sketch.ell(r * 1.3, 0, r * 0.8, r * 0.8, 12, .pi - 0.95, .pi + 0.95), I(1), 1.1)
        restore()
    }

    mutating func parachute(_ x: CGFloat, _ y: CGFloat, _ a: CGFloat) {
        var canopy = Sketch.ell(x, y - 70, 34, 24, 24, .pi, 2 * .pi)
        for i in 0...6 { canopy.append(P(x + 34 - CGFloat(i) * 68 / 6, y - 70 + (i % 2 == 1 ? 4 : 0))) }
        shape(canopy, W(a), 1.3)
        for gx: CGFloat in [-14, 14] {
            line(Sketch.bez(P(x + gx * 0.15, y - 94), P(x + gx * 0.7, y - 90), P(x + gx, y - 80), P(x + gx, y - 70), 10), I(0.6 * a), 1)
        }
        for sx: CGFloat in [-34, -12, 12, 34] { line([P(x + sx, y - 70), P(x + sx * 0.2, y - 8)], W(0.55 * a), 1) }
        cookie(x, y - 6, 7, a)
    }

    // MARK: Effects

    mutating func zees(_ x: CGFloat, _ y: CGFloat, t: Double, _ a: CGFloat) {
        for k in 0..<3 {
            let v = CGFloat((t * 0.45 + Double(k) / 3).truncatingRemainder(dividingBy: 1))
            let size: CGFloat = 5 + 7 * v
            let zx: CGFloat = x + 16 * v + sin(v * 6) * 4, zy: CGFloat = y - 70 * v
            line([P(zx, zy), P(zx + size, zy), P(zx, zy + size), P(zx + size, zy + size)], W(a * sin(v * .pi)), 1.3)
        }
    }

    /// A "!" or "?" over a head.
    mutating func mark(_ kind: Character, _ x: CGFloat, _ y: CGFloat, _ a: CGFloat) {
        if kind == "?" {
            var hook = Sketch.ell(x, y - 9, 5.5, 5.5, 16, .pi, .pi * 2.4)
            hook.append(P(x + 0.5, y + 1))
            line(hook, W(a), 2)
            dot(x + 0.5, y + 6.5, 1.8, W(a))
        } else {
            line([P(x, y - 14), P(x, y + 1)], W(a), 2.4)
            dot(x, y + 6.5, 1.9, W(a))
        }
    }

    /// Stars circling over a head.
    mutating func dizzy(_ x: CGFloat, _ y: CGFloat, t: Double, _ a: CGFloat) {
        for k in 0..<5 {
            let g = CGFloat(t * 3) + CGFloat(k) * 2 * .pi / 5
            let front = sin(g) > 0
            shape(Sketch.star(x + 34 * cos(g), y + 9 * sin(g), front ? 7 : 5.5), front ? W(a) : I(a), 1.2)
        }
    }

    /// Short lines bursting out from a point; r runs 0 to 1 through the burst.
    mutating func burst(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ a: CGFloat) {
        for k in 0..<8 {
            let g = CGFloat(k) * .pi / 4 + 0.3
            let r0: CGFloat = 10 + 18 * r, r1: CGFloat = 18 + 34 * r
            line([P(x + cos(g) * r0, y + sin(g) * r0), P(x + cos(g) * r1, y + sin(g) * r1)], W(a), 1.6)
        }
    }

    /// Crumbs flying out and falling; k runs 0 to 1 through the burst.
    mutating func crumbs(_ k: CGFloat, _ a: CGFloat) {
        let spread: [CGFloat] = [-1, -0.55, -0.15, 0.3, 0.7, 1.05]
        for (i, dx) in spread.enumerated() {
            let up: CGFloat = 14 + CGFloat(i % 3) * 6
            dot(dx * 26 * k, -up * k + 60 * k * k, 1.6, i % 2 == 0 ? W(a) : I(a))
        }
    }

    mutating func speed(_ x: CGFloat, _ y: CGFloat, dir: CGFloat, _ n: Int, _ a: CGFloat) {
        for k in 0..<n {
            let kk = CGFloat(k)
            let yy = y - 12 - kk * 13, len: CGFloat = 26 + CGFloat(k % 2) * 14
            line([P(x - dir * (14 + kk * 6), yy), P(x - dir * (14 + kk * 6 + len), yy)], I(a), 1.2)
        }
    }
}

// MARK: The mouse

private extension Ink {
    /// The mouse with its feet on the origin, facing +x. Its body is a computer mouse's shell and its
    /// tail a cable with a plug.
    mutating func mouse(_ st: ToonWorld.MousePose, t: Double) {
        if st.tug != 0 { rotate(-0.35 * st.tug) }
        let ph = CGFloat(st.phase), run = st.run, tip = st.tip
        let hop: CGFloat = st.alarm > 0 ? sin(min(1, st.alarm) * .pi) : 0
        let alarmed = st.alarm > 0 || st.scared
        let bob: CGFloat = -abs(sin(ph)) * (2 * run + 2.5 * tip) - 7 * hop
        let sway = CGFloat(sin(t * 2.6)) * 4
        // Tickling, the cable is raised back over the mouse's head to the dog's nose.
        let tk = st.tickle
        let wig: CGFloat = CGFloat(sin(t * 16)) * 4 * tk
        var cable = Sketch.bez(P(-18, -9 + bob),
                               P(lerp(-32, -30, tk), lerp(-1 - 6 * run, -36, tk)),
                               P(lerp(-42, -40, tk), lerp(-24 + sway, -64 + wig, tk)),
                               P(lerp(-60 + 10 * run, -50 + wig, tk), lerp(-15 - 8 * run + sway, -55 + wig * 0.5, tk)), 22)
        if let pin = st.pin {
            let a = P(-18, -9 + bob), b = P(-pin + 11.5, -3.2)
            cable = (0...12).map { i in
                let k = CGFloat(i) / 12
                return P(a.x + (b.x - a.x) * k, a.y + (b.y - a.y) * k)
            }
        }
        line(cable, W(0.85), 1.4)
        let e = cable[cable.count - 1], q = cable[cable.count - 3]
        save()
        translate(e.x, e.y)
        rotate(atan2(e.y - q.y, e.x - q.x))
        shape([P(0, -3.2), P(7.5, -3.2), P(7.5, 3.2), P(0, 3.2)], W(0.9), 1.2)
        line([P(7.5, -1.8), P(11.5, -1.8), P(11.5, 1.8), P(7.5, 1.8)], I(1), 1.1, closed: true)
        restore()
        mouseLeg(-9, .pi, far: true, ph: ph, run: run, tip: tip, bob: bob)
        mouseLeg(7, 0, far: true, ph: ph, run: run, tip: tip, bob: bob)
        save()
        translate(0, bob)
        rotate(0.1 * run - 0.08 * tip)
        let nib: CGFloat = st.nibble != 0 ? CGFloat(sin(st.nibble)) * 1.2 : 0
        shape(Sketch.ell(-9, -30, 7, 7, 20), W(0.7), 1.2)
        let outline = [P(-15, -4), P(-21, -12), P(-15, -25), P(0, -29), P(13, -24), P(21, -12), P(17, -4)]
        shape(Sketch.chaikin(outline, 3), W(1), 1.4)
        line([P(-18, -9), P(19.5, -9)], I(0.55), 1)
        line(Sketch.bez(P(6.5, -28), P(7.5, -22), P(9, -15), P(10.5, -9), 8), I(0.75), 1)
        shape(Sketch.ell(-3, -31, 7.5, 7.5, 22), W(1), 1.3)
        line(Sketch.ell(-2.6, -31, 4.4, 4.4, 16), I(0.8), 1, closed: true)
        shape(Sketch.ell(11.5, -26, 3.4, 2.4, 14), W(1), 1.1)
        line([P(10, -26.4), P(13, -26.4)], I(0.9), 0.9)
        let er: CGFloat = alarmed ? 1.3 : 1
        shape(Sketch.ell(13.5, -16.5, 3.2 * er, 3.8 * er, 14), W(1), 1.1)
        dot(14.5, -16.5 + nib * 0.3, alarmed ? 1.1 : 1.6, W(1))
        dot(21.5, -11 + nib, 1.9, W(1))
        for k: CGFloat in [-1, 0, 1] { line([P(20.5, -11 + nib), P(30, -11 + nib + k * 4)], I(0.75), 0.8) }
        if st.carry { cookie(25.5, -6 + nib, 5.5, 1, 1.1) }
        restore()
        mouseLeg(-8, 0, far: false, ph: ph, run: run, tip: tip, bob: bob)
        mouseLeg(8, .pi, far: false, ph: ph, run: run, tip: tip, bob: bob)
        if alarmed {
            let k: CGFloat = st.alarm > 0 ? min(1, st.alarm * 3) : 1
            for g: CGFloat in [-0.5, 0, 0.5] {
                let ax: CGFloat = -3 + sin(g) * 12, ay: CGFloat = -44 + bob - cos(g) * 6
                line([P(ax, ay), P(ax + sin(g) * 7 * k, ay - cos(g) * 7 * k)], I(1), 1.3)
            }
        }
    }

    private mutating func mouseLeg(_ hx: CGFloat, _ off: CGFloat, far: Bool, ph: CGFloat, run: CGFloat, tip: CGFloat, bob: CGFloat) {
        let g = ph + off, stride: CGFloat = 6 * run + 4 * tip
        let fx: CGFloat = hx + sin(g) * stride
        let fy: CGFloat = -max(0, cos(g)) * (3 * run + 5 * tip)
        let c = far ? W(0.5) : W(0.9)
        line([P(hx, -5 + bob), P(fx, fy)], c, 1.3)
        line([P(fx - 1, fy), P(fx + 3.5, fy)], c, 1.5)
    }
}

// MARK: The cat

private extension Ink {
    /// The guard cat with its feet on the origin, facing +x. Its nose is 86 units ahead.
    mutating func cat(_ st: ToonWorld.CatPose, t: Double, cap: Bool) {
        if st.pancake > 0 { scale(1 + 0.3 * st.pancake, 1 - 0.62 * st.pancake) }
        if st.squash > 0 {
            translate(86, 0)
            scale(1 - 0.42 * st.squash, 1 + 0.16 * st.squash)
            translate(-86, 0)
        }
        if st.lean != 0 {
            translate(-30, 0)
            rotate(st.lean)
            translate(30, 0)
        }
        let ph = CGFloat(st.phase), run = st.run, sneak = st.sneak, crouch = st.crouch
        let bob: CGFloat = -abs(sin(ph)) * (5 * run + 6 * sneak)
        let by: CGFloat = -52 + 12 * sneak + 3 * run + 16 * crouch + bob
        let rx: CGFloat = 42 + 8 * run, ry: CGFloat = 21 - 3 * run
        let tw: CGFloat = CGFloat(sin(t * 1.8)) * 10 * (1 - run) + CGFloat(sin(t * 14)) * 6 * crouch
        let flick = CGFloat(sin(t * 9)) * 6
        let tail = Sketch.bez(P(-rx + 6, by - 4),
                              P(lerp(-rx - 24, -rx - 40, run), lerp(by - 10, by - 6, run)),
                              P(lerp(-rx - 12 + tw, -rx - 70, run), lerp(by - 70, by - 14, run)),
                              P(lerp(-rx - 36 + tw, -rx - 100, run), lerp(by - 84, by - 24 + flick, run)), 22)
        shape(Sketch.tube(tail, 6, 4), W(0.95), 1.6)
        for i in [14, 18] { ring(tail, i, 6 - 2 * CGFloat(i) / 21, 1.6) }
        catLeg(-rx * 0.55, .pi, far: true, st: st, by: by, ry: ry)
        catLeg(rx * 0.6, 0, far: true, st: st, by: by, ry: ry)
        let body: [CGPoint] = Sketch.ell(0, by, rx, ry, 36).map { p in
            p.y > by ? P(p.x, p.y + 3 * cos(p.x / rx * .pi / 2)) : p
        }
        shape(body, W(1), 1.6)
        for k: CGFloat in [-0.5, 0, 0.5] {
            let x0 = k * rx
            line(Sketch.bez(P(x0 - 6, by - ry + 1), P(x0 - 2, by - ry * 0.5), P(x0 + 4, by - ry * 0.3), P(x0 + 2, by - 2), 8), I(0.7), 1.2)
        }
        line(Sketch.ell(-rx * 0.45, by + 4, 16, 12, 12, -2.2, -0.2), I(0.5), 1)
        catLeg(-rx * 0.5, 0, far: false, st: st, by: by, ry: ry)
        if st.paw == nil { catLeg(rx * 0.65, .pi, far: false, st: st, by: by, ry: ry) }
        let hx: CGFloat = 58 + 6 * run - 2 * sneak
        let hy: CGFloat = by - 34 + 10 * run + 6 * sneak + 4 * crouch
        catHead(hx, hy, face: st.face, t: t, look: st.look, cap: cap)
        let chew: CGFloat = st.munch != 0 ? CGFloat(sin(st.munch)) * 1.5 : 0
        if st.ball { ball(hx + 30, hy + 17, ToonWorld.ballRadius / ToonWorld.catScale, spin: 0.4) }
        if st.cookie { cookie(hx + 29, hy + 13 + chew, 6.5, 1) }
        if let paw = st.paw { reach(P(rx * 0.65, by + ry * 0.4), paw) }
    }

    /// The near front leg stretched from the shoulder to a paw at `to`, however far that is.
    private mutating func reach(_ hip: CGPoint, _ to: CGPoint) {
        let mid = P((hip.x + to.x) / 2, min(hip.y, to.y) - 8 - 0.06 * abs(to.x - hip.x))
        shape(Sketch.tube(Sketch.bez(hip, mid, mid, P(to.x, to.y - 4), 12), 6, 4.2), W(1), 1.5)
        shape(Sketch.ell(to.x + 3, to.y - 3.5, 9, 4.5, 16), W(1), 1.4)
        for k: CGFloat in [-3, 1.5, 6] { line([P(to.x + k + 2, to.y - 1), P(to.x + k + 3, to.y - 5)], I(0.7), 0.9) }
    }

    /// A stripe across a tail at point i.
    private mutating func ring(_ tail: [CGPoint], _ i: Int, _ r: CGFloat, _ width: CGFloat) {
        let p = tail[i], q = tail[i + 1]
        let l = max(0.0001, hypot(q.x - p.x, q.y - p.y))
        let nx = -(q.y - p.y) / l, ny = (q.x - p.x) / l
        line([P(p.x + nx * r, p.y + ny * r), P(p.x - nx * r, p.y - ny * r)], I(0.9), width)
    }

    private mutating func catLeg(_ hx: CGFloat, _ off: CGFloat, far: Bool, st: ToonWorld.CatPose, by: CGFloat, ry: CGFloat) {
        let g = CGFloat(st.phase) + off
        let stride: CGFloat = 20 * st.run + 13 * st.sneak
        let lift: CGFloat = max(0, cos(g)) * (10 * st.run + 24 * st.sneak)
        let fx: CGFloat = hx + sin(g) * stride, fy: CGFloat = -lift
        let hip = P(hx, by + ry * 0.4)
        let bend: CGFloat = (hx > 0 ? -6 : 6) * (1 + st.sneak + 1.5 * st.crouch)
        let knee = P((hip.x + fx) / 2 + bend, (hip.y + fy) / 2 - 4 * st.sneak)
        let c = far ? W(0.55) : W(1)
        shape(Sketch.tube([hip, knee, P(fx, fy - 4)], 6, 4.2), c, 1.5)
        shape(Sketch.ell(fx + 3, fy - 3.5, 9, 4.5, 16), c, 1.4)
    }

    /// An eye with its top covered by a lid along y = ly + slope * (x - ex).
    private mutating func lidEye(_ ex: CGFloat, _ ey: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ pr: CGFloat,
                                 look: CGVector, ly: CGFloat, slope: CGFloat) {
        shape(Sketch.ell(ex, ey, rx, ry, 20), W(1), 1.3)
        let px: CGFloat = ex + look.dx * (rx - pr - 0.8) * 0.8
        let py: CGFloat = max(ey + look.dy * (ry - pr) * 0.6, ly + slope * (px - ex) + pr + 0.4)
        dot(px, py, pr, W(1))
        let lid = Sketch.ell(ex, ey, rx, ry, 32, .pi / 2, .pi * 2.5).filter { $0.y < ly + slope * ($0.x - ex) }
        if lid.count > 2 { shape(lid, W(1), 1.3) }
    }

    private mutating func ear(_ bx: CGFloat, _ hx: CGFloat, _ hy: CGFloat, tip: CGFloat, far: Bool) {
        let c = far ? W(0.72) : W(1)
        shape([P(bx - 9, hy - 22), P(hx + tip, hy - 58), P(bx + 9, hy - 26)], c, 1.5)
        line([P(bx - 4, hy - 27), P(hx + tip + 0.5, hy - 50), P(bx + 4, hy - 29)], I(0.8), 1.1)
    }

    /// The cat's head centred on (hx, hy), under a guard's peaked cap. peek opens one eye under the
    /// cap while it sleeps; lump is the bump the ball left, which lifts the cap.
    mutating func catHead(_ hx: CGFloat, _ hy: CGFloat, face: ToonWorld.Face, t: Double,
                          look: CGVector = CGVector(dx: 1, dy: 0.1), peek: CGFloat = 0,
                          cap: Bool = true, lump: CGFloat = 0, capPop: CGFloat = 0) {
        let r: CGFloat = 27
        var capY: CGFloat
        switch face {
        case .shock: capY = -13
        case .puzzled: capY = -4
        case .sleep: capY = 11 - 13 * peek
        default: capY = 0
        }
        capY -= 12 * lump + 22 * capPop
        let capRot: CGFloat
        switch face {
        case .dizzy: capRot = 0.32 + 0.06 * CGFloat(sin(t * 5))
        case .sleep: capRot = 0.06
        case .puzzled: capRot = -0.08
        default: capRot = 0
        }
        let head: [CGPoint] = Sketch.ell(hx, hy, r, r * 0.94, 40).map { p in
            let g = atan2(p.y - hy, p.x - hx)
            let tuft: CGFloat = g > 1.3 && g < 2.7 ? 1 + 0.1 * abs(sin(g * 8)) : 1
            return P(hx + (p.x - hx) * tuft, hy + (p.y - hy) * tuft)
        }
        shape(head, W(1), 1.6)
        if face != .shock {
            ear(hx - 10, hx, hy, tip: -14, far: true)
            ear(hx + 7, hx, hy, tip: 10, far: false)
        }
        for k: CGFloat in [0, 6] { line([P(hx - 21, hy + 3 + k), P(hx - 12, hy + 2 + k)], I(0.75), 1.3) }
        // The bump pokes out from under the back of the cap.
        if lump > 0.02 {
            shape(Sketch.ell(hx - 20, hy - 19 - 6 * lump, 4 + 7 * lump, 3 + 8 * lump, 18), W(1), 1.4)
        }
        if cap {
            save()
            translate(hx, hy + capY)
            rotate(capRot)
            capShape()
            restore()
        } else {
            line(Sketch.bez(P(hx - 8, hy - 24), P(hx - 4, hy - 33), P(hx + 2, hy - 31), P(hx + 1, hy - 25), 8), W(1), 1.3)
            line(Sketch.bez(P(hx + 1, hy - 25), P(hx + 5, hy - 32), P(hx + 10, hy - 30), P(hx + 8, hy - 24), 8), W(1), 1.3)
        }
        if face == .shock && cap {
            ear(hx - 10, hx, hy, tip: -14, far: true)
            ear(hx + 7, hx, hy, tip: 10, far: false)
        }
        let eyes: [(CGFloat, CGFloat, CGFloat)] = [(hx + 4, hy - 3, 0.85), (hx + 16, hy - 4, 1)]
        for (ex, ey, k) in eyes { eye(ex, ey, k, face: face, t: t, look: look, peek: peek) }
        shape([P(hx + 24, hy + 2), P(hx + 30, hy), P(hx + 28.5, hy + 5)], W(1), 1.2)
        for k: CGFloat in [-1, 0, 1] { line([P(hx + 27, hy + 8), P(hx + 45, hy + 4 + k * 5)], I(0.8), 0.9) }
        if face != .shock { line([P(hx + 28.2, hy + 5), P(hx + 27, hy + 9.5)], W(0.9), 1.1) }
        switch face {
        case .shock:
            shape(Sketch.ell(hx + 21, hy + 14, 3.6, 4.8, 16), W(1), 1.2)
        case .sly:
            line(Sketch.bez(P(hx + 12, hy + 9), P(hx + 16, hy + 16), P(hx + 24, hy + 15), P(hx + 27, hy + 9.5), 10), W(1), 1.4)
        case .dizzy:
            line((0..<6).map { i in P(hx + 15 + CGFloat(i) * 2.4, hy + 13 + (i % 2 == 1 ? 2 : -1)) }, W(1), 1.1)
        case .cross:
            line([P(hx + 15, hy + 14), P(hx + 20, hy + 12), P(hx + 26, hy + 14)], W(1), 1.3)
        case .alert:
            line([P(hx + 17, hy + 11), P(hx + 20, hy + 13.5), P(hx + 23, hy + 11), P(hx + 26, hy + 13.5)], W(0.9), 1.1)
        case .puzzled:
            line([P(hx + 17, hy + 13), P(hx + 26, hy + 11)], W(0.9), 1.2)
        case .bored, .sleep:
            line([P(hx + 17, hy + 12.5), P(hx + 27, hy + 9.5)], W(0.9), 1.1)
        case .laugh:
            shape(Sketch.chaikin([P(hx + 8, hy + 7), P(hx + 32, hy + 4), P(hx + 29, hy + 18), P(hx + 19, hy + 23), P(hx + 11, hy + 17)], 2), W(1), 1.3)
            line(Sketch.ell(hx + 22, hy + 19, 5, 3, 10, .pi + 0.4, 2 * .pi - 0.4), I(0.9), 1.1)
            for k: CGFloat in [14, 20, 26] { line([P(hx + k, hy + 6.4), P(hx + k, hy + 9.6)], I(0.8), 1) }
        case .grin:
            shape(Sketch.chaikin([P(hx + 9, hy + 8), P(hx + 31, hy + 5), P(hx + 27, hy + 15), P(hx + 13, hy + 16)], 2), W(1), 1.3)
            for k: CGFloat in [14.5, 19, 23.5] { line([P(hx + k, hy + 7.6), P(hx + k, hy + 15.2)], I(0.8), 1) }
            shape(Sketch.chaikin([P(hx - 16, hy - 16), P(hx - 12, hy - 7), P(hx - 16, hy - 4), P(hx - 20, hy - 7)], 2), I(0.9), 1.1)
        }
    }

    /// The guard's peaked cap, in the frame of the head it sits on.
    mutating func capShape() {
        shape(Sketch.chaikin([P(-21, -22), P(-27, -31), P(-16, -40), P(16, -42), P(31, -33), P(23, -24)], 2), W(1), 1.5)
        shape([P(-21, -14), P(22, -16), P(23, -24), P(-21, -22)], W(1), 1.5)
        line([P(-20, -18), P(22, -20)], I(0.6), 1)
        shape(Sketch.chaikin([P(21, -17), P(34, -16), P(44, -12), P(41, -9), P(22, -12)], 2), W(1), 1.4)
        shape(Sketch.star(6, -31, 5), I(1), 1.2)
    }

    private mutating func eye(_ ex: CGFloat, _ ey: CGFloat, _ k: CGFloat, face: ToonWorld.Face, t: Double,
                              look: CGVector, peek: CGFloat) {
        let rx: CGFloat = 6.8 * k, ry: CGFloat = 8.6 * k
        switch face {
        case .sleep:
            if peek > 0.02 && k == 1 {
                shape(Sketch.ell(ex, ey, rx, ry * peek, 18), W(1), 1.4)
                dot(ex + 2, ey + peek, 2.4 * peek, W(1))
            } else if peek > 0.02 {
                line(Sketch.ell(ex, ey - 1, rx * 0.9, 3, 10, 0.2, .pi - 0.2), W(1), 1.3)
            }
        case .dizzy:
            let spiral: [CGPoint] = (0...24).map { i in
                let g = CGFloat(i) / 24 * .pi * 4 + CGFloat(t * 6)
                let rr: CGFloat = 5.5 * k * CGFloat(i) / 24
                return P(ex + rr * cos(g), ey + rr * sin(g))
            }
            line(spiral, W(1), 1.1)
        case .shock:
            shape(Sketch.ell(ex, ey - 2, rx * 1.1, ry * 1.3, 20), W(1), 1.3)
            dot(ex + 1, ey - 1, 1.4, W(1))
            line(Sketch.ell(ex, ey - 17, 5 * k, 3, 10, .pi + 0.3, .pi * 2 - 0.3), W(1), 1.4)
        case .bored:
            lidEye(ex, ey, rx, ry, 2.6 * k, look: look, ly: ey + ry * 0.12, slope: -0.08)
        case .sly:
            lidEye(ex, ey, rx, ry, 2.6 * k, look: CGVector(dx: 1, dy: 0.3), ly: ey - ry * 0.1, slope: 0.6)
        case .laugh:
            line(Sketch.ell(ex, ey + 2, rx * 0.95, 5, 12, .pi + 0.25, 2 * .pi - 0.25), W(1), 1.6)
            if k == 1 { line(Sketch.bez(P(ex + 5, ey + 6), P(ex + 9, ey + 10), P(ex + 8, ey + 14), P(ex + 5, ey + 13), 6), I(0.9), 1) }
        case .puzzled where k < 1:
            lidEye(ex, ey, rx, ry, 2.2 * k, look: look, ly: ey - ry * 0.2, slope: -0.2)
        default:
            let big: CGFloat = face == .alert ? 1.1 : 1
            let pr: CGFloat = (face == .alert ? 3 : 2.6) * k
            shape(Sketch.ell(ex, ey, rx * big, ry * big, 20), W(1), 1.3)
            dot(ex + look.dx * (rx * big - pr - 0.8) * 0.8, ey + look.dy * (ry * big - pr - 0.8) * 0.8, pr, W(1))
            if face == .cross { line([P(ex - 6.5 * k, ey - 11), P(ex + 6 * k, ey - 6)], W(1), 2) }
            if face == .puzzled { line(Sketch.ell(ex, ey - 9, 5.5, 3.5, 10, .pi + 0.2, .pi * 2 - 0.2), W(1), 1.5) }
            if face == .grin { line([P(ex - 5 * k, ey - 10), P(ex + 5 * k, ey - 14)], W(1), 1.5) }
        }
    }

    /// The cat curled up asleep on whatever is under it at (x, y). flop squashes it as it settles down.
    mutating func catCurl(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat, t: Double, peek: CGFloat, flop: CGFloat,
                          face: ToonWorld.Face, cap: Bool, lump: CGFloat, capPop: CGFloat) {
        save()
        translate(x, y)
        scale(s * (1 + 0.1 * flop), s * (1 - 0.15 * flop))
        curledCat(t: t, peek: peek, face: face, cap: cap, lump: lump, capPop: capPop)
        restore()
    }

    /// The cat blown off its keyboard, rolling curled up with its middle on the origin.
    mutating func catBall(angle: CGFloat, t: Double, cap: Bool) {
        rotate(angle)
        translate(8, 25)
        curledCat(t: t, peek: 0, face: .dizzy, cap: cap, lump: 0, capPop: 0)
    }

    /// The curled-up cat with its middle at (-8, -25).
    private mutating func curledCat(t: Double, peek: CGFloat, face: ToonWorld.Face, cap: Bool, lump: CGFloat, capPop: CGFloat) {
        let br = CGFloat(sin(t * 1.6)) * 1.6
        shape(Sketch.ell(-8, -25 - br / 2, 60, 25 + br, 40), W(1), 1.6)
        for k: CGFloat in [-0.55, -0.15, 0.25] {
            let x0 = k * 60
            line(Sketch.bez(P(x0 - 10, -50 - br), P(x0 - 6, -40), P(x0, -34), P(x0 - 2, -24), 8), I(0.7), 1.2)
        }
        line(Sketch.ell(-34, -18, 24, 14, 14, -2.6, -0.4), I(0.5), 1)
        let tail = Sketch.bez(P(-66, -18), P(-90, 4), P(-40, -2), P(26, -5), 20)
        shape(Sketch.tube(tail, 5.5, 3.6), W(0.95), 1.5)
        for i in [14, 17] { ring(tail, i, 5.5 - 1.9 * CGFloat(i) / 19, 1.5) }
        save()
        translate(48, -30)
        rotate(0.1)
        catHead(0, 0, face: face, t: t, peek: peek, cap: cap, lump: lump, capPop: capPop)
        restore()
        shape(Sketch.ell(58, -5, 9, 4.6, 14), W(1), 1.3)
        shape(Sketch.ell(41, -4.5, 9, 4.6, 14), W(1), 1.3)
    }
}

// MARK: The dog

private extension Ink {
    /// The back of the dog's cage, with the middle of its floor on the origin and its end bars at
    /// +x: the tray, the back panel set up and back for depth, the roof's sides and the end bars,
    /// which are seen edge on.
    mutating func cageBack() {
        let b = ToonLayout.cageBack, e = ToonLayout.cageEnd, top = -ToonLayout.cageTop
        let dx: CGFloat = 12, dy: CGFloat = -9
        line([P(b + dx, -7 + dy), P(b + dx, top + dy), P(e + dx, top + dy), P(e + dx, -7 + dy)], I(0.45), 1)
        var x = b + dx + 16.8
        while x < e + dx - 4 {
            line([P(x, -7 + dy), P(x, top + dy)], I(0.28), 1)
            x += 16.8
        }
        for k: CGFloat in [1 / 3, 2 / 3] {
            line([P(e + dx * k, -7 + dy * k), P(e + dx * k, top + dy * k)], W(0.5), 1.1)
        }
        for cx in [b, e] { line([P(cx, top), P(cx + dx, top + dy)], W(0.6), 1.1) }
        line([P(b, -7), P(b + dx, -7 + dy)], I(0.45), 1)
        line([P(e, -7), P(e + dx, -7 + dy)], I(0.45), 1)
        var r = b + 34
        while r < e {
            line([P(r, top), P(r + dx, top + dy)], I(0.3), 1)
            r += 34
        }
        let mid = (b + e) / 2 + dx / 2
        line(Sketch.ell(mid, top + dy / 2 - 2, 22, 12, 16, .pi, 2 * .pi), W(0.8), 1.4)
        shape([P(b - 4, 0), P(e + 4, 0), P(e + 4, -7), P(b - 4, -7)], W(0.75), 1.3)
    }

    /// The front of the cage, drawn over whatever is inside: the frame, the bars and the door, which
    /// hangs from the end post and swings out towards the viewer as gate runs 0 to 1. The bolt on
    /// its free edge slides back towards the hinge as bolt runs 0 to 1.
    mutating func cageFront(gate: CGFloat, bolt: CGFloat) {
        let b = ToonLayout.cageBack, door = ToonLayout.cageDoor, e = ToonLayout.cageEnd, top = -ToonLayout.cageTop
        line([P(b, -7), P(b, top), P(e, top), P(e, -7)], W(0.95), 1.6)
        line([P(b, -7), P(door - 2, -7)], W(0.8), 1.3)
        line([P(door - 2, -7), P(door - 2, top)], W(0.9), 1.4)
        var x = b + 16.8
        while x < door - 8 {
            line([P(x, -7), P(x, top)], W(0.7), 1.2)
            x += 16.8
        }
        line([P(b, top + 14), P(door - 2, top + 14)], I(0.5), 1)
        // The door: its free edge swings round the hinge and drops a little as it comes towards us.
        let angle = 160 * CGFloat.pi / 180 * gate
        let w = e - door
        let fx = e - w * cos(angle), sag = 8 * sin(angle)
        let lo: CGFloat = -10, hi = top + 5
        line([P(e, lo), P(fx, lo + sag), P(fx, hi + sag), P(e, hi)], W(1), 1.5)
        for k: CGFloat in [1 / 3, 2 / 3] {
            let bx = e + (fx - e) * k
            line([P(bx, lo + sag * k), P(bx, hi + sag * k)], W(0.75), 1.2)
        }
        line([P(e, (lo + hi) / 2), P(fx, (lo + hi) / 2 + sag)], I(0.6), 1)
        for hy in [lo - 12, hi + 12] { shape(Sketch.ell(e, hy, 3, 4, 10), W(0.9), 1.1) }
        let by: CGFloat = -18 + sag
        let shift: CGFloat = 12 * bolt * (fx < e ? 1 : -1)
        shape(Sketch.rr(min(fx, fx + 10 * (fx < e ? 1 : -1)) - 0.5, by - 3.5, 11, 7, 2), W(0.9), 1.1)
        line([P(fx - 10 + shift, by), P(fx + 8 + shift, by)], W(1), 2.4)
        line([P(fx + 8 + shift, by), P(fx + 8 + shift, by - 6)], W(1), 1.8)
        dot(fx + 8 + shift, by - 7, 2, W(1))
    }

    /// The dog's cushion, centred on the origin.
    mutating func cushion() {
        let pad = Sketch.chaikin([P(-90, 0), P(90, 0), P(98, -9), P(90, -20), P(-90, -20), P(-98, -9)], 2)
        shape(pad, W(0.85), 1.4)
        line([P(-84, -10), P(84, -10)], I(0.45), 1)
        for bx: CGFloat in [-46, 0, 46] {
            line([P(bx - 3, -13), P(bx + 3, -7)], I(0.7), 1.1)
            line([P(bx - 3, -7), P(bx + 3, -13)], I(0.7), 1.1)
        }
    }

    /// The hound standing, feet on the origin, facing +x. Its nose is 124 units ahead.
    mutating func dog(_ st: ToonWorld.DogPose, t: Double) {
        if st.lunge != 0 { translate(st.lunge, 0) }
        if st.squash > 0 {
            translate(124, 0)
            scale(1 - 0.28 * st.squash, 1 + 0.1 * st.squash)
            translate(-124, 0)
        }
        let ph = CGFloat(st.phase), run = st.run, walk = st.walk, low = st.low
        let bob: CGFloat = -abs(sin(ph)) * (5 * run + 2 * walk)
        let by: CGFloat = -50 + 16 * low + 3 * run + bob
        let rx: CGFloat = 58 + 6 * run, ry: CGFloat = 21
        let happy = st.face == .happy
        let wag = CGFloat(sin(t * (happy ? 17 : st.face == .smug ? 11 : 4))) * (st.face == .angry ? 3 : happy ? 12 : 9)
        let tail = Sketch.bez(P(-rx + 6, by - 8), P(-rx - 12, by - 18), P(-rx - 22 + wag, by - 36 + 14 * run),
                              P(-rx - 20 + wag * 1.5, by - 54 + 30 * run), 16)
        shape(Sketch.tube(tail, 4.6, 2.4), W(0.95), 1.4)
        dogLeg(-rx * 0.6, .pi, far: true, st: st, by: by)
        dogLeg(rx * 0.58, 0.5, far: true, st: st, by: by)
        let hx: CGFloat = rx + 22, hy: CGFloat = by - 44 + 8 * run
        let neck = [P(rx * 0.6, by - 4), P(hx - 4, hy + 8)]
        shape(Sketch.tube(neck, 14, 11), W(1), 1.5)
        let body: [CGPoint] = Sketch.ell(0, by, rx, ry, 40).map { p in
            p.y > by ? P(p.x, p.y + 6 * max(0, p.x / rx)) : p
        }
        shape(body, W(1), 1.6)
        dogSpots(0, by, rx)
        dogLeg(-rx * 0.52, .pi + 0.5, far: false, st: st, by: by)
        dogLeg(rx * 0.66, 0, far: false, st: st, by: by)
        collar(neck[0], neck[1], 0.62)
        let pivot = P(rx * 0.75, by - 22)
        save()
        translate(pivot.x, pivot.y)
        rotate(-st.head)
        translate(-pivot.x, -pivot.y)
        dogHead(hx, hy, st: st, t: t, ear: -16 * run + 3 * sin(ph) * (run + walk))
        restore()
    }

    private mutating func dogLeg(_ hx: CGFloat, _ off: CGFloat, far: Bool, st: ToonWorld.DogPose, by: CGFloat) {
        let g = CGFloat(st.phase) + off
        let stride: CGFloat = 18 * st.run + 9 * st.walk
        let lift: CGFloat = max(0, cos(g)) * (10 * st.run + 5 * st.walk)
        let fx: CGFloat = hx + sin(g) * stride, fy: CGFloat = -lift
        let hip = P(hx, by + 8)
        let bend: CGFloat = (hx > 0 ? -5 : 5) * (1 + 2 * st.low)
        let knee = P((hip.x + fx) / 2 + bend, (hip.y + fy) / 2)
        let c = far ? W(0.55) : W(1)
        shape(Sketch.tube([hip, knee, P(fx, fy - 4)], 8, 6), c, 1.5)
        shape(Sketch.ell(fx + 4, fy - 4.5, 10.5, 5, 16), c, 1.4)
        line([P(fx + 8, fy - 8), P(fx + 8, fy - 2.5)], I(far ? 0.35 : 0.6), 1)
    }

    private mutating func dogSpots(_ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat) {
        let spots: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [(-0.38, -6, 13, 9), (0.22, 5, 9, 7), (-0.75, 7, 7, 5)]
        for (fx, dy, w, h) in spots {
            let x = cx + fx * rx, y = cy + dy
            let blob = [P(x - w, y), P(x - w * 0.4, y - h), P(x + w * 0.6, y - h * 0.8), P(x + w, y + h * 0.1),
                        P(x + w * 0.3, y + h), P(x - w * 0.6, y + h * 0.8)]
            line(Sketch.chaikin(blob, 2), I(0.7), 1.2, closed: true)
        }
    }

    /// A band round the neck from a to b, at share k of the way, with a round tag hanging from it.
    private mutating func collar(_ a: CGPoint, _ b: CGPoint, _ k: CGFloat) {
        let dx = b.x - a.x, dy = b.y - a.y, l = max(0.001, hypot(dx, dy))
        let ux = dx / l, uy = dy / l, nx = -uy, ny = ux
        let c = P(a.x + dx * k, a.y + dy * k), half: CGFloat = 13
        for o: CGFloat in [-2.6, 2.6] {
            line([P(c.x + ux * o - nx * half, c.y + uy * o - ny * half), P(c.x + ux * o + nx * half, c.y + uy * o + ny * half)], I(0.95), 1.8)
        }
        // The tag hangs at the throat, the side of the neck facing forward and down.
        let throat = nx * 1 + ny * 1 > 0 ? P(c.x + nx * half, c.y + ny * half) : P(c.x - nx * half, c.y - ny * half)
        line([throat, P(throat.x, throat.y + 4)], W(0.8), 1)
        shape(Sketch.ell(throat.x, throat.y + 8.5, 4.6, 4.6, 14), W(1), 1.2)
        dot(throat.x, throat.y + 8.5, 1.4, I(1))
    }

    /// The hound's head centred on (hx, hy), facing +x: a long muzzle with jowls, a patch round the
    /// eye and one long ear that swings by `ear` units.
    mutating func dogHead(_ hx: CGFloat, _ hy: CGFloat, st: ToonWorld.DogPose, t: Double, ear: CGFloat) {
        shape(Sketch.ell(hx, hy, 21, 19, 32), W(1), 1.6)
        let open = st.inhale
        let muzzle = Sketch.chaikin([P(hx + 4, hy - 10), P(hx + 30, hy - 11), P(hx + 42, hy - 7), P(hx + 46, hy + 2),
                                     P(hx + 41, hy + 10), P(hx + 33, hy + 12 + 3 * open), P(hx + 27, hy + 19 + 4 * open),
                                     P(hx + 16, hy + 18 + 3 * open), P(hx + 8, hy + 12), P(hx + 2, hy + 3)], 2)
        shape(muzzle, W(1), 1.6)
        line(Sketch.chaikin([P(hx + 1, hy - 12), P(hx + 12, hy - 17), P(hx + 22, hy - 11), P(hx + 20, hy + 1),
                             P(hx + 9, hy + 3), P(hx + 1, hy - 3)], 2), I(0.55), 1.1, closed: true)
        let tw: CGFloat = st.twitch > 0 ? CGFloat(sin(t * 34)) * 1.4 * st.twitch : 0
        shape(Sketch.ell(hx + 44 + tw, hy - 6, 6.5, 5, 16), W(1), 1.4)
        dot(hx + 45.5 + tw, hy - 7.5, 1.8, I(1))
        switch st.face {
        case .angry:
            line(Sketch.bez(P(hx + 44, hy + 3), P(hx + 38, hy + 6), P(hx + 28, hy + 5), P(hx + 20, hy + 3), 8), W(1), 1.2)
            line((0...6).map { i in P(hx + 22 + CGFloat(i) * 3.4, hy + (i % 2 == 0 ? 6 : 10)) }, W(1), 1.1)
        case .smug:
            line(Sketch.bez(P(hx + 43, hy + 6), P(hx + 36, hy + 10), P(hx + 26, hy + 9), P(hx + 18, hy + 2), 8), W(0.95), 1.2)
        case .squint:
            shape(Sketch.ell(hx + 34, hy + 9, 2 + 5 * open, 1.5 + 4 * open, 14), W(1), 1.2)
        case .happy:
            let tongue = Sketch.chaikin([P(hx + 30, hy + 12), P(hx + 33, hy + 22), P(hx + 28, hy + 27), P(hx + 23, hy + 22), P(hx + 25, hy + 12)], 2)
            shape(tongue, W(1), 1.2)
            line([P(hx + 28, hy + 14), P(hx + 28, hy + 22)], I(0.8), 1)
            line(Sketch.bez(P(hx + 44, hy + 4), P(hx + 38, hy + 12), P(hx + 26, hy + 12), P(hx + 18, hy + 3), 8), W(1), 1.2)
        case .dizzy:
            line((0...7).map { i in P(hx + 20 + CGFloat(i) * 3.2, hy + 7 + (i % 2 == 0 ? 0 : 2.5)) }, W(1), 1.1)
        default:
            line(Sketch.bez(P(hx + 43, hy + 6), P(hx + 37, hy + 9), P(hx + 28, hy + 9), P(hx + 20, hy + 6), 8), W(0.9), 1.1)
        }
        dogEye(hx + 12, hy - 6, st.face)
        let sw = ear
        let flap = Sketch.chaikin([P(hx - 13, hy - 13), P(hx - 2, hy - 20), P(hx + 6, hy - 10), P(hx + 4 + sw * 0.4, hy + 8),
                                   P(hx + 1 + sw, hy + 26), P(hx - 8 + sw, hy + 31), P(hx - 15 + sw * 0.8, hy + 22),
                                   P(hx - 17 + sw * 0.3, hy + 2)], 2)
        shape(flap, W(1), 1.5)
        line(Sketch.bez(P(hx - 6, hy - 10), P(hx - 3 + sw * 0.3, hy + 4), P(hx - 4 + sw * 0.7, hy + 16), P(hx - 7 + sw, hy + 24), 10), I(0.6), 1.1)
        if st.cap {
            save()
            translate(hx - 1, hy + 3)
            rotate(-0.3)
            scale(0.88, 0.88)
            capShape()
            restore()
        }
    }

    private mutating func dogEye(_ ex: CGFloat, _ ey: CGFloat, _ face: ToonWorld.DogFace) {
        let bag = Sketch.ell(ex, ey + 4.5, 5, 2.4, 8, 0.4, .pi - 0.4)
        switch face {
        case .sleep, .sniff:
            line(Sketch.ell(ex, ey - 1, 5, 3.4, 10, 0.25, .pi - 0.25), W(1), 1.4)
            line(bag, I(0.55), 1)
            if face == .sniff { line([P(ex - 6, ey - 9), P(ex + 6, ey - 11)], W(1), 1.4) }
        case .squint:
            line([P(ex - 4, ey - 4), P(ex + 3, ey - 1), P(ex - 4, ey + 2)], W(1), 1.5)
        case .smug:
            lidEye(ex, ey, 5, 6, 2, look: CGVector(dx: 1, dy: 0.5), ly: ey - 0.5, slope: 0.1)
            line(bag, I(0.55), 1)
        case .angry:
            shape(Sketch.ell(ex, ey, 5, 6, 16), W(1), 1.3)
            dot(ex + 1.5, ey + 0.5, 2.3, W(1))
            line([P(ex - 7, ey - 11), P(ex + 7, ey - 6)], W(1), 2.4)
        case .alert:
            shape(Sketch.ell(ex, ey, 5.4, 6.6, 16), W(1), 1.3)
            dot(ex + 1.5, ey, 2.4, W(1))
            line(Sketch.ell(ex, ey - 11, 6, 3, 10, .pi + 0.2, 2 * .pi - 0.2), W(1), 1.4)
        case .puzzled:
            shape(Sketch.ell(ex, ey, 5, 6, 16), W(1), 1.3)
            dot(ex + 1, ey - 1, 2.2, W(1))
            line(Sketch.ell(ex, ey - 12, 6, 3.5, 10, .pi + 0.2, 2 * .pi - 0.2), W(1), 1.5)
        case .happy:
            line(Sketch.ell(ex, ey + 1, 5.5, 4.5, 12, .pi + 0.2, 2 * .pi - 0.2), W(1), 1.6)
            line(bag, I(0.55), 1)
        case .dizzy:
            let spiral: [CGPoint] = (0...20).map { i in
                let g = CGFloat(i) / 20 * .pi * 4
                let r: CGFloat = 5.5 * CGFloat(i) / 20
                return P(ex + r * cos(g), ey + r * sin(g))
            }
            line(spiral, W(1), 1.1)
        }
    }

    /// The hound asleep on its cushion, which sits on the origin, facing +x with its chin on its paws.
    mutating func dogLying(_ st: ToonWorld.DogPose, t: Double) {
        let br = CGFloat(sin(t * 1.3)) * 1.8
        let wag = st.face == .happy ? CGFloat(sin(t * 16)) * 8 : CGFloat(sin(t * 2)) * 3
        let tail = Sketch.bez(P(-62, -30), P(-90, -30), P(-98, -10 + wag * 0.4), P(-76, -6 + wag), 14)
        shape(Sketch.tube(tail, 4.6, 2.6), W(0.95), 1.4)
        let body: [CGPoint] = Sketch.ell(-6, -37 - br / 2, 66, 18 + br, 40).map { P($0.x, min($0.y, -19)) }
        shape(body, W(1), 1.6)
        dogSpots(-6, -40, 66)
        line(Sketch.ell(-40, -32, 20, 13, 14, -2.8, -0.3), I(0.5), 1)
        shape(Sketch.ell(-12, -23, 11, 4.6, 14), W(1), 1.3)
        shape(Sketch.tube([P(34, -30), P(60, -27), P(80, -27)], 6, 5), W(0.6), 1.3)
        shape(Sketch.ell(88, -27, 9, 4.6, 14), W(0.6), 1.3)
        shape(Sketch.tube([P(30, -26), P(58, -23), P(74, -23)], 6.5, 5.5), W(1), 1.4)
        shape(Sketch.ell(82, -23, 10, 4.8, 14), W(1), 1.3)
        let hx: CGFloat = 66, hy: CGFloat = -50
        collar(P(40, -38), P(hx - 4, hy + 8), 0.45)
        save()
        translate(46, -40)
        rotate(-st.head)
        translate(-46, 40)
        dogHead(hx, hy, st: st, t: t, ear: 4)
        if let k = st.blast {
            let a = 1 - ease(0.5, 1, k)
            let ox = hx + 52, oy = hy - 4
            for i in 0..<7 {
                let g: CGFloat = -0.36 + CGFloat(i) * 0.12
                let r0: CGFloat = 6 + 160 * max(0, k - 0.2), r1: CGFloat = 20 + 240 * k
                line([P(ox + cos(g) * r0, oy + sin(g) * r0), P(ox + cos(g) * r1, oy + sin(g) * r1)], i % 2 == 0 ? W(a) : I(a), 1.5)
            }
            for i in 0..<6 {
                let fi = CGFloat(i)
                dot(ox + (30 + fi * 26) * (0.3 + k), oy + sin(fi * 2.7) * (8 + 30 * k), 1.6, W(a))
            }
        }
        restore()
    }

    /// The fight cloud, centred on the origin: puffs round a blacked-out middle, with legs and
    /// tails flailing out of it and stars flashing inside.
    mutating func brawl(t: Double, grow: CGFloat) {
        guard grow > 0.02 else { return }
        let tt = CGFloat(t)
        let rx: CGFloat = 84 * grow, ry: CGFloat = 52 * grow
        for i in 0..<6 {
            let fi = CGFloat(i)
            let g: CGFloat = fi * 1.05 + 0.4 + 0.55 * sin(tt * (6 + fi) + fi * 1.3)
            let out: CGFloat = 0.5 + 0.5 * sin(tt * (5 + fi * 1.7) + fi * 2.1)
            guard out > 0.2 else { continue }
            let root = P(cos(g) * rx * 0.55, sin(g) * ry * 0.55)
            let reach: CGFloat = 26 + 34 * out
            let tip = P(cos(g) * (rx + reach), sin(g) * (ry + reach))
            switch i % 3 {
            case 0:
                let mid = P((root.x + tip.x) / 2 + sin(tt * 20) * 8, (root.y + tip.y) / 2 + cos(tt * 17) * 8)
                let c = Sketch.bez(root, mid, mid, tip, 14)
                shape(Sketch.tube(c, 6, 4), W(1), 1.5)
                ring(c, 10, 4.8, 1.5)
                ring(c, 12, 4.4, 1.5)
            case 1:
                shape(Sketch.tube([root, tip], 8, 6.5), W(1), 1.5)
                shape(Sketch.ell(tip.x, tip.y, 10, 7, 14), W(1), 1.4)
            default:
                shape(Sketch.tube([root, tip], 5.5, 4.2), W(1), 1.4)
                shape(Sketch.ell(tip.x, tip.y, 7, 5, 14), W(1), 1.3)
            }
        }
        let n = 11
        for i in 0..<n {
            let fi = CGFloat(i)
            let g: CGFloat = fi / CGFloat(n) * 2 * .pi + 0.15 * sin(tt * 4 + fi)
            let r: CGFloat = (21 + 6 * sin(tt * 13 + fi * 2.1)) * grow
            shape(Sketch.ell(cos(g) * rx, sin(g) * ry, r, r * 0.9, 18), W(1), 1.5)
        }
        hide(Sketch.ell(0, 0, rx + 2, ry + 2, 32))
        for i in 0..<4 {
            let fi = CGFloat(i)
            let on = sin(tt * 9 + fi * 2.4)
            guard on > 0 else { continue }
            let sx = sin(tt * 3.1 + fi * 1.9) * rx * 0.55, sy = cos(tt * 2.7 + fi * 2.6) * ry * 0.5
            shape(Sketch.star(sx, sy, 6 + 5 * on), i % 2 == 0 ? W(1) : I(1), 1.2)
        }
        for i in 0..<2 {
            let fi = CGFloat(i)
            let cx = (fi - 0.5) * rx * 0.8 + sin(tt * 5 + fi) * 10, cy = cos(tt * 6 + fi * 2) * ry * 0.3
            let spiral: [CGPoint] = (0...18).map { j in
                let g = CGFloat(j) / 18 * .pi * 3 + tt * 8
                let r = 2 + 9 * CGFloat(j) / 18
                return P(cx + r * cos(g), cy + r * sin(g))
            }
            line(spiral, I(0.9), 1.2)
        }
    }
}
