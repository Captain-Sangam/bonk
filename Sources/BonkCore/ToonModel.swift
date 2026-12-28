import CoreGraphics
import Foundation

/// Where everything sits on the cat-and-mouse away-screen, in floor points (y up). One floor runs
/// along the bottom of every display. From the far end of the main display come the dog's cage, the
/// cat's keyboard bed and the cookie jar; the mouse's port is in a side wall at whichever end of the
/// floor is farther from the main display's centre, so with more than one display the chases cross
/// between them.
public struct ToonLayout: Sendable {
    /// The displays as macOS arranges them, main first.
    public let screens: [CGRect]
    /// Where each of `screens` sits along the floor, all standing on y = 0. The floor runs along
    /// each row of side-by-side displays in turn, and rows above and below are joined end to end
    /// like the floors of a house up a staircase, so every display gets its whole width.
    public let frames: [CGRect]
    /// The displays the floor crosses right to left: one joined to the floor at its right-hand
    /// end is walked from there, so it is drawn mirrored.
    public let mirrored: [Bool]
    public let main: CGRect
    /// Sketch units to points. Sizes, distances and speeds in ToonWorld are sketch units times this.
    public let unit: CGFloat
    /// +1 when the port is at the right-hand end of the floor, -1 at the left.
    public let side: CGFloat
    public let floorMinX: CGFloat
    public let floorMaxX: CGFloat
    /// The outer edge of the display the side wall stands against, and the wall's foot.
    public let edgeX: CGFloat
    public let wallX: CGFloat
    public let portX: CGFloat
    /// The middle of the cage floor, where the dog lies.
    public let dogX: CGFloat
    /// The cage's end bars, which face the cat's bed.
    public let cageEndX: CGFloat
    public let bedX: CGFloat
    public let jarX: CGFloat
    public let dropX: CGFloat

    /// The cage in the dog's sketch units from dogX: its back post, the free edge of its door, its
    /// end post (which the door hangs from) and its height.
    public static let cageBack: CGFloat = -112
    public static let cageDoor: CGFloat = 100
    public static let cageEnd: CGFloat = 150
    public static let cageTop: CGFloat = 128
    /// The floor's height above each display's bottom edge, as a share of that display's height.
    public static let floorShare: CGFloat = 0.08

    public init(screens: [CGRect]) {
        let physical = screens.isEmpty ? [CGRect(x: 0, y: 0, width: 1_512, height: 982)] : screens
        let unfolded = Self.unfold(physical)
        let all = unfolded.frames
        let main = all[0]
        let u = min(2, max(0.9, main.height / 720))
        let ds = ToonWorld.dogScale * u
        self.screens = physical
        frames = all
        mirrored = unfolded.mirrored
        self.main = main
        unit = u
        floorMinX = all.map(\.minX).min() ?? main.minX
        floorMaxX = all.map(\.maxX).max() ?? main.maxX
        let s: CGFloat = floorMaxX - main.midX >= main.midX - floorMinX ? 1 : -1
        side = s
        edgeX = s > 0 ? floorMaxX : floorMinX
        wallX = edgeX - s * 80 * u
        portX = wallX + s * 38 * u
        let far = s > 0 ? main.minX : main.maxX
        let gap = max(178 * u, 0.15 * main.width)
        var bed = far + s * (max(124 * ds, 0.11 * main.width) + Self.cageEnd * ds + gap)
        // A display past the main one's far edge gets the cage and the cat's bed, so the cage
        // scenes play there and every display has part of the story.
        let beyond = all.dropFirst().compactMap { f -> (inner: CGFloat, outer: CGFloat)? in
            let inner = s > 0 ? min(f.maxX, main.minX) : max(f.minX, main.maxX)
            let outer = s > 0 ? f.minX : f.maxX
            return (inner - outer) * s > 0 ? (inner, outer) : nil
        }.max { $0.inner * s < $1.inner * s }
        if let beyond {
            // Centred on that display: from the near side of the bed to the cage's back post.
            let width = 76 * u + gap + (Self.cageEnd - Self.cageBack) * ds
            let spot = (beyond.inner + beyond.outer) / 2 + s * (width / 2 - 76 * u)
            let back = spot - s * (gap + (Self.cageEnd - Self.cageBack) * ds)
            let host = Self.host(spot + s * 76 * u, main: main, frames: all)
            if (beyond.inner - beyond.outer) * s >= width + 80 * u, host != nil, host != main,
               Self.host(back, main: main, frames: all) == host {
                bed = spot
            }
        }
        bedX = bed
        cageEndX = bed - s * gap
        dogX = cageEndX - s * Self.cageEnd * ds
        jarX = main.midX + s * 0.235 * main.width
        dropX = jarX + s * min(0.7 * abs(wallX - jarX), 150 * u)
    }

    /// Lays the displays end to end along the floor. Displays that share at least half the
    /// shorter one's height form a row; the main display's row is walked left to right. Every
    /// other display joins at the end of that row on its side of the row's middle, as if up or
    /// down a staircase there. Going out from that end, row by row (nearest first), each row's
    /// share is entered at whichever of its ends is nearer to where the last one left off.
    private static func unfold(_ screens: [CGRect]) -> (frames: [CGRect], mirrored: [Bool]) {
        var rows: [[Int]] = []
        for i in screens.indices.sorted(by: { screens[$0].minY < screens[$1].minY }) {
            let a = screens[i]
            let shared = rows.firstIndex { row in
                row.contains { j in
                    let b = screens[j]
                    return min(a.maxY, b.maxY) - max(a.minY, b.minY) >= 0.5 * min(a.height, b.height)
                }
            }
            if let shared { rows[shared].append(i) } else { rows.append([i]) }
        }
        let low = { (row: [Int]) -> CGFloat in row.map { screens[$0].minY }.min()! }
        rows.sort { low($0) < low($1) }
        let m = rows.firstIndex { $0.contains(0) }!
        let homeLeft = rows[m].map { screens[$0].minX }.min()!, homeRight = rows[m].map { screens[$0].maxX }.max()!
        let middle = (homeLeft + homeRight) / 2
        let others = rows.indices.filter { $0 != m }.sorted { abs($0 - m) < abs($1 - m) }

        // One side's displays, outward from the main row, each with whether it is walked
        // outward from its left end.
        let chain = { (right: Bool) -> [(Int, Bool)] in
            var at = right ? homeRight : homeLeft
            var out: [(Int, Bool)] = []
            for r in others {
                let part = rows[r].filter { (screens[$0].midX >= middle) == right }
                guard !part.isEmpty else { continue }
                let l = part.map { screens[$0].minX }.min()!, rr = part.map { screens[$0].maxX }.max()!
                let fromLeft = abs(l - at) <= abs(rr - at)
                out += part.sorted { (screens[$0].minX < screens[$1].minX) == fromLeft }.map { ($0, fromLeft) }
                at = fromLeft ? rr : l
            }
            return out
        }
        // Along the floor the left side is walked inward, so a display walked outward from its
        // left end there is crossed right to left; on the right side it is the other way round.
        var order = chain(false).reversed().map { ($0.0, $0.1) }
        order += rows[m].sorted { screens[$0].minX < screens[$1].minX }.map { ($0, false) }
        order += chain(true).map { ($0.0, !$0.1) }

        var frames = screens, mirrored = [Bool](repeating: false, count: screens.count)
        var x: CGFloat = 0
        for (i, flip) in order {
            frames[i] = CGRect(x: x, y: 0, width: screens[i].width, height: screens[i].height)
            mirrored[i] = flip
            x += screens[i].width
        }
        return (frames, mirrored)
    }

    /// The display that carries the floor at x: the main display where it reaches, otherwise the
    /// lowest one there. Nil in a gap between displays.
    public func host(_ x: CGFloat) -> CGRect? { Self.host(x, main: main, frames: frames) }

    private static func host(_ x: CGFloat, main: CGRect, frames: [CGRect]) -> CGRect? {
        if x >= main.minX && x <= main.maxX { return main }
        return frames.filter { x >= $0.minX && x <= $0.maxX }.min { $0.minY < $1.minY }
    }

    public func floorLine(_ frame: CGRect) -> CGFloat { frame.minY + Self.floorShare * frame.height }

    /// Where something standing at x has its feet. Past the wall's foot the floor turns towards the
    /// viewer along the side wall, which is where the port is.
    public func floorY(_ x: CGFloat) -> CGFloat? {
        guard let frame = host(x) else { return nil }
        let past = (x - wallX) * side
        return floorLine(frame) - (past > 0 ? past * 0.5 : 0)
    }
}

/// What the displays draw at one moment.
public struct ToonFrame: Sendable {
    public let t: Double
    public let cat: ToonWorld.CatPose
    /// Nil while the mouse is at home in its port.
    public let mouse: ToonWorld.MousePose?
    public let dog: ToonWorld.DogPose
    public let cookies: Int
    public let drops: [ToonWorld.Drop]
    public let bursts: [ToonWorld.Burst]
    /// Nil while the cat has the ball in its mouth.
    public let ball: ToonWorld.Ball?
    /// The cage door, 0 shut to 1 swung open, and its bolt, 0 shot to 1 drawn back.
    public let gate: CGFloat
    public let bolt: CGFloat
    /// The cage rattling after the dog hits its bars, in the dog's sketch units.
    public let cageShake: CGFloat
    public let brawl: ToonWorld.Brawl?
    /// How far the jar rocks after something hits it, in radians.
    public let jarTilt: CGFloat
    /// The cat's cap on its way from the dog's head back to the cat's, 0 to 1.
    public let capFlight: CGFloat?
    /// Cookies lying on the floor, by x.
    public let loose: [CGFloat]
}

