import SwiftUI

/// An original humpback-like whale built in code and drawn as glowing line art from a real 3D mesh:
/// elliptical sections lofted along a bending spine, flukes, a dorsal fin and two pectoral fins.
/// Its side profile follows the generated design the user picked. Every frame the mesh is bent,
/// rotated and projected; parts are drawn back to front, each filled black so it hides what is
/// behind it, then its visible silhouette edges, throat grooves, mouth, eyes and barnacles are stroked.
enum WhaleModel {
    typealias V = SIMD3<Double>

    /// Side profile from the picked art (art pixels): station x, top and bottom of the body, and width / height.
    private static let profile: [(x: Double, top: Double, bottom: Double, ratio: Double)] = [
        (250, 172, 210, 0.55), (330, 150, 220, 0.55), (420, 126, 228, 0.6), (500, 115, 253, 0.7),
        (620, 80, 287, 0.8), (700, 70, 306, 0.85), (780, 64, 317, 0.88), (900, 66, 328, 0.9),
        (1060, 65, 331, 0.92), (1180, 67, 321, 0.95), (1300, 57, 298, 1), (1420, 59, 250, 1.05),
        (1540, 68, 177, 1.1), (1620, 66, 139, 1.1), (1650, 80, 118, 1), (1661, 95, 100, 0.8)
    ]
    /// Points per art pixel: the art runs from the fluke tip at 32 px to the snout at 1661 px.
    private static let unit = Double(WhalePath.length) / 1_629
    /// The fins and flukes below were measured on a 423-point whale.
    private static let size = Double(WhalePath.length) / 423
    private static func modelX(_ px: Double) -> Double { (px - 846.5) * unit }
    private static func modelY(_ py: Double) -> Double { (197 - py) * unit }

    static let ringCount = 72
    static let segments = 28
    private struct Ring { let i: Int; let x, cy, hh, hw: Double }

    private static let rings: [Ring] = {
        func spline(_ values: [Double], _ t: Double) -> Double {  // Catmull-Rom over station index
            let i = min(max(Int(t), 0), values.count - 2), f = t - Double(i)
            let p0 = values[max(i - 1, 0)], p1 = values[i], p2 = values[i + 1], p3 = values[min(i + 2, values.count - 1)]
            return 0.5 * (2 * p1 + (p2 - p0) * f + (2 * p0 - 5 * p1 + 4 * p2 - p3) * f * f + (3 * p1 - p0 - 3 * p2 + p3) * f * f * f)
        }
        let xs = profile.map(\.x), tops = profile.map(\.top), bottoms = profile.map(\.bottom), ratios = profile.map(\.ratio)
        return (0..<ringCount).map { i in
            let t = Double(profile.count - 1) * Double(i) / Double(ringCount - 1)
            let top = spline(tops, t), bottom = spline(bottoms, t)
            let hh = max(0.6, (bottom - top) / 2 * unit)
            return Ring(i: i, x: modelX(spline(xs, t)), cy: modelY((top + bottom) / 2), hh: hh, hw: hh * spline(ratios, t))
        }
    }()

    /// Throat grooves on one side, from just under the mouth line down to the belly (mirrored for the
    /// other side): angle around the body (0 faces the near side, -pi/2 the belly) and art-pixel extent.
    private static let grooves: [(angle: Double, from: Double, to: Double)] = (0..<8).map { j in
        let k = Double(j) / 7
        return (-0.36 - 1.2 * k, 1_150 - 550 * k, 1_630 + 10 * k)
    }
    /// The pectoral fin's outline, from its root, in points (the picked art's flipper, simplified).
    private static let fin: [(Double, Double)] = [
        (10, 0), (3, -9), (-2, -16), (-8, -27), (-12, -34), (-35, -60), (-45, -68), (-55, -73), (-62, -75),
        (-67, -75), (-69, -71), (-68, -66), (-63, -60), (-45, -36), (-37, -24), (-28, -12), (-15, 1), (-6, 5), (2, 5)
    ]
    /// One fluke, in the horizontal plane (x back from the tail root, z out); mirrored for the other.
    private static let fluke: [(Double, Double)] = [
        (-183, 3), (-190, 20), (-200, 38), (-213, 54), (-226, 66), (-233, 64), (-232, 52), (-227, 38),
        (-221, 24), (-216, 11), (-212, 2)
    ]
    private static let dorsal: [(Double, Double)] = [(650, 72), (695, 55), (708, 37), (720, 42), (746, 67)]
    private static let barnacles: [(x: Double, angle: Double)] = [(1_585, 1.42), (1_600, 1.52), (1_616, 1.38), (780, 1.5), (792, 1.62)]

