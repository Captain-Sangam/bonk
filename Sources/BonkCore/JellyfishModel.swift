import CoreGraphics
import Foundation

/// The agents away-screen's sea: original line-art jellyfish rising through every display, a
/// surprise every 45-80 s, and a new jellyfish whenever an agent finishes. Pure and seeded, in
/// global coordinates with y up like WhalePath, so each display draws its own part of one sea.
public struct JellySea: Sendable {
    public enum Surprise: Int, CaseIterable, Sendable {
        /// The line-art whale glides past, small and far behind the jellyfish.
        case whale
        /// A jellyfish several times the usual size rises through.
        case giant
        /// A school of small fish darts across.
        case school
        /// A pulse of light sweeps across every jellyfish.
        case glowWave
        /// One jellyfish releases a cloud of tiny ones.
        case brood
    }

    public struct Event: Equatable, Sendable {
        public let index: Int
        public let kind: Surprise
        public let start: TimeInterval
        public var end: TimeInterval { start + JellySea.duration(kind) }
    }

    public struct Jelly: Equatable, Sendable {
        public enum Species: Sendable {
            /// A shallow bell with four horseshoe gonads, branching canals and a fringe of fine tentacles.
            case moon
            /// A taller striped bell trailing long ruffled arms and a few long tentacles.
            case nettle
            /// A comb jelly: a clear egg-shaped body with eight rows of shimmering comb plates.
            case comb
        }

        /// The colour of a jellyfish's own light.
        public enum Glow: Sendable {
            case green
            case blue
        }

        /// The bell's rim centre, global, y up. For a comb jelly, its mouth.
        public var center: CGPoint
        public var radius: CGFloat
        public var tentacleLength: CGFloat
        /// 0 relaxed, 1 fully contracted.
        public var pulse: Double
        /// Tentacle and arm phase, in seconds of motion.
        public var sway: Double
        /// 1 is the usual line strength; the glow wave pushes it past 1.
        public var brightness: Double
        public var tentacles: Int
        public var seed: Double
        public var species: Species = .moon
        /// How far the bell has turned about its axis, in radians.
        public var spin: Double = 0
        /// Its own light, 0 dark to 1 at the height of a flash, and the light's colour.
        public var light: Double = 0
        public var glow: Glow = .green
        /// Light it catches from a neighbour's flash, 0 to 1, and that light's colour.
        public var caught: Double = 0
        public var caughtGlow: Glow = .green

        /// Everything drawn for this jellyfish: the bell above the rim, the tentacles below.
        public var bounds: CGRect {
            CGRect(x: center.x - radius * 1.3, y: center.y - tentacleLength - radius * 0.3,
                   width: radius * 2.6, height: tentacleLength + radius * 1.6)
        }
    }

    public struct Fish: Equatable, Sendable {
        public var center: CGPoint
        /// Swimming direction in radians, y up.
        public var heading: Double
        public var length: CGFloat
    }

    public struct Bloom: Equatable, Sendable {
        public var jelly: Jelly
        /// 1 as it appears, falling to 0 over 1.5 s: a ring of light where it formed.
        public var flash: Double
    }

    /// The light a flashing jellyfish gives the water, from its bell out to `reach` points.
    public struct Light: Equatable, Sendable {
        public var center: CGPoint
        public var reach: CGFloat
        /// 0 to 1.
        public var strength: Double
        public var glow: Jelly.Glow
    }

    public struct Scene: Sendable {
        /// Far (small) to near (large).
        public var jellies: [Jelly] = []
        /// Small, dim jellyfish deep behind the rest.
        public var far: [Jelly] = []
        public var giant: Jelly?
        public var whale: WhalePath.Pose?
        public var babies: [Jelly] = []
        public var blooms: [Bloom] = []
        public var fish: [Fish] = []
        public var event: Event?
        public var lights: [Light] = []
    }

    public static let firstSurprise: ClosedRange<TimeInterval> = 25...40
    public static let gap: ClosedRange<TimeInterval> = 45...80
    /// The whale is drawn at this fraction of its full size, so it reads as far away.
    public static let whaleScale: CGFloat = 0.42