/// A piecewise-linear path along the floor over a scene's clock.
struct Track {
    private(set) var ts: [Double]
    private(set) var xs: [CGFloat]

    init(_ x: CGFloat, at t: Double = 0) {
        ts = [t]
        xs = [x]
    }

    var first: CGFloat { xs[0] }
    var last: CGFloat { xs[xs.count - 1] }
    var end: Double { ts[ts.count - 1] }

    mutating func wait(until t: Double) {
        guard t > end else { return }
        ts.append(t)
        xs.append(last)
    }

    /// Moves on to x, arriving `d` seconds after the path's current end; returns the arrival time.
    @discardableResult
    mutating func go(_ x: CGFloat, in d: Double) -> Double {
        ts.append(end + max(0.0001, d))
        xs.append(x)
        return end
    }

    /// Moves on to x at `speed` points a second, taking between `lo` and `hi` seconds.
    @discardableResult
    mutating func go(_ x: CGFloat, speed: CGFloat, lo: Double = 0, hi: Double = .infinity) -> Double {
        let d = Double(abs(x - last) / speed)
        return go(x, in: min(hi, max(lo, d)))
    }

    func x(_ t: Double) -> CGFloat {
        if t <= ts[0] { return xs[0] }
        for i in 1..<ts.count where t < ts[i] {
            let k = CGFloat((t - ts[i - 1]) / (ts[i] - ts[i - 1]))
            return xs[i - 1] + (xs[i] - xs[i - 1]) * k
        }
        return last
    }

    func v(_ t: Double) -> CGFloat {
        for i in 1..<ts.count where t >= ts[i - 1] && t < ts[i] {
            return (xs[i] - xs[i - 1]) / CGFloat(ts[i] - ts[i - 1])
        }
        return 0
    }
}

/// The ball's path over a scene's clock: rolls along the floor and hops through the air. A point's
/// x is global and its y is the height of the ball's underside above the floor.
struct Flight {
    struct Leg {
        let t0: Double, t1: Double
        let a: CGPoint, b: CGPoint
        let h: CGFloat
        let roll: Bool
    }

    private(set) var legs: [Leg] = []
    let start: CGPoint

    init(_ p: CGPoint) { start = p }

    var last: CGPoint { legs.last?.b ?? start }

    mutating func hop(to p: CGPoint, at t0: Double, in d: Double, height h: CGFloat) {
        legs.append(Leg(t0: t0, t1: t0 + d, a: last, b: p, h: h, roll: false))
    }

    mutating func roll(to x: CGFloat, at t0: Double, in d: Double) {
        legs.append(Leg(t0: t0, t1: t0 + d, a: last, b: CGPoint(x: x, y: 0), h: 0, roll: true))
    }

    func at(_ t: Double) -> CGPoint {
        var p = start
        for leg in legs {
            if t < leg.t0 { return p }
            if t < leg.t1 {
                let k = CGFloat((t - leg.t0) / (leg.t1 - leg.t0))
                // A roll slows as it goes; a hop crosses at an even pace under its arc.
                let along: CGFloat = leg.roll ? 1 - (1 - k) * (1 - k) : k
                let x = leg.a.x + (leg.b.x - leg.a.x) * along
                let y = leg.a.y + (leg.b.y - leg.a.y) * k + leg.h * 4 * k * (1 - k)
                return CGPoint(x: x, y: y)
            }
            p = leg.b
        }
        return p
    }
}

private func sm(_ a: Double, _ b: Double, _ x: Double) -> CGFloat { CGFloat(WhalePath.smooth(a, b, x)) }

/// The height share of a hop that starts at `a` and lasts `d`: 0 outside it, 1 at its top.
private func arc(_ a: Double, _ d: Double, _ x: Double) -> CGFloat {
    guard x > a, x < a + d else { return 0 }
    let k = (x - a) / d
    return CGFloat(4 * k * (1 - k))
}

/// How strongly a "!" or "?" shown at `at` still shows: 1, fading over its last 0.3 s, then nil.
private func flash(_ at: Double, _ x: Double) -> CGFloat? {
    let k = x - at
    guard k >= 0, k < 1.3 else { return nil }
    return 1 - sm(1.0, 1.3, k)
}

/// A jar's rocking `k` seconds after it was knocked.
private func wobble(_ k: Double, _ strength: Double = 1) -> CGFloat {
    guard k >= 0, k < 2.2 else { return 0 }
    return CGFloat(0.22 * strength * exp(-k * 2.2) * sin(k * 13))
}

/// The cat-and-mouse away-screen: a guard cat asleep on a keyboard, a hound in a cage, a mouse that
/// lives in a port in the wall and a jar of cookies. Nothing reacts to input. A short story plays in
/// a loop, one scene after another with a few seconds between them, and the cat and the mouse take
/// turns coming out on top. Every display draws from one world, which steps once per frame time
/// whichever display asks first.
@MainActor
public final class ToonWorld {
    public enum Scene: Equatable, Sendable {
        /// Everyone asleep.
        case nap
        /// The dog and the mouse play ball through the bars until the ball lands on the cat.
        case fetch
        /// The cat teases the caged dog with the ball and knocks it out with it from across the floor.
        case tease
        /// The mouse lets the dog out, the dog chases the cat into a fight and comes back in its cap.
        case jailbreak
        /// The cat reaches through the bars and takes its cap back off the sleeping dog.
        case capBack
        /// The cat chases the mouse home and hits the wall.
        case splat
        /// The cat baits the floor with a cookie, fakes a nap and pins the mouse by its cable.
        case fakeNap
        /// The mouse tickles the dog's nose and the sneeze rolls the cat into the jar.
        case sneeze
        /// The mouse fetches cookies that came down by parachute.
        case delivery
    }

    /// The story, in the order it loops.
    public static let story: [Scene] = [.fetch, .tease, .jailbreak, .capBack, .splat, .fakeNap, .sneeze]
    /// How long everyone sleeps before the first scene.
    public static let opening: Double = 3
    /// The pause after a scene that ends with everyone back in place.
    public static let pause: ClosedRange<Double> = 2...3.5

    public enum Face: Equatable, Sendable { case bored, alert, sly, shock, dizzy, cross, puzzled, sleep, grin, laugh }
    public enum DogFace: Equatable, Sendable { case sleep, alert, angry, smug, sniff, squint, puzzled, happy, dizzy }
    /// Where the mouse is drawn relative to the cage: in front of it, inside it between its bars,
    /// or tucked behind the dog.
    public enum Layer: Equatable, Sendable { case front, cage, behind }

    /// A cookie that comes down by parachute when an agent finishes, or that pops out of the jar.
    public struct Drop: Sendable {
        public let id: Int
        public let x: CGFloat
        public let t0: Double
        /// Where it popped out of the jar; nil for one on a parachute.
        public let from: CGFloat?
        public var taken = false
        public static let fall: Double = 4.3
        public static let pop: Double = 0.9
        public var landsAt: Double { t0 + (from == nil ? Self.fall : Self.pop) }
    }

    public struct Burst: Sendable {
        public enum Kind: Sendable { case bang, crumbs }
        public let t0: Double
        public let at: CGPoint
        public let kind: Kind
    }

    /// The fight cloud the cat and dog disappear into.
    public struct Brawl: Sendable {
        public let x: CGFloat
        public let t0: Double
        public let end: Double
        public static let fade: Double = 0.4
    }

    public struct Ball: Sendable {
        public var x: CGFloat
        /// Height of its underside above the floor, in points.
        public var lift: CGFloat
        /// Turned through this angle by rolling, in radians.
        public var spin: CGFloat
        public var inCage: Bool
    }

    enum Beat { case refill, takeCookie, capToDog, capToCat, collect(Int) }

    struct Cast {
        var cat: CatPose
        var mouse: MousePose?
        var dog: DogPose
        var ball: Ball?
        var gate: CGFloat = 0
        var bolt: CGFloat = 0
        var shake: CGFloat = 0
        var bursts: [Burst] = []
        var brawl: Brawl?
        var jarTilt: CGFloat = 0
        var capFlight: CGFloat?
        var pops: [Drop] = []
        var loose: [CGFloat] = []
    }

    struct Cue {
        let scene: Scene
        let start: Double
        /// The pause after the scene before the next one starts.
        let gap: Double
        /// For a delivery, the parachuted cookies to fetch.
        let drops: [Int]
    }

    struct Info {
        var length: Double = 0
        var beats: [(Double, Beat)] = []
    }

    public let layout: ToonLayout
    private let seed: UInt64
    private var draws = 0