    /// One drawing step, in back-to-front order.
    enum Op {
        case fill(Path)
        case stroke(Path, Color, StrokeStyle)
        case dot(Path, Color)
    }

    /// Draws the whale: a blurred indigo glow pass, then the crisp lines, so black fills never leak glow.
    static func render(_ context: inout GraphicsContext, pose: WhalePath.Pose, glow: Color, project: (V) -> (CGPoint, Double)) {
        let ops = draw(pose: pose, project: project)
        context.drawLayer { bloom in
            bloom.addFilter(.blur(radius: 8))
            for op in ops {
                switch op {
                case let .fill(path): bloom.fill(path, with: .color(.black))
                case let .stroke(path, _, style): bloom.stroke(path, with: .color(glow), style: StrokeStyle(lineWidth: style.lineWidth * 2.4, lineCap: .round))
                case let .dot(path, _): bloom.fill(path, with: .color(glow))
                }
            }
        }
        context.drawLayer { crisp in
            for op in ops {
                switch op {
                case let .fill(path): crisp.fill(path, with: .color(.black))
                case let .stroke(path, color, style): crisp.stroke(path, with: .color(color), style: style)
                case let .dot(path, color): crisp.fill(path, with: .color(color))
                }
            }
        }
    }

    /// The whale as back-to-front drawing steps. `project` maps a world point to its local point and depth.
    static func draw(pose: WhalePath.Pose, project: (V) -> (CGPoint, Double)) -> [Op] {
        var ops: [Op] = []
        let length = Double(WhalePath.length), k = size
        let e = WhalePath.elevation
        func lift(_ x: Double) -> Double {   // the body wave, growing toward the fluke
            let u = 1 - (x / length + 0.5)
            return (2 + 22 * pow(max(u, 0), 1.8)) * k * pose.vigour * sin(pose.stroke - 2 * .pi * u)
        }
        func slope(_ x: Double) -> Double { (lift(x + 1) - lift(x - 1)) / 2 }
        let (cr, sr) = (cos(pose.roll), sin(pose.roll)), (cp, sp) = (cos(pose.pitch), sin(pose.pitch))
        let (cy, sy) = (cos(pose.yaw), sin(pose.yaw))
        func rotate(_ v: V) -> V {
            let a = V(v.x, v.y * cr - v.z * sr, v.y * sr + v.z * cr)        // roll about the long axis
            let b = V(a.x * cp - a.y * sp, a.x * sp + a.y * cp, a.z)        // pitch
            return V(b.x * cy + b.z * sy, b.y, -b.x * sy + b.z * cy)        // heading
        }
        let origin = V(Double(pose.x), Double(pose.y), Double(pose.z))
        func world(_ v: V) -> V { rotate(v) + origin }
        func facing(_ normal: V) -> Double { let n = rotate(normal); return n.y * sin(e) + n.z * cos(e) }
        func bent(_ v: V) -> V { V(v.x, v.y + lift(v.x), v.z) }
        // The body wave's lift and tilt at each ring, worked out once per frame, not once per point.
        let bends = rings.map { r -> (lift: Double, sin: Double, cos: Double) in
            let a = atan(slope(r.x))
            return (lift(r.x), sin(a), cos(a))
        }
        func surface(_ r: Ring, _ angle: Double) -> V {   // a point on a bent section
            let b = bends[r.i], up = r.hh * sin(angle)
            return V(r.x - b.sin * up, r.cy + b.lift + b.cos * up, r.hw * cos(angle))
        }

        let n = ringCount, m = segments
        var points = [CGPoint](repeating: .zero, count: n * m), depths = [Double](repeating: 0, count: n * m)
        for i in 0..<n {
            for j in 0..<m {
                let (p, d) = project(world(surface(rings[i], 2 * .pi * Double(j) / Double(m))))
                points[i * m + j] = p
                depths[i * m + j] = d
            }
        }
        func at(_ i: Int, _ j: Int) -> CGPoint { points[i * m + (j + m) % m] }
        // Local y runs down, so a front face winds clockwise on screen.
        func area(_ q: [CGPoint]) -> CGFloat {
            zip(q, q.dropFirst() + [q[0]]).reduce(0) { $0 + $1.0.x * $1.1.y - $1.1.x * $1.0.y }
        }
        var front = [Bool](repeating: false, count: (n - 1) * m)
        for i in 0..<(n - 1) {
            for j in 0..<m { front[i * m + j] = area([at(i, j), at(i + 1, j), at(i + 1, j + 1), at(i, j + 1)]) < 0 }
        }
        let tailCap = area((0..<m).map { at(0, m - 1 - $0) }) < 0, noseCap = area((0..<m).map { at(n - 1, $0) }) < 0
        func isFront(_ i: Int, _ j: Int) -> Bool {
            if i < 0 { return tailCap }
            if i >= n - 1 { return noseCap }
            return front[i * m + (j + m) % m]
        }

        // Line weights stay a fine glowing line at any size, a touch heavier than at 1x so the big body still reads.
        let lineScale = 1.25
        let outline = StrokeStyle(lineWidth: 1.15 * lineScale, lineCap: .round, lineJoin: .round)
        let white = Color.white.opacity(0.92), indigo = Color(red: 0.486, green: 0.549, blue: 1.0).opacity(0.85)

        // Parts to sort by depth: body chunks, then the plates.
        enum Part { case body(Int, Int), plate([V]) }
        var parts: [(depth: Double, part: Part)] = []
        let chunk = 8
        var i0 = 0
        while i0 < n - 1 {
            let i1 = min(i0 + chunk, n - 1)
            // Split and typed: as one expression, Swift 5.10 times out type-checking it.
            let pairDepths: [Double] = (i0...i1).map { (i: Int) -> Double in depths[i * m] + depths[i * m + m / 2] }
            let depthSum: Double = pairDepths.reduce(0, +)
            let d = depthSum / Double(2 * (i1 - i0 + 1))
            parts.append((d, .body(i0, i1)))
            i0 = i1
        }
        func plateDepth(_ vs: [V]) -> Double { vs.map { project(world($0)).1 }.reduce(0, +) / Double(vs.count) }
        let tail = rings[0]
        for side in [1.0, -1.0] {
            let half = fluke.map { bent(V(tail.x + ($0.0 + 183) * k, tail.cy, $0.1 * side * k)) }
            parts.append((plateDepth(half), .plate(half)))
        }
        let dorsalFin = dorsal.map { bent(V(modelX($0.0), modelY($0.1), 0)) }
        parts.append((plateDepth(dorsalFin), .plate(dorsalFin)))
        let root = rings.min { abs($0.x - modelX(1_147)) < abs($1.x - modelX(1_147)) }!
        let splay = 0.55 + 0.18 * sin(pose.stroke + 0.6)
        for side in [1.0, -1.0] {
            let base = surface(root, -0.17)
            let finPoints = fin.map { p -> V in
                let v = V(base.x + p.0 * k, base.y + p.1 * k * cos(splay), base.z + abs(p.1) * k * sin(splay))
                return V(v.x, v.y, v.z * side)
            }
            parts.append((plateDepth(finPoints), .plate(finPoints)))
        }

        for (_, part) in parts.sorted(by: { $0.depth < $1.depth }) {
            switch part {
            case let .plate(vs):
                let path = Path { p in p.addLines(vs.map { project(world($0)).0 }); p.closeSubpath() }
                ops.append(.fill(path))
                ops.append(.stroke(path, white, outline))

            case let .body(a, b):
                var fill = Path(), edges = Path(), detail = Path(), lines = Path()
                for i in a..<b {
                    for j in 0..<m where isFront(i, j) {
                        fill.addLines([at(i, j), at(i + 1, j), at(i + 1, j + 1), at(i, j + 1)])
                        fill.closeSubpath()
                    }
                }
                if a == 0 { fill.addLines((0..<m).map { at(0, $0) }); fill.closeSubpath() }
                if b == n - 1 { fill.addLines((0..<m).map { at(n - 1, $0) }); fill.closeSubpath() }
                for i in a...b {
                    for j in 0..<m {
                        // Along the body: the faces either side of this edge face opposite ways.
                        if i < b, isFront(i, j - 1) != isFront(i, j) { edges.move(to: at(i, j)); edges.addLine(to: at(i + 1, j)) }
                        // Around the body, including the open ends.
                        if (i > a || i == 0), isFront(i - 1, j) != isFront(i, j) { edges.move(to: at(i, j)); edges.addLine(to: at(i, j + 1)) }
                    }
                }
                func curve(_ angle: (Ring) -> Double, from: Double, to: Double, into path: inout Path) {
                    var drawing = false
                    for i in a...b where rings[i].x >= modelX(from) && rings[i].x <= modelX(to) {
                        let r = rings[i], t = angle(r)
                        let visible = facing(V(0, sin(t), cos(t) * r.hh / max(r.hw, 0.1))) > 0.08
                        let p = project(world(surface(r, t))).0
                        if visible { drawing ? path.addLine(to: p) : path.move(to: p) }
                        drawing = visible
                    }
                }
                for g in grooves { curve({ _ in g.angle }, from: g.from, to: g.to, into: &detail) }
                for g in grooves { curve({ _ in .pi - g.angle }, from: g.from, to: g.to, into: &detail) }
                for side in [0.0, .pi] {  // the mouth line, rising toward the snout on each side
                    curve({ r in
                        let k = (r.x - modelX(1_185)) / (modelX(1_655) - modelX(1_185))
                        let t = -0.14 + 0.45 * min(max(k, 0), 1)
                        return side == 0 ? t : .pi - t
                    }, from: 1_185, to: 1_655, into: &lines)
                }
                ops.append(.fill(fill))
                ops.append(.stroke(detail, indigo, StrokeStyle(lineWidth: 0.75 * lineScale, lineCap: .round)))
                ops.append(.stroke(lines, .white.opacity(0.55), StrokeStyle(lineWidth: 0.8 * lineScale, lineCap: .round)))
                ops.append(.stroke(edges, white, outline))
                // Eyes and barnacles, where that side faces the viewer.
                let eye = rings.min { abs($0.x - modelX(1_300)) < abs($1.x - modelX(1_300)) }!
                if eye.x >= rings[a].x, eye.x < rings[b].x {
                    for t in [0.24, .pi - 0.24] where facing(V(0, sin(t), cos(t))) > 0.15 {
                        let c = project(world(surface(eye, t))).0, r = 1.7 * k
                        ops.append(.stroke(Path(ellipseIn: CGRect(x: c.x - r * 1.5, y: c.y - r, width: r * 3, height: r * 2)), white, StrokeStyle(lineWidth: 0.8)))
                        ops.append(.dot(Path(ellipseIn: CGRect(x: c.x - r * 0.5, y: c.y - r * 0.5, width: r, height: r)), white))
                    }
                }
                for spot in barnacles {
                    let r = rings.min { abs($0.x - modelX(spot.x)) < abs($1.x - modelX(spot.x)) }!
                    guard r.x >= rings[a].x, r.x < rings[b].x, facing(V(0, sin(spot.angle), cos(spot.angle))) > 0.1 else { continue }
                    let c = project(world(surface(r, spot.angle))).0
                    ops.append(.dot(Path(ellipseIn: CGRect(x: c.x - 1.1 * k, y: c.y - 1.1 * k, width: 2.2 * k, height: 2.2 * k)), white))
                }
            }
        }
        return ops
    }
}

extension WhalePath {
    /// The whale's drawn outline on screen for a pose, in global coordinates (y up), without its glow.
    public static func screenBounds(_ pose: Pose) -> CGRect {
        let e = elevation
        var minX = CGFloat.infinity, maxX = -CGFloat.infinity, minY = CGFloat.infinity, maxY = -CGFloat.infinity
        _ = WhaleModel.draw(pose: pose) { w in
            let x = w.x, y = w.y * CGFloat(cos(e)) - w.z * CGFloat(sin(e))
            minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
            return (CGPoint(x: x, y: -y), Double(w.y) * sin(e) + Double(w.z) * cos(e))
        }
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }

    /// Every point of the whale's drawn mesh on screen for a pose, in global coordinates (y up).
    public static func screenPoints(_ pose: Pose) -> [CGPoint] {
        let e = elevation
        var points: [CGPoint] = []
        _ = WhaleModel.draw(pose: pose) { w in
            let y = w.y * CGFloat(cos(e)) - w.z * CGFloat(sin(e))
            points.append(CGPoint(x: w.x, y: y))
            return (CGPoint(x: w.x, y: -y), Double(w.y) * sin(e) + Double(w.z) * cos(e))
        }
        return points
    }
}