    public static func duration(_ kind: Surprise) -> TimeInterval {
        switch kind {
        case .whale: return 26
        case .giant: return 40
        case .school: return 14
        case .glowWave: return 7
        case .brood: return 12
        }
    }

    struct Lane: Sendable {
        var x: CGFloat
        /// Where the rim starts, with the whole jellyfish below every display in its column.
        var start: CGFloat
        /// How far it rises before the tentacles clear the column's top and it starts again.
        var span: CGFloat
        var radius: CGFloat
        var speed: CGFloat
        var offset: CGFloat
        var seed: Double
        var drift: Double
        var species: Jelly.Species
        var brightness: Double
        /// Set for the jellyfish that make their own light.
        var glow: Jelly.Glow?
    }

    /// Jellyfish per laptop-sized area (1512 x 982 points) of display.
    static let density: CGFloat = 5
    /// Distant jellyfish for each near one.
    static let farShare: CGFloat = 1.5
    /// The longest tentacles or arms, in bell radii.
    static let reach: CGFloat = 3.1
    /// The share of jellyfish that make their own light.
    static let glowShare: CGFloat = 0.25
    /// Flashes take turns across the whole sea: each lights in half a second and fades out by
    /// `flashLength`, then the water stays dark for a `flashGap` before the next.
    public static let flashLength: TimeInterval = 4.4
    public static let flashGap: ClosedRange<TimeInterval> = 6...12

    public let frames: [CGRect]
    public let seed: UInt64
    public let main: CGRect
    public let bounds: CGRect
    /// Jellyfish keep the size they have on a 982-point-tall laptop, within limits on other displays.
    public let unit: CGFloat
    public let events: [Event]
    /// Where AwayScreenView's lock, waveform and clock sit on the main display. Jellyfish dim as
    /// they pass behind it, and the surprises keep out of it.
    public let details: CGRect
    let lanes: [Lane]
    let farLanes: [Lane]
    /// The lanes that make their own light, distant or near, and when each flash starts.
    let glowing: [(far: Bool, index: Int)]
    let flashStarts: [TimeInterval]