    public private(set) var t: Double = 0
    public private(set) var cookies = 5
    /// The dog wears the cat's cap from the jailbreak fight until the cat takes it back.
    public private(set) var capOnDog = false
    public private(set) var drops: [Drop] = []
    /// The scenes started so far, oldest first, up to the last 64.
    public private(set) var log: [(scene: Scene, start: Double)] = []
    private var cue: Cue
    private var storyIndex = 0
    private var cast: Cast
    /// How many of the session's finishes have dropped a cookie, or were fetched in the world this
    /// one replaced.
    private var finishesTaken: Int
    private var dropCount = 0
    /// The parachuted cookies the mouse has fetched, counting those from the world this one replaced.
    public private(set) var fetched: Int

    nonisolated public static let catScale: CGFloat = 0.9
    nonisolated public static let mouseScale: CGFloat = 1.1
    nonisolated public static let dogScale: CGFloat = 1.1
    /// The ball's radius in sketch units.
    nonisolated public static let ballRadius: CGFloat = 10

    /// `fetched` is the count from the world this one replaces, so finishes whose cookies the mouse
    /// already fetched drop nothing here.
    public init(layout: ToonLayout, seed: UInt64, fetched: Int = 0) {
        self.layout = layout
        self.seed = seed
        self.fetched = fetched
        finishesTaken = fetched
        cue = Cue(scene: .nap, start: 0, gap: Self.opening, drops: [])
        cast = Cast(cat: CatPose(x: layout.bedX, dir: -layout.side), dog: DogPose(x: layout.dogX, dir: layout.side))
        log = [(.nap, 0)]
        cast = run(cue, 0).cast
    }

    /// Everyone asleep and the mouse at home, for Reduce Motion.
    public static func restingFrame(_ layout: ToonLayout) -> ToonFrame {
        let world = ToonWorld(layout: layout, seed: 0)
        world.advance(to: 0.05)
        return world.frame
    }

    public var scene: Scene { cue.scene }
    public var sceneStart: Double { cue.start }

    private func random(_ range: ClosedRange<Double>) -> Double {
        draws += 1
        return range.lowerBound + (range.upperBound - range.lowerBound) * WhalePath.unit(seed, draws, 300)
    }

    private var u: CGFloat { layout.unit }
    private var side: CGFloat { layout.side }
    private var cs: CGFloat { Self.catScale * layout.unit }
    private var ds: CGFloat { Self.dogScale * layout.unit }
    private var ms: CGFloat { Self.mouseScale * layout.unit }
    /// Where the ball lies in the cage, just ahead of the dog's paws.
    private var ballHome: CGFloat { layout.dogX + side * 104 * ds }
    /// Where the cat stands to tease the dog, its nose a little short of the bars.
    private var teaseX: CGFloat { layout.cageEndX + side * 112 * u }
    /// Where the cat ends up with its nose against the side wall.
    private var cornerX: CGFloat { layout.wallX - side * 82 * u }

    /// `times` are the session times of the latest of `total` finishes, oldest first. Each finish not
    /// yet taken drops a cookie by parachute once the world reaches its time. Finishes are counted
    /// rather than compared by time, since two can share one time.
    public func agentsFinished(_ times: [Double], total: Int) {
        finishesTaken = max(finishesTaken, total - times.count)
        for time in times.suffix(max(0, total - finishesTaken)) {
            if time > t { break }
            finishesTaken += 1
            let x = layout.dropX - side * CGFloat(drops.filter { !$0.taken }.count % 3) * 46 * u
            dropCount += 1
            drops.append(Drop(id: dropCount, x: x, t0: max(time, t), from: nil))
        }
    }

    // MARK: Stepping

    /// Moves the world on to time `now`. Later calls with the same or an earlier time do nothing,
    /// so every display can call this for the frame it draws.
    public func advance(to now: Double) {
        guard now > t else { return }
        while true {
            let info = run(cue, now - cue.start).info
            let from = t - cue.start, to = now - cue.start
            for (at, beat) in info.beats where at > from && at <= to { apply(beat) }
            let end = cue.start + info.length + cue.gap
            if now < end { break }
            t = end
            startNextScene(at: end)
        }
        t = now
        cast = run(cue, now - cue.start).cast
        drops.removeAll { $0.taken && $0.t0 < now - 120 }
    }

    private func apply(_ beat: Beat) {
        switch beat {
        case .refill: cookies = 5
        case .takeCookie: cookies = max(0, cookies - 1)
        case .capToDog: capOnDog = true
        case .capToCat: capOnDog = false
        case .collect(let id):
            if let i = drops.firstIndex(where: { $0.id == id }), !drops[i].taken {
                drops[i].taken = true
                fetched += 1
            }
        }
    }

    private func startNextScene(at time: Double) {
        let previous = cue.scene
        // After the fetch and the tease the mouse is still hiding in the cage, so cookies wait.
        let settled = previous != .fetch && previous != .tease && previous != .delivery
        let waiting = drops.filter { !$0.taken && $0.landsAt <= time }.map(\.id)
        let scene: Scene
        if settled && !waiting.isEmpty {
            scene = .delivery
        } else {
            scene = Self.story[storyIndex % Self.story.count]
            storyIndex += 1
        }
        let gap: Double
        switch scene {
        case .fetch: gap = 0.4
        case .tease: gap = 1.2
        case .delivery: gap = 1.5
        default: gap = random(Self.pause)
        }
        cue = Cue(scene: scene, start: time, gap: gap, drops: scene == .delivery ? waiting : [])
        log.append((scene, time))
        if log.count > 64 { log.removeFirst(log.count - 64) }
    }

    private func run(_ cue: Cue, _ tau: Double) -> (cast: Cast, info: Info) {
        var c = restCast()
        let info: Info
        switch cue.scene {
        case .nap: info = Info()
        case .fetch: info = fetch(tau, &c, cue.start)
        case .tease: info = tease(tau, &c, cue.start)
        case .jailbreak: info = jailbreak(tau, &c, cue.start)
        case .capBack: info = capBack(tau, &c)
        case .splat: info = splat(tau, &c, cue.start)
        case .fakeNap: info = fakeNap(tau, &c, cue.start)
        case .sneeze: info = sneeze(tau, &c, cue.start)
        case .delivery: info = delivery(tau, &c, cue.drops)
        }
        return (c, info)
    }

    // MARK: Poses

    public struct CatPose: Sendable {
        public var x: CGFloat
        public var dir: CGFloat
        /// Height above the floor, in points.
        public var lift: CGFloat = 0
        public var run: CGFloat = 0
        public var sneak: CGFloat = 0
        public var phase: Double = 0
        public var crouch: CGFloat = 0
        public var lean: CGFloat = 0
        public var squash: CGFloat = 0
        /// Flattened on the floor after the fight, 0 to 1.
        public var pancake: CGFloat = 0
        public var face: Face = .alert
        public var look = CGVector(dx: 1, dy: 0.1)
        /// Curled up asleep: on the keyboard, or on the floor at x facing dir when onFloor is set.
        public var asleep = false
        public var onFloor = false
        /// One eye opening under the cap, 0 to 1.
        public var peek: CGFloat = 0
        /// Squashes the curled cat as it settles down, 1 to 0.
        public var flop: CGFloat = 0
        public var mark: Character?
        public var markFade: CGFloat = 0
        public var dizzy = false
        public var speedLines = false
        public var cap = true
        /// The bump the ball left, 0 to 1, which lifts the cap.
        public var lump: CGFloat = 0
        /// The cap jumping off the head when the ball lands on it.
        public var capPop: CGFloat = 0
        /// Turned through this angle while rolling as a ball; nil when not rolling.
        public var roll: CGFloat?
        /// Out of sight inside the fight cloud.
        public var hidden = false
        /// Where the near front paw reaches, in the cat's sketch units from its feet; nil when it walks.
        public var paw: CGPoint?
        public var ball = false
        public var cookie = false
        public var munch: Double = 0
    }

    public struct MousePose: Sendable {
        public var x: CGFloat
        public var dir: CGFloat
        public var run: CGFloat = 0
        public var tip: CGFloat = 0
        public var phase: Double = 0
        public var alarm: CGFloat = 0
        public var scared = false
        public var carry = false
        public var nibble: Double = 0
        public var alpha: CGFloat = 1
        public var speedLines = false
        /// Its cable tail raised to tickle the dog's nose, 0 to 1.
        public var tickle: CGFloat = 0
        /// Height above the floor, in points.
        public var lift: CGFloat = 0
        /// Leaning back to pull the cage bolt (positive) or forward to push it (negative).
        public var tug: CGFloat = 0
        /// The plug pinned to the floor this far behind its feet, in its sketch units, pulling the cable straight.
        public var pin: CGFloat?
        public var layer: Layer = .front
    }

