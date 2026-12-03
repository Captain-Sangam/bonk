import Foundation

/// The agents-screen whale's swim as one path in global screen coordinates (y up), with its pose,
/// breaches and splashes as pure functions of the session clock. Every display's window computes
/// the same answer independently and draws the part that falls inside its own frame, like one
/// real object seen through several windows. Nothing differs per window. The whale is always
/// there: it loops right along the near leg, turns in 3D, and swims back left along the far leg.
public struct WhalePath: Sendable {
    /// Drawn length, fluke tip to snout.
    public static let length: CGFloat = 846
    public static let speed: CGFloat = 140
    /// The camera looks down slightly, so the back, the flukes and the far side of a turn read in 3D.
    public static let elevation = 0.24
    /// The whale fades in over the first seconds of a session.
    public static let fadeIn: TimeInterval = 2
    public static let strokeRate = 0.3               // tail strokes per second
    /// Breaches are scheduled per time slot: at most one per slot, with this chance.
    public static let breachSlot: TimeInterval = 45
    public static let breachChance = 0.5
    /// A breach lasts this long where a straight leg has room, and less on shorter legs, down to
    /// `shortestBreach`; below that the arrangement has no breaches.
    public static let longestBreach: TimeInterval = 5
    public static let shortestBreach: TimeInterval = 2.5
    /// Highest nose-up angle in a breach, which with the lift sets how much room it needs above.
    public static let breachPitch = 0.8
    public static let crashPoint = 0.68              // fraction of the breach when it lands
    public static let splashDuration: TimeInterval = 3.4

    public struct Span: Equatable, Sendable {
        public let screenIndex: Int
        public let minX: CGFloat
        public let maxX: CGFloat
        /// The owning display's bottom and top edges.
        public let minY: CGFloat
        public let maxY: CGFloat
    }

    public struct Pose: Equatable, Sendable {
        /// World position: x across the arrangement, y up, z toward the viewer.
        public var x: CGFloat
        public var y: CGFloat
        public var z: CGFloat
        /// Heading about the vertical axis: 0 swims right, pi swims left, pi/2 swims away.
        public var yaw: Double
        /// Nose-up angle and roll about the long axis (pi is on its back).
        public var pitch: Double
        public var roll: Double
        public var brightness: Double
        /// Body-wave phase in radians, and its amplitude scale.
        public var stroke: Double
        public var vigour: Double
    }

    public struct Splash: Equatable, Sendable {
        public let slot: Int
        public let age: TimeInterval
        public let point: CGPoint
    }

    public let spans: [Span]
    public let seed: UInt64
    /// The swim loop: straight legs joined by turns of `turnRadius` that stay inside the
    /// arrangement's outer edges, so the whale never leaves through them.
    public let leftLimit: CGFloat
    public let rightLimit: CGFloat
    public let turnRadius: CGFloat
    public let straight: CGFloat
    /// How long a breach lasts here: the whole leap fits on one straight leg with 40 pt to spare.
    /// It depends only on the geometry, so every window computes the same one; 0 means no breaches.
    public let breachDuration: TimeInterval
    /// Screen-space height of the lane when every display shares a band; nil when they do not.
    public let sharedLane: CGFloat?
    /// How far the lane drifts up and down over minutes, within the band.
    private let laneSway: CGFloat
    /// How high a breach lifts the whale, so the leap stays below the lowest top edge; 0 means no breaches.
    public let leapLift: CGFloat

    public var loopLength: CGFloat { 2 * straight + 2 * .pi * turnRadius }