    public init(frames: [CGRect], seed: UInt64) {
        let frames = frames.isEmpty ? [CGRect(x: 0, y: 0, width: 1_512, height: 982)] : frames
        self.frames = frames
        self.seed = seed
        main = frames[0]
        bounds = frames.dropFirst().reduce(frames[0]) { $0.union($1) }
        unit = min(1.5, max(0.8, frames[0].height / 982))
        details = CGRect(x: main.minX + 0.3 * main.width, y: main.minY + 0.26 * main.height,
                         width: 0.4 * main.width, height: 0.48 * main.height)

        // A jellyfish rises through every display above and below it, so it crosses a seam as one.
        // The arrangement is cut into vertical strips at every display edge. The jellyfish in a strip
        // share a speed and are evenly spaced in height, so each display keeps a steady number however
        // tall its column is.
        // Distant jellyfish fill the same strips, smaller, dimmer and slower.
        let edges = Set(frames.flatMap { [$0.minX, $0.maxX] }).sorted()
        var lanes: [Lane] = [], farLanes: [Lane] = []
        for (a, b) in zip(edges, edges.dropFirst()) {
            let column = frames.filter { $0.minX < (a + b) / 2 && (a + b) / 2 < $0.maxX }
            guard let bottom = column.map(\.minY).min(), let top = column.map(\.maxY).max() else { continue }
            // Enough that even the shortest display in the column averages more than two at once.
            let shortest = column.map(\.height).min() ?? (top - bottom)
            let floor = b - a >= 300 ? Int((2.2 * (top - bottom + 100 * unit * (1.4 + Self.reach) + 20) / shortest).rounded(.up)) : 0
            let near = max(floor, Int(((b - a) * (top - bottom) / (1_512 * 982) * Self.density / (unit * unit)).rounded()))
            let speed = (26 + 10 * CGFloat(WhalePath.unit(seed, lanes.count, 39))) * unit
            for far in [false, true] {
                let count = far ? Int((CGFloat(near) * Self.farShare).rounded()) : near
                guard count > 0 else { continue }
                let maxRadius = (far ? 24 : 100) * unit, step = Self.coprimeStep(count)
                for k in 0..<count where (far ? farLanes.count < 72 : lanes.count < 48) {
                    let index = far ? 1_000 + farLanes.count : lanes.count
                    let r = { (salt: Int) in CGFloat(WhalePath.unit(seed, index, 40 + salt)) }
                    let size = 0.45 + 0.55 * r(2)
                    let species: Jelly.Species = far
                        ? (r(6) < 0.8 ? .moon : .comb)
                        : (r(6) < 0.5 ? .moon : r(6) < 0.82 ? .nettle : .comb)
                    let scale: CGFloat = species == .comb ? 0.62 : species == .nettle ? 0.92 : 1
                    let lane = Lane(x: a + (b - a) * (CGFloat(k) + 0.2 + 0.6 * r(1)) / CGFloat(count),
                                    start: bottom - maxRadius * 1.4 - 10,
                                    span: top - bottom + maxRadius * (1.4 + Self.reach) + 20,
                                    radius: far ? (13 + 11 * r(2)) * unit * scale : 100 * size * unit * scale,
                                    speed: far ? 0.42 * speed : speed,
                                    offset: (CGFloat((k * step) % count) + 0.15 * r(3)) / CGFloat(count),
                                    seed: Double(r(4)),
                                    drift: Double(r(5)),
                                    species: species,
                                    brightness: far ? 0.3 + 0.08 * Double(r(2)) : 0.55 + 0.45 * Double(size),
                                    glow: r(7) >= Self.glowShare ? nil : r(8) < 0.6 ? .green : .blue)
                    if far { farLanes.append(lane) } else { lanes.append(lane) }
                }
            }
        }
        self.lanes = lanes
        self.farLanes = farLanes
        glowing = lanes.indices.filter { lanes[$0].glow != nil }.map { (false, $0) }
            + farLanes.indices.filter { farLanes[$0].glow != nil }.map { (true, $0) }
        // Five thousand flashes cover more than fourteen hours.
        var flashStarts: [TimeInterval] = []
        var flashAt: TimeInterval = 0
        for n in 0..<5_000 {
            flashAt += Self.flashGap.lowerBound + (Self.flashGap.upperBound - Self.flashGap.lowerBound) * WhalePath.unit(seed, n, 63)
            flashStarts.append(flashAt)
            flashAt += Self.flashLength
        }
        self.flashStarts = flashStarts

        // Each round of five plays every surprise once, in a seeded order that never repeats the
        // last one. A thousand of them cover more than twelve hours.
        var events: [Event] = []
        var start = Self.firstSurprise.lowerBound
            + (Self.firstSurprise.upperBound - Self.firstSurprise.lowerBound) * WhalePath.unit(seed, 0, 60)
        var previous: Surprise?
        for round in 0..<200 {
            var bag = Surprise.allCases
            for j in stride(from: bag.count - 1, to: 0, by: -1) {
                bag.swapAt(j, min(j, Int(WhalePath.unit(seed, round * 8 + j, 61) * Double(j + 1))))
            }
            if bag[0] == previous { bag.swapAt(0, 1) }
            for kind in bag {
                events.append(Event(index: events.count, kind: kind, start: start))
                start += Self.gap.lowerBound + (Self.gap.upperBound - Self.gap.lowerBound) * WhalePath.unit(seed, events.count, 62)
            }
            previous = bag.last
        }
        self.events = events
    }

    /// The surprise playing at `t` seconds into the session, if any.
    public func event(at t: TimeInterval) -> Event? {
        var low = 0, high = events.count
        while low < high {
            let mid = (low + high) / 2
            if events[mid].start <= t { low = mid + 1 } else { high = mid }
        }
        guard low > 0, t < events[low - 1].end else { return nil }
        return events[low - 1]
    }