    public struct DogPose: Sendable {
        public var x: CGFloat
        public var dir: CGFloat
        /// Lying on its cushion.
        public var lying = true
        /// Still low from getting up, 1 to 0.
        public var low: CGFloat = 0
        public var run: CGFloat = 0
        public var walk: CGFloat = 0
        public var phase: Double = 0
        public var face: DogFace = .sleep
        /// Head tipped nose-up (positive) or nose-down (negative), in radians.
        public var head: CGFloat = 0
        /// Thrust forward, in sketch units.
        public var lunge: CGFloat = 0
        /// Squashed against the bars, 0 to 1.
        public var squash: CGFloat = 0
        public var twitch: CGFloat = 0
        /// Through the sneeze's blast, 0 to 1; nil when not sneezing.
        public var blast: CGFloat?
        /// The mouth opening, 0 to 1.
        public var inhale: CGFloat = 0
        public var cap = false
        public var mark: Character?
        public var markFade: CGFloat = 0
        public var zees = false
        public var dizzy = false
        public var speedLines = false
        public var hidden = false
        /// Drawn between the cage's back and front bars.
        public var inCage = true
    }

    public var frame: ToonFrame {
        ToonFrame(t: t, cat: cast.cat, mouse: cast.mouse, dog: cast.dog, cookies: cookies, drops: drops + cast.pops,
                  bursts: cast.bursts, ball: cast.ball, gate: cast.gate, bolt: cast.bolt, cageShake: cast.shake,
                  brawl: cast.brawl, jarTilt: cast.jarTilt, capFlight: cast.capFlight, loose: cast.loose)
    }

    private func restCast() -> Cast {
        var cat = CatPose(x: layout.bedX, dir: -side)
        cat.asleep = true
        cat.face = .sleep
        cat.cap = !capOnDog
        var dog = DogPose(x: layout.dogX, dir: side)
        dog.zees = true
        dog.cap = capOnDog
        return Cast(cat: cat, mouse: nil, dog: dog, ball: Ball(x: ballHome, lift: 0, spin: 0, inCage: true))
    }

    private func ball(_ p: CGPoint) -> Ball {
        let r = Self.ballRadius * u
        let inside = (p.x - layout.dogX) * side < ToonLayout.cageEnd * ds
        return Ball(x: p.x, lift: p.y, spin: (p.x - ballHome) / r, inCage: inside)
    }

    private func burst(_ c: inout Cast, _ at: Double, _ tau: Double, _ start: Double, _ p: CGPoint,
                       _ kind: Burst.Kind = .bang) {
        guard tau >= at, tau < at + 0.8 else { return }
        c.bursts.append(Burst(t0: start + at, at: p, kind: kind))
    }

    private func floor(_ x: CGFloat) -> CGFloat { layout.floorY(x) ?? layout.floorLine(layout.main) }

    enum Gait { case run, walk, sneak }

    private func cat(on track: Track, _ tau: Double, dir: CGFloat, _ gait: Gait, cap: Bool) -> CatPose {
        var c = CatPose(x: track.x(tau), dir: dir)
        c.cap = cap
        let v = abs(track.v(tau))
        c.phase = Double((c.x - track.first) * dir / (16 * u))
        switch gait {
        case .run:
            c.run = min(1, v / (420 * u))
            c.speedLines = v > 320 * u
        case .walk:
            // A walk that has to cover a long floor in time lengthens into a trot.
            c.run = v > 0 ? min(1, max(0.3, v / (720 * u))) : 0
        case .sneak:
            c.sneak = 1
        }
        return c
    }

    private func curled(since a: Double, _ tau: Double, cap: Bool) -> CatPose {
        var c = CatPose(x: layout.bedX, dir: -side)
        c.asleep = true
        c.face = .sleep
        c.cap = cap
        c.flop = 1 - sm(a, a + 0.6, tau)
        return c
    }

    private func dog(on track: Track, _ tau: Double, dir: CGFloat, cap: Bool) -> DogPose {
        var d = DogPose(x: track.x(tau), dir: dir)
        d.lying = false
        d.cap = cap
        let v = abs(track.v(tau))
        d.phase = Double((d.x - track.first) * dir / (20 * u))
        d.run = min(1, v / (300 * u))
        d.walk = v > 0 && d.run < 0.6 ? 1 : 0
        d.speedLines = v > 320 * u
        d.inCage = (d.x - layout.dogX) * side < (ToonLayout.cageEnd + 30) * ds
        return d
    }

    private func mouse(on track: Track, _ tau: Double, dir: CGFloat, tiptoe: Bool = false) -> MousePose {
        var m = MousePose(x: track.x(tau), dir: dir)
        let v = abs(track.v(tau))
        m.phase = Double((m.x - track.first) * dir / (9 * u))
        if v > 0 {
            if tiptoe { m.tip = 1 } else { m.run = 1 }
        }
        m.speedLines = v > 600 * u
        m.alpha = min(1, max(0, (layout.portX - m.x) * side / (22 * u)))
        m.layer = layer(m.x)
        if m.layer == .behind {
            m.alpha = min(m.alpha, sm(40, 95, Double((m.x - layout.dogX) * side / ds)))
        }
        return m
    }

    /// The mouse's layer by where it stands: in front of the cage outside it, between the bars
    /// inside it, and behind the dog once it reaches the dog's body.
    private func layer(_ x: CGFloat) -> Layer {
        let k = (x - layout.dogX) * side / ds
        if k > ToonLayout.cageEnd { return .front }
        return k > 95 ? .cage : .behind
    }

    private func peeking(_ tau: Double, from a: Double, carry: Bool = false) -> MousePose {
        var m = MousePose(x: layout.portX - side * 6 * u, dir: -side)
        m.alpha = sm(a, a + 0.35, tau)
        m.carry = carry
        m.nibble = carry ? tau * 18 : 0
        return m
    }

    private func hidden() -> MousePose {
        var m = MousePose(x: layout.dogX, dir: -side)
        m.alpha = 0
        m.layer = .behind
        return m
    }

    /// The paw's place in the cat's sketch units for a global point (x, height above the floor).
    private func paw(_ c: CatPose, _ x: CGFloat, _ h: CGFloat) -> CGPoint {
        CGPoint(x: (x - c.x) * c.dir / cs, y: -h / cs)
    }

    private static func mix(_ a: CGPoint, _ b: CGPoint, _ k: CGFloat) -> CGPoint {
        CGPoint(x: a.x + (b.x - a.x) * k, y: a.y + (b.y - a.y) * k)
    }

    // MARK: Fetch

    /// The dog wakes up wanting to play and noses the ball out through the bars. The mouse comes out
    /// and they knock it back and forth, until a big flick sends it over the mouse onto the sleeping
    /// cat's head. The mouse bolts into the cage and the cat picks up the ball.
    private func fetch(_ tau: Double, _ c: inout Cast, _ start: Double) -> Info {
        let s = side, E = layout.cageEndX, B = layout.bedX
        let playX = E + s * 72 * u
        let ballOut = E + s * 28 * u, ballBars = E + s * 12 * u
        let ballRest = teaseX - s * 80 * u
        let head = CGPoint(x: B - s * 43 * u, y: 66 * u)

        var out = Track(layout.portX, at: 1.3)
        let arrive = out.go(playX, speed: 560 * u, lo: 0.9, hi: 2.4)
        let n1 = 1.6
        let b1 = max(arrive + 0.45, 2.7)
        let n2 = b1 + 0.9
        let b2 = n2 + 0.9
        let flick = b2 + 1.0
        let land = flick + 0.05 + 0.9
        var dash = Track(playX, at: land + 0.45)
        dash.go(layout.dogX, speed: 640 * u, lo: 0.5, hi: 1.2)
        var walk = Track(B, at: land + 1.6)
        let atBall = walk.go(teaseX, speed: 160 * u, lo: 0.3, hi: 1.2)
        let pick = atBall + 0.45
        let length = pick + 0.6

        var f = Flight(CGPoint(x: ballHome, y: 0))
        f.roll(to: ballOut, at: n1 + 0.15, in: 0.6)
        f.roll(to: ballBars, at: b1 + 0.05, in: 0.4)
        f.roll(to: ballOut, at: n2 + 0.05, in: 0.5)
        f.roll(to: ballBars, at: b2 + 0.05, in: 0.4)
        f.hop(to: head, at: flick + 0.05, in: 0.9, height: 150 * u)
        f.hop(to: CGPoint(x: ballRest, y: 0), at: land, in: 0.55, height: 50 * u)
        f.hop(to: CGPoint(x: ballRest, y: 0), at: land + 0.55, in: 0.25, height: 12 * u)
        c.ball = tau < pick - 0.15 ? ball(f.at(tau)) : nil
        burst(&c, land, tau, start, CGPoint(x: head.x, y: floor(head.x) + head.y + 20 * u))

        // The dog: up and playing, then puzzled when the mouse runs in behind it, then down again.
        var d = c.dog
        if tau >= 0.2 {
            d.zees = false
            d.face = .happy
            d.head = 0.25 * sm(0.2, 0.5, tau)
        }
        if tau >= 0.8 && tau < land + 2.1 {
            d.lying = false
            d.head = 0
            d.low = 1 - sm(0.8, 1.3, tau) + sm(land + 1.7, land + 2.1, tau)
            for n in [n1, n2] {
                d.head -= 0.4 * sm(n - 0.2, n, tau) * (1 - sm(n + 0.15, n + 0.35, tau))
                d.lunge += 20 * sm(n - 0.2, n, tau) * (1 - sm(n + 0.15, n + 0.4, tau))
            }
            d.head -= 0.5 * sm(flick - 0.4, flick - 0.1, tau) * (1 - sm(flick - 0.1, flick, tau))
            d.head += 0.55 * sm(flick - 0.1, flick + 0.05, tau) * (1 - sm(flick + 0.3, flick + 0.7, tau))
            d.lunge += 22 * sm(flick - 0.3, flick, tau) * (1 - sm(flick + 0.2, flick + 0.6, tau))
            if tau >= land + 0.9 { d.face = .puzzled }
        } else if tau >= land + 2.1 {
            d.face = .alert
            d.head = 0.2
        }
        if let a = flash(land + 0.9, tau) {
            d.mark = "?"
            d.markFade = a
        }
        c.dog = d

        // The mouse.
        if tau >= 0.9 && tau < 1.3 {
            c.mouse = peeking(tau, from: 0.9)
        } else if tau >= 1.3 && tau < land + 0.45 {
            var m = mouse(on: out, tau, dir: -s)
            for b in [b1, b2] {
                m.x -= s * 10 * u * arc(b - 0.15, 0.3, tau)
                m.lift += 5 * u * arc(b - 0.15, 0.3, tau)
            }
            // Bouncing on the spot while the ball is with the dog.
            if tau > arrive && tau < flick {
                let k = (tau - arrive).truncatingRemainder(dividingBy: 0.5)
                m.lift += 4 * u * arc(0, 0.5, k)
            }
            if tau >= land + 0.05 { m.alarm = sm(land + 0.05, land + 0.25, tau) }
            c.mouse = m
        } else if tau >= land + 0.45 {
            var m = mouse(on: dash, tau, dir: -s)
            m.scared = true
            c.mouse = m
        }

        // The cat: hit on the head in its sleep, up with a start, then over to the ball.
        var cat = c.cat
        if tau >= land {
            let k = tau - land
            cat.capPop = k < 0.4 ? CGFloat(sin(k / 0.4 * .pi)) : 0
            cat.lump = sm(land, land + 0.25, tau) * (1 - sm(pick - 0.6, pick, tau))
            if tau < land + 0.9 {
                cat.face = .dizzy
                cat.dizzy = k > 0.15
            }
        }
        if tau >= land + 0.9 {
            let lump = cat.lump
            if tau < land + 1.6 {
                cat = CatPose(x: B, dir: -s)
                cat.lift = 15 * u * arc(land + 0.9, 0.35, tau)
                cat.face = tau < land + 1.25 ? .shock : .cross
            } else {
                cat = self.cat(on: walk, tau, dir: -s, .walk, cap: true)
                cat.face = .sly
                cat.crouch = 0.6 * sm(atBall, atBall + 0.2, tau) * (1 - sm(pick, pick + 0.25, tau))
                cat.ball = tau >= pick - 0.15
            }
            cat.lump = lump
        }
        if let a = flash(land + 0.9, tau) {
            cat.mark = "!"
            cat.markFade = a
        }
        c.cat = cat
        return Info(length: length, beats: [(0.1, .refill)])
    }

