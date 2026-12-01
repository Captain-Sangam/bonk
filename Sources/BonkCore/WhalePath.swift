import Foundation

/// The agents-screen whale's route through the real display arrangement, in global screen
/// coordinates (y up), with its pose, breaches and splashes as pure functions of the session clock.
/// Every display's window computes the same answer independently; nothing is shared between them.
public struct WhalePath: Sendable {
    /// Drawn width; the art is 1695 px wide, so 3.85 px per point.
    public static let width: CGFloat = 440
    public static let speed: CGFloat = 120
    /// The quiet gap between appearances.
    public static let pauseDuration: TimeInterval = 24
    /// Centreline height above the owning display's bottom edge; each lap varies it by up to 60 pt.
    public static let depth: CGFloat = 400
    public static let strokeRate = 0.375            // tail strokes per second
    public static let breachChance = 0.4             // per appearance
    public static let breachDuration: TimeInterval = 4.4
    public static let crashPoint = 0.68              // fraction of the breach when it lands
    public static let splashDuration: TimeInterval = 3.4

    public struct Span: Equatable, Sendable {
        public let screenIndex: Int
        public let minX: CGFloat
        public let maxX: CGFloat
        /// The owning display's bottom edge.
        public let minY: CGFloat
    }

    public struct Pose: Equatable, Sendable {
        public var center: CGPoint
        /// 1 swimming right, -1 swimming left.
        public var facing: CGFloat
        /// Nose-up angle in radians.
        public var pitch: Double
        /// Vertical scale for the roll: 1 upright, -1 on its back.
        public var roll: Double
        public var brightness: Double
        /// Body-wave phase in radians, and its amplitude scale.
        public var stroke: Double
        public var vigour: Double
    }

    public struct Splash: Equatable, Sendable {
        public let lap: Int
        public let age: TimeInterval
        public let point: CGPoint
    }

    public let spans: [Span]
    public let extent: CGFloat
    public let travelDuration: TimeInterval
    public let seed: UInt64

    public var lapPeriod: TimeInterval { travelDuration + Self.pauseDuration }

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
                spans[spans.count - 1] = Span(screenIndex: owner.offset, minX: last.minX, maxX: right, minY: last.minY)
            } else {
                spans.append(Span(screenIndex: owner.offset, minX: left, maxX: right, minY: owner.element.minY))
            }
        }
        self.spans = spans
        if let first = spans.first, let last = spans.last {
            extent = last.maxX - first.minX
            travelDuration = TimeInterval((extent + Self.width) / Self.speed)
        } else {
            extent = 0
            travelDuration = 0
        }
    }

    public func spans(for screenIndex: Int) -> [Span] {
        spans.filter { $0.screenIndex == screenIndex }
    }

    /// Whether anything centred at `x`, reaching `halfWidth` either side, lies on this display's spans.
    public func overlaps(screenIndex: Int, x: CGFloat, halfWidth: CGFloat) -> Bool {
        spans.contains { $0.screenIndex == screenIndex && x - halfWidth < $0.maxX && x + halfWidth > $0.minX }
    }

    /// Seconds into this lap at which a breach starts, if this appearance has one.
    public func breachStart(lap: Int) -> TimeInterval? {
        guard travelDuration > 0, Self.unit(seed, lap, 1) < Self.breachChance else { return nil }
        let fraction = 0.25 + 0.5 * Self.unit(seed, lap, 2)
        let crash = TimeInterval((CGFloat(fraction) * extent + Self.width / 2) / Self.speed)
        let start = crash - Self.crashPoint * Self.breachDuration
        guard start >= 0, start + Self.breachDuration <= travelDuration else { return nil }
        return start
    }

    public func pose(elapsed: TimeInterval) -> Pose? {
        guard let first = spans.first, let last = spans.last, elapsed >= 0 else { return nil }
        let lap = Int((elapsed / lapPeriod).rounded(.down))
        let phase = elapsed - Double(lap) * lapPeriod
        guard phase < travelDuration else { return nil }
        let travelled = CGFloat(phase) * Self.speed
        let forward = lap % 2 == 0
        // Alternate laps swim back the other way, mirrored about the arrangement.
        let x = forward ? first.minX - Self.width / 2 + travelled : last.maxX + Self.width / 2 - travelled
        let lane = Self.depth + CGFloat(Self.unit(seed, lap, 0) - 0.5) * 120
        let swell = 2 * Double.pi * elapsed / 8
        var pose = Pose(
            center: CGPoint(x: x, y: bottom(near: x) + lane + 14 * CGFloat(sin(swell))),
            facing: forward ? 1 : -1,
            pitch: 0.035 * cos(swell),
            roll: 1 - 0.07 * (0.5 - 0.5 * cos(2 * swell + 1)),
            brightness: 0.5,
            stroke: 2 * Double.pi * Self.strokeRate * elapsed,
            vigour: 1
        )
        if let start = breachStart(lap: lap), phase >= start, phase < start + Self.breachDuration {
            let b = (phase - start) / Self.breachDuration
            let land = Self.crashPoint
            let lift: Double
            if b < 0.42 { lift = 300 * sin(.pi / 2 * b / 0.42) }
            else if b < land { lift = 300 * cos(.pi / 2 * (b - 0.42) / (land - 0.42)) }
            else { lift = -40 * sin(.pi * (b - land) / (1 - land)) }
            pose.center.y += CGFloat(lift)
            pose.pitch += 0.95 * (Self.smooth(0, 0.3, b) - Self.smooth(0.4, land, b))
                - (b > land ? 0.12 * sin(.pi * (b - land) / (1 - land)) : 0)
            pose.roll *= cos(.pi * (Self.smooth(0.36, 0.62, b) - Self.smooth(0.72, 0.98, b)))
            pose.brightness += 0.5 * (Self.smooth(0, 0.2, b) - Self.smooth(land, 0.9, b))
            pose.vigour += 1.5 * (Self.smooth(0, 0.15, b) - Self.smooth(0.3, 0.5, b))
        }
        return pose
    }

    /// The splash after the latest landing, while it lasts. It plays on every display.
    public func splash(elapsed: TimeInterval) -> Splash? {
        guard travelDuration > 0, elapsed >= 0 else { return nil }
        let lap = Int((elapsed / lapPeriod).rounded(.down))
        guard let start = breachStart(lap: lap) else { return nil }
        let landing = Double(lap) * lapPeriod + start + Self.crashPoint * Self.breachDuration
        let age = elapsed - landing
        guard age >= 0, age < Self.splashDuration, let at = pose(elapsed: landing) else { return nil }
        return Splash(lap: lap, age: age, point: at.center)
    }

    /// The bottom edge under `x`, eased across seams between displays with different bottoms.
    private func bottom(near x: CGFloat) -> CGFloat {
        func at(_ x: CGFloat) -> CGFloat {
            (spans.first { x < $0.maxX } ?? spans[spans.count - 1]).minY
        }
        return (at(x - 150) + at(x) + at(x + 150)) / 3
    }

    /// A stable pseudo-random number in 0..<1 for this session, lap and purpose (SplitMix64).
    public static func unit(_ seed: UInt64, _ lap: Int, _ salt: Int) -> Double {
        var z = seed &+ UInt64(bitPattern: Int64(lap)) &* 0x9E37_79B9_7F4A_7C15 &+ UInt64(bitPattern: Int64(salt)) &* 0xD1B5_4A32_D192_ED03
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