    /// Everything in the sea at `t`. `finishes` are the session times at which agents finished.
    public func scene(at t: TimeInterval, finishes: [TimeInterval] = [], surprises: Bool = true) -> Scene {
        var scene = Scene()
        var jellies = lanes.map { jelly($0, at: t) }
        var far = farLanes.map { jelly($0, at: t) }
        if let flash = flash(at: t) {
            let shine = WhalePath.smooth(0, 0.5, flash.age) * (1 - WhalePath.smooth(1.4, Self.flashLength, flash.age))
            if flash.far { far[flash.index].light = shine } else { jellies[flash.index].light = shine }
        }
        if surprises, let event = event(at: t) {
            scene.event = event
            let age = t - event.start
            switch event.kind {
            case .whale: scene.whale = whale(event, age: age)
            case .giant: scene.giant = giant(event, age: age)
            case .school: scene.fish = school(event, age: age)
            case .glowWave:
                glow(&jellies, event, age: age)
                glow(&far, event, age: age)
            case .brood: scene.babies = brood(&jellies, event, age: age)
            }
        }
        scene.jellies = jellies.map(dimmed).sorted { $0.radius < $1.radius }
        scene.far = far.map(dimmed)
        scene.babies = scene.babies.map(dimmed)
        scene.blooms = blooms(at: t, finishes: finishes).map { Bloom(jelly: dimmed($0.jelly), flash: $0.flash) }

        // A near jellyfish's flash lights most of a display; a distant one's, the water just round it.
        scene.lights = scene.jellies.filter { $0.light > 0.01 }.map {
            Light(center: CGPoint(x: $0.center.x, y: $0.center.y + 0.45 * $0.radius),
                  reach: max(10 * $0.radius, 900 * unit), strength: $0.light, glow: $0.glow)
        } + scene.far.filter { $0.light > 0.01 }.map {
            Light(center: CGPoint(x: $0.center.x, y: $0.center.y + 0.45 * $0.radius),
                  reach: 9 * $0.radius, strength: 0.5 * $0.light, glow: $0.glow)
        }
        if !scene.lights.isEmpty {
            let lights = scene.lights
            scene.jellies = scene.jellies.map { catching(lights, $0) }
            scene.far = scene.far.map { catching(lights, $0) }
            scene.babies = scene.babies.map { catching(lights, $0) }
            scene.giant = scene.giant.map { catching(lights, $0) }
        }
        return scene
    }

    /// The jellyfish lit by the strongest of the other jellyfish's lights where it is, fading to
    /// nothing at the light's reach.
    func catching(_ lights: [Light], _ jelly: Jelly) -> Jelly {
        var jelly = jelly
        let bell = CGPoint(x: jelly.center.x, y: jelly.center.y + 0.45 * jelly.radius)
        for light in lights {
            let d = hypot(light.center.x - bell.x, light.center.y - bell.y)
            guard d > 0.5 * jelly.radius, d < light.reach else { continue }
            let near = 1 - Double(d / light.reach) * Double(d / light.reach)
            if light.strength * near * near > jelly.caught {
                jelly.caught = light.strength * near * near
                jelly.caughtGlow = light.glow
            }
        }
        return jelly
    }

    /// A jellyfish whose bell is behind the details keeps 30% of its brightness, so the clock stays readable.
    func dimmed(_ jelly: Jelly) -> Jelly {
        let bell = CGPoint(x: jelly.center.x, y: jelly.center.y + 0.4 * jelly.radius)
        let dx = max(details.minX - bell.x, 0, bell.x - details.maxX)
        let dy = max(details.minY - bell.y, 0, bell.y - details.maxY)
        var jelly = jelly
        let keep = 0.3 + 0.7 * WhalePath.smooth(0, Double(1.2 * jelly.radius), Double(hypot(dx, dy)))
        jelly.brightness *= keep
        jelly.light *= keep
        return jelly
    }