    // MARK: Tease

    /// The cat drops the ball in front of the bars and plays with it. The dog lunges and hits the
    /// bars; the cat pulls the ball away and laughs. Then it backs off and swats the ball through
    /// the bars from across the floor, and the dog goes down seeing stars.
    private func tease(_ tau: Double, _ c: inout Cast, _ start: Double) -> Info {
        let s = side, E = layout.cageEndX, B = layout.bedX
        let r = Self.ballRadius * u
        let nose = teaseX - s * 78 * u
        let bars = E + s * 12 * u
        let windup = teaseX + s * 60 * u
        let launch = windup - s * 80 * u
        let headX = layout.dogX + s * 90 * ds, headH = 94 * ds - r
        let swat = 7.0, hit = swat + 0.55
        var home = Track(windup, at: 9.4)
        let arrive = home.go(B, speed: 200 * u, lo: 0.25, hi: 2.0)
        let length = arrive + 0.9

        var f = Flight(CGPoint(x: nose, y: 62 * u))
        f.hop(to: CGPoint(x: nose, y: 0), at: 0.3, in: 0.28, height: 0)
        f.hop(to: CGPoint(x: nose, y: 0), at: 0.58, in: 0.3, height: 16 * u)
        f.hop(to: CGPoint(x: nose, y: 0), at: 0.88, in: 0.2, height: 6 * u)
        for i in 0..<4 { f.hop(to: CGPoint(x: nose, y: 0), at: 1.0 + 0.4 * Double(i), in: 0.4, height: 24 * u) }
        f.roll(to: bars, at: 2.6, in: 0.4)
        f.roll(to: nose, at: 3.05, in: 0.4)
        var g = Flight(CGPoint(x: launch, y: 62 * u))
        g.hop(to: CGPoint(x: launch, y: 0), at: 5.9, in: 0.28, height: 0)
        g.hop(to: CGPoint(x: launch, y: 0), at: 6.18, in: 0.22, height: 8 * u)
        g.hop(to: CGPoint(x: headX, y: headH), at: swat + 0.05, in: hit - swat - 0.05, height: 40 * u)
        g.hop(to: CGPoint(x: ballHome, y: 0), at: hit, in: 0.5, height: 20 * u)
        g.hop(to: CGPoint(x: ballHome, y: 0), at: hit + 0.5, in: 0.22, height: 6 * u)
        let inMouth = tau < 0.3 || (tau >= 4.85 && tau < 5.9)
        c.ball = inMouth ? nil : ball(tau < 5.9 ? f.at(tau) : g.at(tau))
        let held = c.ball

        // The cat.
        var cat: CatPose
        if tau < 9.4 {
            var steps = Track(teaseX, at: 5.1)
            steps.go(windup, in: 0.8)
            cat = self.cat(on: steps, tau, dir: -s, tau >= 5.1 && tau < 5.9 ? .sneak : .walk, cap: true)
            cat.face = .sly
            if tau >= 1.0 && tau < 2.6 { cat.face = .grin }
            if (tau >= 3.35 && tau < 4.7) || tau >= hit {
                cat.face = .laugh
                cat.lift = 5 * u * abs(CGFloat(sin(tau * 14)))
                cat.lean = -0.07
            }
            cat.ball = inMouth
            let pick = 0.6 * sm(4.6, 4.85, tau) * (1 - sm(4.9, 5.1, tau))
            let drop = 0.6 * sm(5.9, 6.05, tau) * (1 - sm(6.1, 6.3, tau))
            cat.crouch = pick + drop
            if let b = held, tau >= 0.9 && tau < 3.5 {
                // Patting it, nudging it to the bars from behind and pulling it back.
                let behind: CGFloat = tau >= 2.6 && tau < 3.0 ? r : 0
                cat.paw = paw(cat, b.x + s * behind, b.lift + (behind > 0 ? r : 2 * r))
            }
            if tau >= 6.3 && tau < 7.5 {
                cat.crouch = max(cat.crouch, 0.3)
                let rest = CGPoint(x: 36, y: -6), back = CGPoint(x: 18, y: -72), out = CGPoint(x: 104, y: -34)
                var p = Self.mix(rest, back, sm(6.4, 6.95, tau))
                p = Self.mix(p, out, sm(swat, swat + 0.1, tau))
                p = Self.mix(p, rest, sm(swat + 0.15, 7.5, tau))
                cat.paw = p
            }
        } else if tau < arrive {
            cat = self.cat(on: home, tau, dir: s, .walk, cap: true)
            cat.face = .grin
        } else {
            cat = curled(since: arrive, tau, cap: true)
        }
        c.cat = cat

        // The dog: up at the bars, into them, then down for the count.
        var d = c.dog
        d.zees = false
        d.face = .alert
        d.head = 0.2
        if tau < hit + 0.75 {
            d.lying = false
            d.low = 1 - sm(0, 0.5, tau) + sm(hit + 0.25, hit + 0.75, tau)
            d.face = .angry
            d.head = 0.05
            d.lunge = 12
            if let b = held, tau > 0.9 && tau < 3.0 { d.head = -0.12 + 0.002 * b.lift / u }
            d.lunge += 18 * sm(3.0, 3.2, tau) * (1 - sm(3.3, 3.8, tau))
            d.squash = sm(3.15, 3.2, tau) * (1 - sm(3.25, 3.65, tau))
            if tau >= 3.2 && tau < 3.9 { d.face = .dizzy }
            if tau >= 5.0 && tau < hit {
                d.inhale = 0.8 * abs(CGFloat(sin((tau - 5) * 11))) * (1 - sm(6.6, 6.9, tau))
            }
            if tau >= hit {
                d.face = .dizzy
                d.dizzy = tau > hit + 0.1
                d.head = 0.45 * (1 - sm(hit + 0.1, hit + 0.7, tau))
            }
        } else {
            d.face = tau < length - 1.2 ? .dizzy : .angry
            d.dizzy = tau < length - 1.2
            d.head = 0
        }
        if let a = flash(6.5, tau) {
            d.mark = "!"
            d.markFade = a
        }
        c.dog = d
        let shakeAt = 3.2
        if tau >= shakeAt { c.shake = CGFloat(6 * exp(-(tau - shakeAt) * 5) * sin((tau - shakeAt) * 40)) }
        let fy = floor(E)
        burst(&c, shakeAt, tau, start, CGPoint(x: E, y: fy + 100 * ds))
        burst(&c, hit, tau, start, CGPoint(x: headX, y: fy + 94 * ds))
        c.mouse = hidden()
        return Info(length: length)
    }