    public init(frames: [CGRect], seed: UInt64 = 0) {
        self.seed = seed
        let screens = frames.enumerated().filter { $0.element.width > 0 && $0.element.height > 0 }
        let edges = Set(screens.flatMap { [$0.element.minX, $0.element.maxX] }).sorted()
        var spans: [Span] = []
        for (left, right) in zip(edges, edges.dropFirst()) {
            let owner = screens
                .filter { $0.element.minX <= left && $0.element.maxX >= right }
                .min {
                    $0.element.minY == $1.element.minY
                        ? $0.offset < $1.offset
                        : $0.element.minY < $1.element.minY
                }
            guard let owner else { continue }
            if let last = spans.last, last.screenIndex == owner.offset, last.maxX == left {
                spans[spans.count - 1] = Span(screenIndex: owner.offset, minX: last.minX, maxX: right, minY: last.minY, maxY: last.maxY)
            } else {
                spans.append(Span(screenIndex: owner.offset, minX: left, maxX: right, minY: owner.element.minY, maxY: owner.element.maxY))
            }
        }
        self.spans = spans
        let minX = spans.first?.minX ?? 0, maxX = spans.last?.maxX ?? 0
        let length = Self.length
        leftLimit = minX + 0.36 * length
        rightLimit = max(leftLimit, maxX - 0.36 * length)
        turnRadius = min(0.38 * length, max(40, (rightLimit - leftLimit) / 5))
        straight = max(0, rightLimit - leftLimit - 2 * turnRadius)
        let fit = min(Self.longestBreach, Double(straight - 40) / Double(Self.speed))
        breachDuration = fit >= Self.shortestBreach ? fit : 0
        // Room the whale needs around its lane: flippers hang about 0.2 lengths below the centre and
        // the back rises about 0.14 above; the far leg sits higher and the near leg lower by r sin e.
        let legs = turnRadius * CGFloat(sin(Self.elevation)) + 0.02 * length + 20
        let below = 0.2 * length + legs, above = 0.14 * length + legs
        let leapReach = 0.5 * length * CGFloat(sin(Self.breachPitch)) + 70   // snout above centre at the apex, with headroom
        let wantedLift = 0.24 * length
        // One band every display along the path shares: low enough to leave room for the leap.
        let low = spans.map { $0.minY + below }.max() ?? 0
        let top = spans.map(\.maxY).min() ?? 0
        let high = min(top - above, top - leapReach - wantedLift)
        if high > low {
            sharedLane = (low + high) / 2
            laneSway = 0.3 * (high - low)
        } else if top - above > low {
            sharedLane = low          // no room for a full leap: keep the swim inside, lift less
            laneSway = 0
        } else {
            sharedLane = nil
            laneSway = 0
        }
        // The leap rises as far as the lowest top edge allows, up to a quarter of a length.
        let lift: CGFloat
        if let lane = sharedLane {
            lift = top - (lane + laneSway) - leapReach
        } else {
            lift = spans.map { $0.maxY - ($0.minY + $0.maxY) / 2 + 40 - leapReach }.min() ?? 0
        }
        leapLift = min(wantedLift, max(0, lift)) >= 0.08 * length ? min(wantedLift, max(0, lift)) : 0
    }

    // MARK: Path

    /// Screen-space lane height at x: one global height when the displays share a band; otherwise
    /// each display's own middle band, eased smoothly around every seam over at least 560 pt and
    /// wide enough that the lane is never steeper than 0.6. Each ease is centred 0.2 lengths inside
    /// the lower display, so the flippers clear the higher display's bottom edge at the corner.
    public func lane(at x: CGFloat) -> CGFloat {
        if let sharedLane { return sharedLane }
        guard !spans.isEmpty else { return 0 }
        func target(_ span: Span) -> CGFloat { (span.minY + span.maxY) / 2 - 40 }
        var value = target(spans[0])
        for (a, b) in zip(spans, spans.dropFirst()) {
            let reach = max(280, 1.25 * Double(abs(target(b) - target(a))))
            let centre = Double(b.minX) + (target(b) < target(a) ? 0.2 : -0.2) * Double(Self.length)
            let k = CGFloat(Self.smooth(-reach, reach, Double(x) - centre))
            value += k * (target(b) - target(a))
        }
        return value
    }