    /// A height on the main display above or below the details, for the whale and the school.
    func band(_ event: Event, _ salt: Int) -> CGFloat {
        let u = CGFloat(WhalePath.unit(seed, event.index, salt))
        let low = u < 0.5
        let v = (low ? u : u - 0.5) * 2
        return main.minY + main.height * (low ? 0.1 + 0.06 * v : 0.82 + 0.05 * v)
    }

    /// A step coprime with `count` near 0.38 of it, so neighbouring lanes are far apart in height.
    static func coprimeStep(_ count: Int) -> Int {
        func gcd(_ a: Int, _ b: Int) -> Int { b == 0 ? a : gcd(b, a % b) }
        var step = max(1, Int((Double(count) * 0.382).rounded()))
        while gcd(step, count) != 1 { step += 1 }
        return step
    }

    func jelly(_ lane: Lane, at t: TimeInterval) -> Jelly {
        let radius = lane.radius, comb = lane.species == .comb
        let phase = 1.5 * (0.8 + 0.4 * lane.seed) * t + lane.seed * 2 * .pi
        // Each beat of a bell pushes it up a little; a comb jelly glides.
        let surge = comb ? 0 : 0.14 * radius * CGFloat(sin(phase))
        var travel = (lane.offset * lane.span + lane.speed * CGFloat(t) + surge).truncatingRemainder(dividingBy: lane.span)
        if travel < 0 { travel += lane.span }
        let (length, tentacles): (CGFloat, Int) = switch lane.species {
        case .moon: (2.4 * radius, 16)
        case .nettle: (3.0 * radius, 8)
        case .comb: (2.2 * radius, 2)
        }
        return Jelly(center: CGPoint(x: lane.x + 40 * unit * CGFloat(sin(0.13 * t + lane.drift * 2 * .pi)), y: lane.start + travel),
                     radius: radius, tentacleLength: length, pulse: comb ? 0 : 0.5 + 0.5 * sin(phase),
                     sway: t + lane.seed * 10, brightness: lane.brightness, tentacles: tentacles, seed: lane.seed,
                     species: lane.species, spin: lane.seed * 2 * .pi + 0.05 * t * (lane.drift < 0.5 ? 1 : -1),
                     glow: lane.glow ?? .green)
    }

    /// The jellyfish flashing at `t`, as an index into `lanes` or `farLanes`, and the seconds since
    /// its flash started. Each flash goes to a jellyfish that makes its own light and is on a
    /// display when the flash starts, far enough from the details that it is not dimmed before
    /// the flash peaks at 1.4 s. With none to pick, that flash is skipped.
    func flash(at t: TimeInterval) -> (far: Bool, index: Int, age: TimeInterval)? {
        var low = 0, high = flashStarts.count
        while low < high {
            let mid = (low + high) / 2
            if flashStarts[mid] <= t { low = mid + 1 } else { high = mid }
        }
        guard low > 0, t - flashStarts[low - 1] < Self.flashLength else { return nil }
        let n = low - 1, start = flashStarts[n]
        let candidates = glowing.filter { lane in
            let j = jelly(lane.far ? farLanes[lane.index] : lanes[lane.index], at: start)
            let bell = CGPoint(x: j.center.x, y: j.center.y + 0.4 * j.radius)
            let margin = 1.5 * j.radius + 60 * unit
            return frames.contains { $0.insetBy(dx: 0.05 * $0.width, dy: 0.08 * $0.height).contains(bell) }
                && !details.insetBy(dx: -margin, dy: -margin).contains(bell)
        }
        guard !candidates.isEmpty else { return nil }
        let pick = candidates[min(candidates.count - 1, Int(WhalePath.unit(seed, n, 64) * Double(candidates.count)))]
        return (pick.far, pick.index, t - start)
    }

    func direction(_ event: Event, _ salt: Int) -> CGFloat {
        WhalePath.unit(seed, event.index, salt) < 0.5 ? 1 : -1
    }