    // MARK: Jailbreak

    /// The mouse slips out of the cage and draws its bolt, and the door swings open. The dog chases
    /// the cat to the far wall; out of the fight cloud it walks home wearing the cat's cap while the
    /// cat peels itself off the floor. The mouse shuts the dog back in and goes home.
    private func jailbreak(_ tau: Double, _ c: inout Cast, _ start: Double) -> Info {
        let s = side, B = layout.bedX, C = layout.dogX, d0 = ds
        let knob = C + s * (ToonLayout.cageDoor + 8) * ds
        let atBolt = knob + s * 31 * ms
        let cheerX = C + s * 60 * ds
        var sneak = Track(C, at: 0.2)
        let a = sneak.go(atBolt, speed: 170 * u, lo: 0.6, hi: 1.4)
        let clunk = a + 1.55
        var hopBack = Track(atBolt, at: clunk)
        hopBack.go(cheerX, in: 0.35)
        let flee = clunk + 1.55
        var catRun = Track(B, at: flee)
        let corner = catRun.go(cornerX, speed: 680 * u, lo: 0.6, hi: 2.2)
        let charge = clunk + 1.4
        var dogRun = Track(C, at: charge)
        let bt = dogRun.go(cornerX - s * 120 * u, in: corner + 0.25 - charge)
        let be = bt + 2.4
        var dogBack = Track(cornerX - s * 120 * u, at: be + 0.2)
        let dh = dogBack.go(C, speed: 300 * u, lo: 1.0, hi: 4.0)
        var catBack = Track(cornerX, at: be + 2.6)
        let ch = catBack.go(B, speed: 210 * u, lo: 0.8, hi: 4.0)
        let edge = { (g: CGFloat) -> CGFloat in
            let angle = 160 * CGFloat.pi / 180 * g
            return C + s * (ToonLayout.cageEnd - 50 * cos(angle)) * d0
        }
        var toDoor = Track(cheerX, at: dh + 0.7)
        let m1 = toDoor.go(edge(1) + s * 14 * u, speed: 260 * u, lo: 0.4, hi: 1.2)
        var home = Track(edge(0) + s * 14 * u, at: m1 + 1.6)
        let mh = home.go(layout.portX, speed: 560 * u, lo: 0.6, hi: 2.6)
        let length = max(mh, ch + 0.6) + 0.2

        // The bolt draws back in three tugs, and later the mouse pushes it home.
        let tugs = [a + 0.3, a + 0.75, a + 1.2]
        var bolt: CGFloat = 0
        for k in tugs { bolt += sm(k, k + 0.15, tau) / 3 }
        c.bolt = bolt * (1 - sm(m1 + 1.0, m1 + 1.3, tau))
        c.gate = sm(clunk + 0.15, clunk + 0.75, tau) * (1 - sm(m1 + 0.1, m1 + 0.9, tau))
        burst(&c, clunk, tau, start, CGPoint(x: knob, y: floor(knob) + 18 * ds))

        // The mouse.
        var m: MousePose
        if tau < 0.2 {
            m = hidden()
        } else if tau < a {
            m = mouse(on: sneak, tau, dir: s, tiptoe: true)
            m.layer = (m.x - C) * s / ds > 40 ? .front : .behind
            m.alpha = sm(0.2, 0.6, tau)
        } else if tau < clunk {
            m = MousePose(x: atBolt, dir: -s)
            var pull: CGFloat = 0
            for k in tugs { pull = max(pull, arc(k - 0.1, 0.4, tau)) }
            m.tug = 0.4 + 0.6 * pull
        } else if tau < dh + 0.7 {
            m = mouse(on: hopBack, tau, dir: -s)
            m.lift = 8 * u * arc(clunk, 0.35, tau)
            if tau > clunk + 0.6 && tau < dh {
                m.dir = s
                let k = (tau - clunk - 0.6).truncatingRemainder(dividingBy: 0.38)
                m.lift = 9 * u * arc(0, 0.38, k)
            }
        } else if tau < m1 + 0.1 {
            m = mouse(on: toDoor, tau, dir: s)
        } else if tau < m1 + 1.6 {
            m = MousePose(x: edge(c.gate) + s * 14 * u, dir: -s)
            m.run = tau < m1 + 0.9 ? 1 : 0
            m.phase = tau * 20
            m.tug = -0.5 * arc(m1 + 1.0, 0.35, tau)
        } else {
            m = mouse(on: home, tau, dir: s)
        }
        if tau >= a { m.layer = .front }
        c.mouse = tau < mh ? m : nil

        // The dog.
        let capped = tau >= bt + 1.2
        var d = c.dog
        d.zees = false
        d.face = .angry
        if tau >= 0.5 {
            d.face = .alert
            d.head = 0.2 * sm(0.5, 0.8, tau)
        }
        if tau >= clunk + 0.3 { d.face = .happy }
        if tau >= clunk + 0.4 && tau < charge {
            d.lying = false
            d.low = 1 - sm(clunk + 0.4, clunk + 0.9, tau)
            d.face = tau < clunk + 1.0 ? .happy : .angry
            d.head = 0.05
        } else if tau >= charge && tau < bt {
            d = dog(on: dogRun, tau, dir: s, cap: false)
            d.face = .angry
        } else if tau >= bt && tau < be {
            d = dog(on: dogRun, tau, dir: s, cap: false)
            d.hidden = true
        } else if tau >= be && tau < dh {
            d = dog(on: dogBack, tau, dir: -s, cap: true)
            d.face = .smug
            d.walk = 1
            d.run = 0.35
        } else if tau >= dh {
            d.cap = true
            d.face = .smug
            if tau < dh + 0.5 {
                d.lying = false
                d.low = sm(dh, dh + 0.5, tau)
            }
            d.zees = tau > dh + 1.6
            if d.zees { d.face = .sleep }
        }
        // Shown while the dog is still in the cage, so it is gone before the dog runs under the details.
        if let k = flash(clunk + 0.45, tau) {
            d.mark = "!"
            d.markFade = k
        }
        c.dog = d

        // The cat.
        var cat = c.cat
        cat.cap = !capped
        if tau >= clunk + 0.9 && tau < clunk + 1.2 {
            cat.peek = sm(clunk + 0.9, clunk + 1.05, tau)
        } else if tau >= clunk + 1.2 && tau < bt {
            cat = self.cat(on: catRun, tau, dir: s, .run, cap: true)
            cat.face = .shock
            cat.lift = 15 * u * arc(clunk + 1.2, 0.35, tau)
        } else if tau >= bt && tau < be {
            cat = CatPose(x: cornerX, dir: s)
            cat.hidden = true
        } else if tau >= be && tau < be + 2.6 {
            cat = CatPose(x: cornerX, dir: s)
            cat.cap = false
            cat.face = .dizzy
            cat.dizzy = true
            cat.pancake = 1 - sm(be + 2.0, be + 2.4, tau)
        } else if tau >= be + 2.6 && tau < ch {
            cat = self.cat(on: catBack, tau, dir: -s, .walk, cap: false)
            cat.face = .cross
        } else if tau >= ch {
            cat = curled(since: ch, tau, cap: false)
        }
        if let k = flash(clunk + 1.2, tau) {
            cat.mark = "!"
            cat.markFade = k
        }
        c.cat = cat
        if tau >= bt && tau < be + Brawl.fade {
            c.brawl = Brawl(x: cornerX - s * 50 * u, t0: start + bt, end: start + be)
        }
        return Info(length: length, beats: [(bt + 1.2, .capToDog)])
    }

    // MARK: Cap back

    /// The cat tiptoes to the cage, stretches a paw through the bars and flicks its cap off the
    /// sleeping dog's head back onto its own.
    private func capBack(_ tau: Double, _ c: inout Cast) -> Info {
        let s = side, B = layout.bedX, C = layout.dogX
        let reachX = layout.cageEndX + s * 86 * u
        var there = Track(B, at: 1.0)
        let a = there.go(reachX, speed: 170 * u, lo: 0.5, hi: 2.0)
        let grab = a + 0.9
        let landed = grab + 0.75
        var back = Track(reachX, at: grab + 1.3)
        let b = back.go(B, speed: 170 * u, lo: 0.5, hi: 2.0)
        let length = b + 2.0

        var cat = c.cat
        cat.cap = false
        if tau >= 0.3 && tau < 0.8 { cat.peek = sm(0.3, 0.45, tau) }
        if tau >= 0.8 && tau < b {
            let going = tau < grab + 1.3
            cat = self.cat(on: going ? there : back, tau, dir: going ? -s : s, .sneak, cap: tau >= landed)
            cat.face = tau < landed ? .sly : .grin
            if tau < 1.0 { cat.lift = 10 * u * arc(0.8, 0.25, tau) }
            if tau >= a && going {
                cat.sneak = 0.4
                let rest = CGPoint(x: 36, y: -6)
                let cap = paw(cat, C + s * 62 * ds, 70 * ds)
                cat.paw = Self.mix(rest, cap, sm(a + 0.2, grab - 0.05, tau) * (1 - sm(grab + 0.05, grab + 0.5, tau)))
            }
            if tau >= landed && tau < landed + 0.6 {
                cat.face = .laugh
                cat.lift = 4 * u * abs(CGFloat(sin(tau * 14)))
            }
        } else if tau >= b {
            cat = curled(since: b, tau, cap: true)
        }
        c.cat = cat
        if tau >= grab && tau < landed { c.capFlight = sm(grab, landed, tau) }

        var d = c.dog
        d.cap = tau < grab
        d.twitch = arc(grab, 0.5, tau)
        if tau >= b + 0.4 && tau < b + 1.7 {
            d.zees = false
            d.face = .puzzled
            d.head = 0.25 * sm(b + 0.4, b + 0.6, tau) * (1 - sm(b + 1.4, b + 1.7, tau))
        }
        if let k = flash(b + 0.5, tau) {
            d.mark = "?"
            d.markFade = k
        }
        c.dog = d
        return Info(length: length, beats: [(landed, .capToCat)])
    }

