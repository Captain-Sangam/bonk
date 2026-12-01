import Foundation

/// The agents-screen whale's swim as one path in global screen coordinates (y up), with its pose,
/// breaches and splashes as pure functions of the session clock. Every display's window computes
/// the same answer independently and draws the part that falls inside its own frame, like one
/// real object seen through several windows. Nothing differs per window.
public struct WhalePath: Sendable {
    /// Drawn length, fluke tip to snout.
    public static let length: CGFloat = 423
    public static let speed: CGFloat = 120
    /// The camera looks down slightly, so the back, the flukes and the far side of a turn read in 3D.
    public static let elevation = 0.24
    /// One appearance and the quiet time in the deep after it.
    public static let cycle: TimeInterval = 64
    public static let riseDuration: TimeInterval = 3.5
    public static let diveDuration: TimeInterval = 4
    public static let deepScale = 0.45
    public static let deepDrop: CGFloat = 260
    public static let strokeRate = 0.375             // tail strokes per second
    public static let breachChance = 0.45            // per appearance
    public static let breachDuration: TimeInterval = 4.4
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
        /// Smaller in the deep.
        public var scale: Double
        public var brightness: Double
        /// Body-wave phase in radians, and its amplitude scale.
        public var stroke: Double
        public var vigour: Double
    }

    public struct Splash: Equatable, Sendable {
        public let cycle: Int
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
    /// Screen-space height of the lane when every display shares a band; nil when they do not.
    public let sharedLane: CGFloat?
    private let laneJitter: CGFloat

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
        leftLimit = minX + 0.36 * Self.length
        rightLimit = max(leftLimit, maxX - 0.36 * Self.length)
        turnRadius = min(160, max(40, (rightLimit - leftLimit) / 5))
        straight = max(0, rightLimit - leftLimit - 2 * turnRadius)
        // One band every display along the path shares, clear of the whale above and below.
        let low = spans.map { $0.minY + 110 }.max() ?? 0
        let high = spans.map { $0.maxY - 190 }.min() ?? 0
        sharedLane = high > low ? low + 0.42 * (high - low) : nil
        laneJitter = high > low ? min(140, (high - low) / 3) : 0
    }

    // MARK: Path

    /// Screen-space lane height at x: one global height when the displays share a band; otherwise
    /// each display's own middle band, eased smoothly around every seam over at least 560 pt.
    public func lane(at x: CGFloat) -> CGFloat {
        if let sharedLane { return sharedLane }
        guard !spans.isEmpty else { return 0 }
        func target(_ span: Span) -> CGFloat { (span.minY + span.maxY) / 2 - 40 }
        var value = target(spans[0])
        for (a, b) in zip(spans, spans.dropFirst()) {
            let reach = max(280, 0.6 * Double(abs(target(b) - target(a))))
            let k = CGFloat(Self.smooth(-reach, reach, Double(x - b.minX)))
            value += k * (target(b) - target(a))
        }
        return value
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

    private func isStraight(_ s: CGFloat) -> Bool {
        let l = loopLength
        guard l > 0 else { return false }
        var d = s.truncatingRemainder(dividingBy: l)
        if d < 0 { d += l }
        return d < straight || (d >= straight + .pi * turnRadius && d < 2 * straight + .pi * turnRadius)
    }

    // MARK: Appearances

    /// Seconds the whale stays up in this cycle, between rising and diving.
    public func visibleDuration(cycle: Int) -> TimeInterval { 26 + 12 * Self.unit(seed, cycle, 1) }

    /// Loop distance where this appearance starts, always on a straight leg.
    func startDistance(cycle: Int) -> CGFloat {
        let room = max(0, straight - CGFloat(Self.riseDuration) * Self.speed)
        let far = Self.unit(seed, cycle, 2) < 0.5
        return (far ? straight + .pi * turnRadius : 0) + room * CGFloat(Self.unit(seed, cycle, 3))
    }

    /// Seconds into the cycle at which a breach starts, if this appearance has one. It always
    /// happens on a straight leg, while the whale is fully up.
    public func breachStart(cycle: Int) -> TimeInterval? {
        guard !spans.isEmpty, Self.unit(seed, cycle, 9) < Self.breachChance else { return nil }
        let room = visibleDuration(cycle: cycle) - Self.breachDuration - 3
        guard room > 0 else { return nil }
        let start = startDistance(cycle: cycle)
        for attempt in 0..<6 {
            let t = Self.riseDuration + 1.5 + room * Self.unit(seed, cycle, 10 + attempt)
            let a = start + Self.speed * CGFloat(t), b = start + Self.speed * CGFloat(t + Self.breachDuration)
            if isStraight(a), isStraight(b), onLoop(a).z == onLoop(b).z { return t }
        }
        return nil
    }

    public func pose(elapsed: TimeInterval) -> Pose? {
        guard !spans.isEmpty, elapsed >= 0 else { return nil }
        let k = Int((elapsed / Self.cycle).rounded(.down))
        let c = elapsed - Double(k) * Self.cycle
        let up = Self.riseDuration, down = up + visibleDuration(cycle: k)
        guard c < down + Self.diveDuration else { return nil }  // in the deep

        let place = onLoop(startDistance(cycle: k) + Self.speed * CGFloat(c))
        let e = Self.elevation
        let swell = 2 * Double.pi * elapsed / 8
        let laneY = lane(at: place.x) + CGFloat(Self.unit(seed, k, 4) - 0.5) * laneJitter
        var pose = Pose(
            x: place.x,
            y: (laneY - turnRadius * CGFloat(sin(e))) / CGFloat(cos(e)) + 14 * CGFloat(sin(swell)),
            z: place.z,
            yaw: place.yaw,
            pitch: 0.035 * cos(swell),
            roll: 0.06 * sin(swell + 1),
            scale: 1,
            brightness: 0.68,
            stroke: 2 * Double.pi * Self.strokeRate * elapsed,
            vigour: 1
        )
        if c < up {  // rising out of the deep
            let q = Self.smooth(0, 1, c / up)
            pose.scale = Self.deepScale + (1 - Self.deepScale) * q
            pose.brightness *= q
            pose.y -= Self.deepDrop * CGFloat((1 - q) * (1 - q))
            pose.pitch += 0.35 * (1 - q)
        } else if c > down {  // diving into the deep
            let q = Self.smooth(0, 1, (c - down) / Self.diveDuration)
            pose.scale = 1 - (1 - Self.deepScale) * q
            pose.brightness *= 1 - q
            pose.y -= Self.deepDrop * CGFloat(q * q)
            pose.pitch -= 0.45 * Self.smooth(0, 0.4, q)
        }
        if let start = breachStart(cycle: k), c >= start, c < start + Self.breachDuration {
            let b = (c - start) / Self.breachDuration
            let land = Self.crashPoint
            let lift: Double
            if b < 0.42 { lift = 300 * sin(.pi / 2 * b / 0.42) }
            else if b < land { lift = 300 * cos(.pi / 2 * (b - 0.42) / (land - 0.42)) }
            else { lift = -40 * sin(.pi * (b - land) / (1 - land)) }
            pose.y += CGFloat(lift)
            pose.pitch += 0.95 * (Self.smooth(0, 0.3, b) - Self.smooth(0.4, land, b))
                - (b > land ? 0.12 * sin(.pi * (b - land) / (1 - land)) : 0)
            // A full barrel roll about the long axis: onto its back by the landing, upright again under water.
            pose.roll += .pi * (Self.smooth(0.3, 0.66, b) + Self.smooth(0.72, 0.98, b))
            pose.brightness += 0.4 * (Self.smooth(0, 0.2, b) - Self.smooth(land, 0.9, b))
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
        let p = Self.screen(pose), reach = 0.62 * Self.length * CGFloat(pose.scale)
        return frame.insetBy(dx: -reach, dy: -reach).contains(p)
    }

    /// The splash after the latest landing, while it lasts. It plays on every display.
    public func splash(elapsed: TimeInterval) -> Splash? {
        guard !spans.isEmpty, elapsed >= 0 else { return nil }
        let k = Int((elapsed / Self.cycle).rounded(.down))
        guard let start = breachStart(cycle: k) else { return nil }
        let landing = Double(k) * Self.cycle + start + Self.crashPoint * Self.breachDuration
        let age = elapsed - landing
        guard age >= 0, age < Self.splashDuration, let at = pose(elapsed: landing) else { return nil }
        return Splash(cycle: k, age: age, point: Self.screen(at))
    }

    /// A stable pseudo-random number in 0..<1 for this session, cycle and purpose (SplitMix64).
    public static func unit(_ seed: UInt64, _ cycle: Int, _ salt: Int) -> Double {
        var z = seed &+ UInt64(bitPattern: Int64(cycle)) &* 0x9E37_79B9_7F4A_7C15 &+ UInt64(bitPattern: Int64(salt)) &* 0xD1B5_4A32_D192_ED03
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