    func whale(_ event: Event, age: TimeInterval) -> WhalePath.Pose {
        let dir = direction(event, 71), length = WhalePath.length * Self.whaleScale
        let travel = (bounds.width + 2 * length) * CGFloat(age / Self.duration(.whale))
        let x = dir > 0 ? bounds.minX - length + travel : bounds.maxX + length - travel
        return WhalePath.Pose(x: x, y: band(event, 72), z: 0, yaw: dir > 0 ? 0 : .pi, pitch: 0.05 * sin(age * 0.6), roll: 0,
                              brightness: 0.5, stroke: 2 * .pi * WhalePath.strokeRate * age, vigour: 0.8)
    }

    func giant(_ event: Event, age: TimeInterval) -> Jelly {
        let frame = frames[min(frames.count - 1, Int(WhalePath.unit(seed, event.index, 73) * Double(frames.count)))]
        let u = CGFloat(WhalePath.unit(seed, event.index, 74))
        let x = frame == main
            ? main.minX + main.width * (u < 0.5 ? 0.12 + 0.16 * u : 0.72 + 0.16 * (u - 0.5))
            : frame.minX + frame.width * (0.22 + 0.56 * u)
        let column = frames.filter { $0.minX <= x && x < $0.maxX }
        let bottom = column.map(\.minY).min() ?? frame.minY, top = column.map(\.maxY).max() ?? frame.maxY
        let radius = 230 * unit, length = 3.0 * radius
        let start = bottom - radius * 1.4 - 10, end = top + length + radius * 0.3 + 10
        let phase = 0.9 * age
        let y = start + (end - start) * CGFloat(age / Self.duration(.giant)) + 14 * unit * CGFloat(sin(phase))
        return Jelly(center: CGPoint(x: x + 30 * unit * CGFloat(sin(age * 0.2)), y: y), radius: radius, tentacleLength: length,
                     pulse: 0.5 + 0.5 * sin(phase), sway: age * 0.6, brightness: 0.8, tentacles: 12,
                     seed: WhalePath.unit(seed, event.index, 75), species: .nettle, spin: 0.03 * age)
    }

    func school(_ event: Event, age: TimeInterval) -> [Fish] {
        let dir = direction(event, 76), duration = Self.duration(.school)
        let travel = bounds.width + 900 * unit
        let p = CGFloat(age / duration)
        let cx = dir > 0 ? bounds.minX - 450 * unit + travel * p : bounds.maxX + 450 * unit - travel * p
        let cy = band(event, 77) + 40 * unit * CGFloat(sin(age * 0.9))
        let heading = atan2(Double(36 * unit) * cos(age * 0.9), Double(dir * travel) / duration)
        return (0..<28).map { k in
            let u = { (salt: Int) in CGFloat(WhalePath.unit(self.seed, event.index * 64 + k, 78 + salt)) }
            let a = 2 * CGFloat.pi * u(0), r = sqrt(u(1)), phase = Double(k)
            let x = cx + cos(a) * r * 190 * unit * CGFloat(1 + 0.08 * sin(age * 3 + phase)) + 8 * unit * CGFloat(sin(age * 2 + phase))
            let y = cy + sin(a) * r * 60 * unit + 6 * unit * CGFloat(cos(age * 1.7 + phase))
            return Fish(center: CGPoint(x: x, y: y), heading: heading + 0.1 * sin(age * 2.2 + phase * 1.7),
                        length: 26 * unit * (0.8 + 0.4 * u(2)))
        }
    }

    func glow(_ jellies: inout [Jelly], _ event: Event, age: TimeInterval) {
        let dir = direction(event, 70), reach = bounds.width + 600
        let p = CGFloat(age / Self.duration(.glowWave))
        let front = dir > 0 ? bounds.minX - 300 + reach * p : bounds.maxX + 300 - reach * p
        for i in jellies.indices {
            let d = Double((jellies[i].center.x - front) / (260 * unit))
            let boost = exp(-d * d)
            jellies[i].brightness *= 1 + 2.2 * boost
            jellies[i].pulse = max(jellies[i].pulse, boost)
        }
    }