    // MARK: Splat

    /// The mouse takes a cookie from the jar. The cat wakes and chases it home, and runs into the
    /// wall; the dog laughs and the mouse peeks out to eat its cookie.
    private func splat(_ tau: Double, _ c: inout Cast, _ start: Double) -> Info {
        let s = side, B = layout.bedX
        let grabX = layout.jarX + s * 60 * u
        var out = Track(layout.portX, at: 0.7)
        let a = out.go(grabX, speed: 150 * u, lo: 0.8, hi: 2.4)
        var turn = Track(grabX, at: a + 0.55)
        turn.go(grabX + s * 12 * u, in: 0.35)
        var flee = Track(grabX + s * 12 * u, at: a + 1.15)
        let mh = flee.go(layout.portX, speed: 560 * u, lo: 0.3, hi: 1.6)
        let splatX = layout.wallX - s * 80 * u
        let go = a + 1.2
        let dash = Double(abs(splatX - B) / (950 * u))
        let hit = max(go + dash, mh + 0.3)
        var chase = Track(B, at: go)
        chase.go(splatX, in: hit - go)
        var home = Track(splatX, at: hit + 2.3)
        let ch = home.go(B, speed: 230 * u, lo: 0.8, hi: 4.0)
        let length = ch + 0.7

        if tau >= 0.2 && tau < 0.7 {
            c.mouse = peeking(tau, from: 0.2)
        } else if tau >= 0.7 && tau < a {
            c.mouse = mouse(on: out, tau, dir: -s, tiptoe: true)
        } else if tau >= a && tau < a + 0.55 {
            var m = MousePose(x: grabX, dir: -s)
            m.nibble = tau * 22
            m.carry = tau >= a + 0.3
            c.mouse = m
        } else if tau >= a + 0.55 && tau < a + 1.15 {
            var m = mouse(on: turn, tau, dir: s, tiptoe: true)
            m.carry = true
            m.alarm = tau >= a + 0.9 ? sm(a + 0.9, a + 1.1, tau) : 0
            c.mouse = m
        } else if tau >= a + 1.15 && tau < mh {
            var m = mouse(on: flee, tau, dir: s)
            m.carry = true
            m.scared = true
            m.speedLines = true
            c.mouse = m
        } else if tau >= mh + 0.4 && tau < mh + 2.4 {
            var m = peeking(tau, from: mh + 0.4, carry: true)
            m.alpha *= 1 - sm(mh + 2.1, mh + 2.4, tau)
            c.mouse = m
        }

        var cat = c.cat
        if tau >= a + 0.3 && tau < a + 0.85 {
            cat.peek = sm(a + 0.3, a + 0.45, tau)
        } else if tau >= a + 0.85 && tau < hit {
            cat = self.cat(on: chase, tau, dir: s, .run, cap: true)
            cat.face = tau < go ? .shock : .cross
            cat.lift = 15 * u * arc(a + 0.85, 0.35, tau)
        } else if tau >= hit && tau < hit + 2.3 {
            cat = CatPose(x: splatX, dir: s)
            cat.face = .dizzy
            cat.squash = 1 - sm(hit + 0.15, hit + 0.45, tau)
            cat.dizzy = tau > hit + 0.35
            cat.lean = CGFloat(sin(tau * 3)) * 0.05
        } else if tau >= hit + 2.3 && tau < ch {
            cat = self.cat(on: home, tau, dir: -s, .walk, cap: true)
            cat.face = .cross
        } else if tau >= ch {
            cat = curled(since: ch, tau, cap: true)
        }
        if let k = flash(a + 0.8, tau) {
            cat.mark = "!"
            cat.markFade = k
        }
        c.cat = cat
        burst(&c, hit, tau, start, CGPoint(x: layout.wallX, y: floor(layout.wallX) + 70 * u))

        if tau >= hit + 0.15 && tau < hit + 3.0 {
            c.dog.zees = false
            c.dog.face = .happy
            c.dog.head = 0.22 + 0.08 * CGFloat(sin(tau * 16))
        }
        return Info(length: length, beats: [(a + 0.3, .takeCookie)])
    }

    // MARK: Fake nap

    /// The cat takes a cookie from the jar, backs off and leaves it on the floor, and curls up beside
    /// it pretending to sleep. When the mouse comes for it, the cat pins its cable, pulls the cookie
    /// out of its mouth and eats it.
    private func fakeNap(_ tau: Double, _ c: inout Cast, _ start: Double) -> Info {
        let s = side, B = layout.bedX
        let tapX = layout.jarX - s * 100 * u
        let placeX = tapX - s * 75 * u
        let baitX = placeX + s * 78 * u
        let napX = baitX - s * 92 * u
        var walk = Track(B, at: 0.9)
        let a = walk.go(tapX, speed: 170 * u, lo: 0.6, hi: 2.5)
        walk.wait(until: a + 0.8)
        walk.go(placeX, in: 0.8)
        walk.wait(until: a + 1.9)
        walk.go(napX, in: 0.35)
        let curl = a + 2.45
        var out = Track(layout.portX, at: curl + 0.9)
        let m1 = out.go(layout.jarX + s * 62 * u, speed: 540 * u, lo: 0.35, hi: 1.8)
        let m2 = out.go(baitX + s * 30 * u, speed: 150 * u, lo: 0.5, hi: 1.3)
        let p = m2 + 0.75
        let xm = baitX + s * 30 * u
        var away = Track(baitX + s * 30 * u, at: m2 + 0.5)
        away.go(xm, in: 0.25)
        let pull = 20 * u
        var flee = Track(xm - s * pull, at: p + 2.1)
        let mh = flee.go(layout.portX, speed: 700 * u, lo: 0.3, hi: 1.5)
        let cookieX = xm - s * pull + s * 28 * u
        var toCookie = Track(napX, at: p + 2.3)
        let e = toCookie.go(cookieX - s * 78 * u, speed: 200 * u, lo: 0.25, hi: 1.0)
        var home = Track(cookieX - s * 78 * u, at: e + 1.5)
        let ch = home.go(B, speed: 210 * u, lo: 0.6, hi: 3.5)
        let length = ch + 0.7

        c.jarTilt = wobble(tau - (a + 0.35), 0.4)
        if tau >= a + 1.75 && tau < m2 + 0.25 { c.loose.append(baitX) }
        if tau >= p + 1.8 && tau < e + 0.25 { c.loose.append(cookieX) }

        // The cat.
        var cat = c.cat
        if tau >= 0.3 && tau < 0.6 { cat.peek = sm(0.3, 0.45, tau) }
        if tau >= 0.6 && tau < curl {
            cat = self.cat(on: walk, tau, dir: s, .sneak, cap: true)
            cat.face = .sly
            cat.lift = 10 * u * arc(0.6, 0.25, tau)
            if tau >= a && tau < a + 0.8 {
                cat.sneak = 0
                cat.lean = 0.22 * sm(a, a + 0.25, tau) * (1 - sm(a + 0.55, a + 0.8, tau))
            }
            cat.cookie = tau >= a + 0.45 && tau < a + 1.75
            cat.crouch = 0.7 * sm(a + 1.5, a + 1.7, tau) * (1 - sm(a + 1.8, a + 1.95, tau))
        } else if tau >= curl && tau < p {
            cat = CatPose(x: napX, dir: s)
            cat.asleep = true
            cat.onFloor = true
            cat.face = .sleep
            cat.flop = 1 - sm(curl, curl + 0.5, tau)
            cat.peek = sm(m2 + 0.3, m2 + 0.5, tau)
        } else if tau >= p && tau < p + 2.3 {
            cat = CatPose(x: napX, dir: s)
            cat.face = .grin
            cat.crouch = 0.5
            cat.lift = 12 * u * arc(p, 0.2, tau)
            if tau < p + 2.2 {
                let back = pull * sm(p + 1.5, p + 2.0, tau)
                cat.paw = paw(cat, xm - s * 60 * u - s * back, 0)
                cat.lean = 0.1
            }
        } else if tau >= p + 2.3 && tau < e + 1.5 {
            cat = self.cat(on: toCookie, tau, dir: s, .walk, cap: true)
            cat.face = .grin
            if tau >= e {
                cat.crouch = 0.7 * sm(e, e + 0.2, tau) * (1 - sm(e + 0.35, e + 0.55, tau))
                cat.cookie = tau >= e + 0.25 && tau < e + 1.2
                cat.munch = tau * 16
            }
        } else if tau >= e + 1.5 && tau < ch {
            cat = self.cat(on: home, tau, dir: -s, .walk, cap: true)
            cat.face = .grin
        } else if tau >= ch {
            cat = curled(since: ch, tau, cap: true)
        }
        c.cat = cat
        for k in [e + 0.45, e + 0.85] {
            burst(&c, k, tau, start, CGPoint(x: cookieX, y: floor(cookieX) + 62 * u), .crumbs)
        }

        // The mouse.
        if tau >= curl + 0.5 && tau < curl + 0.9 {
            c.mouse = peeking(tau, from: curl + 0.5)
        } else if tau >= curl + 0.9 && tau < m2 {
            c.mouse = mouse(on: out, tau, dir: -s, tiptoe: tau >= m1)
        } else if tau >= m2 && tau < m2 + 0.5 {
            var m = MousePose(x: baitX + s * 30 * u, dir: -s)
            m.nibble = tau * 14
            m.carry = tau >= m2 + 0.25
            c.mouse = m
        } else if tau >= m2 + 0.5 && tau < p {
            var m = mouse(on: away, tau, dir: s, tiptoe: true)
            m.carry = true
            c.mouse = m
        } else if tau >= p && tau < p + 2.1 {
            var m = MousePose(x: xm - s * pull * sm(p + 1.5, p + 2.0, tau), dir: s)
            m.run = 1
            m.phase = tau * 34
            m.scared = true
            m.speedLines = true
            m.carry = tau < p + 1.8
            m.pin = 60 * u / ms
            m.alarm = tau < p + 0.3 ? sm(p, p + 0.2, tau) : 0
            c.mouse = m
        } else if tau >= p + 2.1 && tau < mh {
            var m = mouse(on: flee, tau, dir: s)
            m.scared = true
            m.speedLines = true
            c.mouse = m
        }

        if tau >= p && tau < p + 3.0 {
            c.dog.zees = false
            c.dog.face = tau < p + 1.5 ? .alert : .puzzled
            c.dog.head = 0.2 * sm(p, p + 0.3, tau)
        }
        return Info(length: length, beats: [(a + 0.45, .takeCookie)])
    }