    /// Screen-space rise of the lane per point of x.
    public func slope(at x: CGFloat) -> CGFloat {
        (lane(at: x + 1) - lane(at: x - 1)) / 2
    }

    /// Position and heading at loop distance s: right along the near leg, a turn away into the
    /// screen, left along the far leg, and a turn back toward the viewer.
    func onLoop(_ s: CGFloat) -> (x: CGFloat, z: CGFloat, yaw: Double) {
        let r = turnRadius, ls = straight, l = loopLength
        guard l > 0 else { return (leftLimit, 0, 0) }
        var d = s.truncatingRemainder(dividingBy: l)
        if d < 0 { d += l }
        if d < ls { return (leftLimit + r + d, 0, 0) }
        d -= ls
        if d < .pi * r {
            let a = Double(d / r)
            return (rightLimit - r + r * CGFloat(sin(a)), -r + r * CGFloat(cos(a)), a)
        }
        d -= .pi * r
        if d < ls { return (rightLimit - r - d, -2 * r, .pi) }
        d -= ls
        let a = Double(d / r)
        return (leftLimit + r - r * CGFloat(sin(a)), -r - r * CGFloat(cos(a)), .pi + a)
    }

    // MARK: Swim and breaches

    /// Loop distance at the session start: somewhere on a straight leg, seeded per session.
    var startDistance: CGFloat {
        let far = Self.unit(seed, 0, 2) < 0.5
        return (far ? straight + .pi * turnRadius : 0) + straight * CGFloat(Self.unit(seed, 0, 3))
    }

    /// Session time at which this slot's breach starts, if it has one. A breach always happens on
    /// a straight leg and fits inside its slot: the start is a seeded point in the windows where it can.
    public func breachStart(slot: Int) -> TimeInterval? {
        guard !spans.isEmpty, leapLift > 0, breachDuration > 0, Self.unit(seed, slot, 9) < Self.breachChance else { return nil }
        let lo = max(Double(slot) * Self.breachSlot + 2, Self.fadeIn + 2)
        let hi = Double(slot + 1) * Self.breachSlot - 2 - breachDuration
        // A straight leg starts every half loop; a breach can start in its first `width` seconds,
        // kept 1 pt clear of either turn.
        let v = Double(Self.speed), period = Double(loopLength) / 2 / v
        let width = (Double(straight) - 2) / v - breachDuration
        var start = (1 - Double(startDistance)) / v
        start += ((lo - width - start) / period).rounded(.up) * period
        var windows: [(from: Double, to: Double)] = []
        while start <= hi {
            let from = max(lo, start), to = min(hi, start + width)
            if from < to { windows.append((from, to)) }
            start += period
        }
        var pick = windows.reduce(0) { $0 + $1.to - $1.from } * Self.unit(seed, slot, 10)
        for w in windows {
            if pick < w.to - w.from {
                // The leap room is measured from the displays' middles, so no breach on a steep stretch of lane.
                let t = w.from + pick
                let level = (0...8).allSatisfy { k in
                    abs(slope(at: onLoop(startDistance + Self.speed * CGFloat(t + breachDuration * Double(k) / 8)).x)) <= 0.2
                }
                return level ? t : nil
            }
            pick -= w.to - w.from
        }
        return nil
    }