    /// The parent is the largest jellyfish low on a display and clear of the details when the
    /// surprise starts, so the brood has room to rise; failing that, any on-screen one clear of the
    /// details, then any on-screen one. It flashes and contracts as the brood leaves it, then rises on.
    func brood(_ jellies: inout [Jelly], _ event: Event, age: TimeInterval) -> [Jelly] {
        let atStart = lanes.map { jelly($0, at: event.start) }
        func shown(_ c: CGPoint, low: Bool) -> Bool {
            frames.contains { f in
                f.minX + 0.08 * f.width < c.x && c.x < f.maxX - 0.08 * f.width
                    && f.minY + 0.1 * f.height < c.y && c.y < f.minY + (low ? 0.6 : 0.85) * f.height
            }
        }
        func clear(_ j: Jelly) -> Bool { !details.insetBy(dx: -j.radius, dy: -j.radius).contains(j.center) }
        let tiers: [(Jelly) -> Bool] = [
            { shown($0.center, low: true) && clear($0) && $0.species != .comb },
            { shown($0.center, low: false) && clear($0) && $0.species != .comb },
            { shown($0.center, low: false) }
        ]
        guard let parent = tiers.lazy
            .map({ test in atStart.indices.filter { test(atStart[$0]) } })
            .first(where: { !$0.isEmpty })?
            .max(by: { atStart[$0].radius < atStart[$1].radius }) else { return [] }
        let release = WhalePath.smooth(0, 1.5, age)
        jellies[parent].pulse = max(jellies[parent].pulse, 1 - release)
        jellies[parent].brightness *= 1 + 0.8 * (1 - release)
        let p = atStart[parent]
        let origin = CGPoint(x: p.center.x, y: p.center.y + p.radius * 0.5)
        let fade = WhalePath.smooth(0, 0.8, age) * (1 - WhalePath.smooth(8, 12, age))
        return (0..<16).map { k in
            let u = { (salt: Int) in WhalePath.unit(self.seed, event.index * 64 + k, 85 + salt) }
            let a = 2 * Double.pi * Double(k) / 16 + 0.3 * u(0)
            let travel = CGFloat((22 + 40 * u(1)) * age * (1 - 0.03 * age)) * unit
            let radius = 9 * unit * CGFloat(0.8 + 0.4 * u(2))
            return Jelly(center: CGPoint(x: origin.x + CGFloat(cos(a)) * travel,
                                         y: origin.y + CGFloat(sin(a)) * travel * 0.8 + 14 * unit * CGFloat(age)),
                         radius: radius, tentacleLength: radius * 2.2, pulse: 0.5 + 0.5 * sin(age * 5 + Double(k)),
                         sway: age * 1.5 + Double(k), brightness: 0.95 * fade, tentacles: 6, seed: u(3), spin: u(4) * 6)
        }
    }

    /// Each finished agent grows a jellyfish near the bottom of the main display, which then rises
    /// with the rest until it leaves the top.
    func blooms(at t: TimeInterval, finishes: [TimeInterval]) -> [Bloom] {
        finishes.enumerated().compactMap { i, finished in
            let age = t - finished
            guard age >= 0 else { return nil }
            let u = { (salt: Int) in CGFloat(WhalePath.unit(self.seed, 5_000 + i, 90 + salt)) }
            let radius = 58 * unit * CGFloat(max(0.05, WhalePath.smooth(0, 3, age)))
            let y = main.minY + main.height * 0.14 + CGFloat(max(0, age - 1.5)) * 34 * unit
            guard y - 2.4 * radius < bounds.maxY + 20 else { return nil }
            let x = main.minX + main.width * (0.15 + 0.7 * u(0)) + 30 * unit * CGFloat(sin(0.15 * age + Double(i)))
            let phase = 1.7 * age + Double(i)
            return Bloom(jelly: Jelly(center: CGPoint(x: x, y: y), radius: radius, tentacleLength: 2.4 * radius,
                                      pulse: 0.5 + 0.5 * sin(phase), sway: age + Double(i) * 3, brightness: 1,
                                      tentacles: 12, seed: Double(u(1)), spin: Double(u(2)) * 6 + 0.05 * age),
                         flash: max(0, 1 - age / 1.5))
        }
    }
}