    // MARK: Sneeze

    /// The mouse tickles the dog's nose through the bars and hides behind it. The sneeze rolls the
    /// sleeping cat off its bed into the jar, and the mouse runs out for the cookie that pops out.
    private func sneeze(_ tau: Double, _ c: inout Cast, _ start: Double) -> Info {
        let s = side, B = layout.bedX, C = layout.dogX
        let noseX = C + s * 112 * ds
        let tickleX = noseX + s * 55 * ms
        var out = Track(layout.portX, at: 0.6)
        let a = out.go(tickleX, speed: 560 * u, lo: 0.6, hi: 2.4)
        var dash = Track(tickleX, at: a + 1.7)
        dash.go(C, in: 0.45)
        let sz = a + 2.3
        let rollTo = layout.jarX - s * 63 * u
        var roll = Track(B, at: sz + 0.15)
        let jh = roll.go(rollTo, speed: 760 * u, lo: 0.45, hi: 1.4)
        let popX = layout.jarX + s * 64 * u
        let grabX = popX - s * 30 * ms
        let travel = min(2.4, max(0.6, Double(abs(grabX - C) / (600 * u))))
        let leave = max(jh + 0.4, jh + Drop.pop + 0.15 - travel)
        var fetch = Track(C, at: leave)
        let ma = fetch.go(grabX, speed: 600 * u, lo: 0.6, hi: 2.4)
        var home = Track(grabX, at: ma + 0.35)
        let mh = home.go(layout.portX, speed: 600 * u, lo: 0.4, hi: 2.4)
        var walk = Track(rollTo, at: jh + 2.4)
        let ch = walk.go(B, speed: 220 * u, lo: 0.6, hi: 3.5)
        let length = max(mh, ch + 0.6) + 0.2

        // The mouse.
        if tau >= 0.2 && tau < 0.6 {
            c.mouse = peeking(tau, from: 0.2)
        } else if tau >= 0.6 && tau < a {
            c.mouse = mouse(on: out, tau, dir: -s)
        } else if tau >= a && tau < a + 1.7 {
            var m = MousePose(x: tickleX, dir: s)
            m.tickle = sm(a + 0.15, a + 0.55, tau)
            c.mouse = m
        } else if tau >= a + 1.7 && tau < leave {
            var m = mouse(on: dash, tau, dir: -s)
            m.scared = true
            c.mouse = m
        } else if tau >= leave && tau < ma {
            c.mouse = mouse(on: fetch, tau, dir: s)
        } else if tau >= ma && tau < ma + 0.35 {
            var m = MousePose(x: grabX, dir: s)
            m.nibble = tau * 22
            m.carry = tau >= ma + 0.2
            c.mouse = m
        } else if tau >= ma + 0.35 && tau < mh {
            var m = mouse(on: home, tau, dir: s)
            m.carry = true
            c.mouse = m
        }
        if let m = c.mouse, m.layer == .behind, m.alpha < 0.01 { c.mouse = hidden() }

        // The dog.
        var d = c.dog
        let k = tau - sz
        if k > -1.8 && k < 4 {
            d.zees = false
            d.twitch = k < -1.0 ? 1 : 0
            if k < 0 {
                d.inhale = sm(-1.1, -0.1, k)
                d.head = 0.35 * d.inhale
                if k > -1.1 { d.face = .squint }
            } else {
                d.head = -0.15 * (1 - sm(0.2, 1.2, k))
                d.blast = k < 0.8 ? CGFloat(k / 0.8) : nil
                if k > 1.2 {
                    d.face = .happy
                    d.head = 0.22 + 0.08 * CGFloat(sin(tau * 16))
                }
            }
        }
        c.dog = d

        // The cat.
        var cat = c.cat
        if tau >= sz + 0.15 && tau < jh {
            cat = CatPose(x: roll.x(tau), dir: s)
            cat.roll = abs(cat.x - B) / (30 * u)
            cat.speedLines = true
            cat.face = .dizzy
        } else if tau >= jh && tau < jh + 2.4 {
            cat = CatPose(x: rollTo, dir: s)
            cat.face = .dizzy
            cat.squash = 1 - sm(jh + 0.1, jh + 0.4, tau)
            cat.dizzy = tau > jh + 0.3
            cat.lean = CGFloat(sin(tau * 3)) * 0.05
        } else if tau >= jh + 2.4 && tau < ch {
            cat = self.cat(on: walk, tau, dir: -s, .walk, cap: true)
            cat.face = .cross
        } else if tau >= ch {
            cat = curled(since: ch, tau, cap: true)
        }
        c.cat = cat
        c.jarTilt = wobble(tau - jh)
        if tau >= jh + 0.05 {
            var pop = Drop(id: -1, x: popX, t0: start + jh + 0.05, from: layout.jarX)
            pop.taken = tau >= ma + 0.2
            c.pops.append(pop)
        }
        burst(&c, jh, tau, start, CGPoint(x: rollTo + s * 40 * u, y: floor(rollTo) + 40 * u))
        return Info(length: length, beats: [(jh + 0.05, .takeCookie)])
    }

    // MARK: Delivery

    /// The mouse runs out for the cookies that came down by parachute, nearest first.
    private func delivery(_ tau: Double, _ c: inout Cast, _ ids: [Int]) -> Info {
        let s = side
        let stops = ids.compactMap { id in drops.first { $0.id == id } }
            .sorted { abs($0.x - layout.portX) < abs($1.x - layout.portX) }
        var run = Track(layout.portX, at: 0.5)
        var grabs: [(Double, Int)] = []
        for drop in stops {
            let at = run.go(drop.x + s * 30 * ms, speed: 520 * u, lo: 0.25, hi: 2.2)
            grabs.append((at, drop.id))
            run.wait(until: at + 0.4)
        }
        let turn = run.end
        let mh = run.go(layout.portX, speed: 560 * u, lo: 0.3, hi: 2.4)

        if tau >= 0.2 && tau < 0.5 {
            c.mouse = peeking(tau, from: 0.2)
        } else if tau >= 0.5 && tau < mh {
            var m = mouse(on: run, tau, dir: tau < turn ? -s : s)
            m.carry = grabs.contains { tau >= $0.0 + 0.2 }
            if let g = grabs.first(where: { tau >= $0.0 && tau < $0.0 + 0.4 }) {
                m.nibble = (tau - g.0) * 22
            }
            c.mouse = m
        }
        if tau >= 1.0 && tau < 2.2 { c.cat.peek = sm(1.0, 1.15, tau) * (1 - sm(1.9, 2.2, tau)) }
        return Info(length: mh + 0.3, beats: grabs.map { ($0.0 + 0.2, .collect($0.1)) })
    }
}