    public func pose(elapsed: TimeInterval) -> Pose? {
        guard !spans.isEmpty, elapsed >= 0 else { return nil }
        let place = onLoop(startDistance + Self.speed * CGFloat(elapsed))
        let e = Self.elevation
        let swell = 2 * Double.pi * elapsed / 8
        let drift = laneSway * CGFloat(sin(2 * .pi * elapsed / 173 + Self.unit(seed, 0, 4) * 6.28))
        let laneY = lane(at: place.x) + drift
        var pose = Pose(
            x: place.x,
            y: (laneY - turnRadius * CGFloat(sin(e))) / CGFloat(cos(e)) + 0.02 * Self.length * CGFloat(sin(swell)),
            z: place.z,
            yaw: place.yaw,
            // Nose down and up along the lane: its world-space climb in the direction of travel.
            pitch: 0.035 * cos(swell) + atan(Double(slope(at: place.x)) * cos(place.yaw) / cos(e)),
            roll: 0.06 * sin(swell + 1),
            brightness: 0.68 * Self.smooth(0, Self.fadeIn, elapsed),
            stroke: 2 * Double.pi * Self.strokeRate * elapsed,
            vigour: 1
        )
        let slot = Int((elapsed / Self.breachSlot).rounded(.down))
        if let start = breachStart(slot: slot), elapsed >= start, elapsed < start + breachDuration {
            let b = (elapsed - start) / breachDuration
            let land = Self.crashPoint
            let lift: Double
            if b < 0.42 { lift = sin(.pi / 2 * b / 0.42) }
            else if b < land { lift = cos(.pi / 2 * (b - 0.42) / (land - 0.42)) }
            else { lift = -0.15 * sin(.pi * (b - land) / (1 - land)) }
            pose.y += CGFloat(lift) * leapLift
            pose.pitch += Self.breachPitch * (Self.smooth(0, 0.3, b) - Self.smooth(0.4, land, b))
                - (b > land ? 0.12 * sin(.pi * (b - land) / (1 - land)) : 0)
            // A full barrel roll about the long axis: onto its back by the landing, upright again under water.
            pose.roll += .pi * (Self.smooth(0.3, 0.66, b) + Self.smooth(0.72, 0.98, b))
            pose.brightness += 0.3 * (Self.smooth(0, 0.2, b) - Self.smooth(land, 0.9, b))
            pose.vigour += 1.5 * (Self.smooth(0, 0.15, b) - Self.smooth(0.3, 0.5, b))
        }
        return pose
    }

    /// Where a pose's centre lands on the screen, in global coordinates (y up).
    public static func screen(_ pose: Pose) -> CGPoint {
        CGPoint(x: pose.x, y: pose.y * CGFloat(cos(elevation)) - pose.z * CGFloat(sin(elevation)))
    }

    /// Whether any of the whale can fall inside this display's frame.
    public func isVisible(_ pose: Pose, in frame: CGRect) -> Bool {
        let p = Self.screen(pose), reach = 0.62 * Self.length
        return frame.insetBy(dx: -reach, dy: -reach).contains(p)
    }

    /// The splash after the latest landing, while it lasts. It plays on every display.
    public func splash(elapsed: TimeInterval) -> Splash? {
        guard !spans.isEmpty, elapsed >= 0 else { return nil }
        let slot = Int((elapsed / Self.breachSlot).rounded(.down))
        for k in [slot, slot - 1] where k >= 0 {
            guard let start = breachStart(slot: k) else { continue }
            let landing = start + Self.crashPoint * breachDuration
            let age = elapsed - landing
            if age >= 0, age < Self.splashDuration, let at = pose(elapsed: landing) {
                return Splash(slot: k, age: age, point: Self.screen(at))
            }
        }
        return nil
    }

    /// A stable pseudo-random number in 0..<1 for this session, index and purpose (SplitMix64).
    public static func unit(_ seed: UInt64, _ index: Int, _ salt: Int) -> Double {
        var z = seed &+ UInt64(bitPattern: Int64(index)) &* 0x9E37_79B9_7F4A_7C15 &+ UInt64(bitPattern: Int64(salt)) &* 0xD1B5_4A32_D192_ED03
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        z ^= z >> 31
        return Double(z >> 11) / Double(1 << 53)
    }

    static func smooth(_ a: Double, _ b: Double, _ x: Double) -> Double {
        let k = min(max((x - a) / (b - a), 0), 1)
        return k * k * (3 - 2 * k)
    }
}
