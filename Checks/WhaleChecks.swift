import BonkCore
import Foundation

enum WhaleChecks {
    static func run() throws {
        try spans()
        try userSeam()
        try neverLeavesTheEdge()
        try appearances()
        try breaches()
        print("Whale checks passed: spans, seamless global path on the user's displays, outer-edge turns, rise and dive, breach schedule, splash")
    }

    /// The user's real arrangement: an LG UltraFine (main) with the laptop to its left, tops aligned,
    /// so the laptop's bottom edge sits 721 pt higher.
    static let userFrames = [CGRect(x: 0, y: 0, width: 3_360, height: 1_890), CGRect(x: -1_800, y: 721, width: 1_800, height: 1_169)]
    private static let length = WhalePath.length

    private static func spans() throws {
        let unordered = WhalePath(frames: [CGRect(x: 0, y: 0, width: 800, height: 600), CGRect(x: -1_000, y: 100, width: 1_000, height: 700)])
        try require(unordered.spans.map(\.screenIndex) == [1, 0], "Displays must follow spatial order")
        try require(unordered.spans.map(\.minX) == [-1_000, 0] && unordered.spans.map(\.maxX) == [0, 800], "Different bottoms must keep full side-by-side spans")

        let overhang = WhalePath(frames: [CGRect(x: -560, y: 900, width: 2_560, height: 1_440), CGRect(x: 0, y: 0, width: 1_440, height: 900)])
        try require(overhang.spans.map(\.screenIndex) == [0, 1, 0], "External overhang ownership is wrong")
        try require(overhang.spans.map(\.minX) == [-560, 0, 1_440] && overhang.spans.map(\.maxX) == [0, 1_440, 2_000], "External/laptop span bounds are wrong")
        try require(overhang.spans.map(\.minY) == [900, 0, 900] && overhang.spans.map(\.maxY) == [2_340, 900, 2_340], "Spans must carry their owner's vertical range")
        try require(overhang.sharedLane == nil, "Displays with no common band have no single lane")
        let steps = stride(from: -560.0, to: 2_000, by: 1).map { overhang.lane(at: CGFloat($0)) }
        try require(zip(steps, steps.dropFirst()).allSatisfy { abs($0 - $1) < 2 } && overhang.lane(at: -560) > 1_400 && overhang.lane(at: 720) < 500,
                    "Lanes must ease between displays with no common band")

        let stacked = WhalePath(frames: [CGRect(x: 0, y: 900, width: 1_440, height: 900), CGRect(x: 0, y: 0, width: 1_440, height: 900)])
        try require(stacked.spans.allSatisfy { $0.screenIndex == 1 } && stacked.spans.count == 1, "Fully stacked upper display must own no span")

        let tied = WhalePath(frames: [CGRect(x: 0, y: 0, width: 800, height: 600), CGRect(x: 200, y: 0, width: 800, height: 600)])
        try require(tied.spans.map(\.screenIndex) == [0, 1] && tied.spans[0].maxX == 800, "Ties must prefer the lower index and merge adjacent spans")

        for empty in [WhalePath(frames: []), WhalePath(frames: [CGRect(x: 0, y: 0, width: 0, height: 900)])] {
            try require(empty.spans.isEmpty && empty.pose(elapsed: 5) == nil && empty.splash(elapsed: 5) == nil && empty.breachStart(cycle: 0) == nil,
                        "Empty and zero-extent layouts must be safe")
        }
    }

    private static func userSeam() throws {
        for seed: UInt64 in [1, 2, 3, 77] {
            let path = WhalePath(frames: userFrames, seed: seed)
            let lane = path.sharedLane ?? 0
            try require(lane > 721 + 110 && lane < 1_890 - 190, "The lane must sit in the band both displays share")
            var previous: CGPoint?
            var crossings = 0
            for step in 0..<Int(WhalePath.cycle * 3 * 120) {
                let t = Double(step) / 120
                guard let pose = path.pose(elapsed: t) else { previous = nil; continue }
                let p = WhalePath.screen(pose)
                if let q = previous {
                    // At 120 Hz, nothing moves more than a few points between frames: no step, no flutter.
                    try require(hypot(p.x - q.x, p.y - q.y) < 5, "The global position must be continuous (\(p) after \(q))")
                    if (q.x < 0) != (p.x < 0) {
                        crossings += 1
                        try require(abs(p.y - q.y) < 5, "Crossing the seam must not step in height")
                    }
                }
                if abs(p.x) < 400 { try require(p.y > 721 + 30 && p.y < 1_890 - 30 || pose.scale < 1 || pose.brightness > 0.6, "Near the seam the whale must stay inside both displays") }
                previous = p
            }
            try require(crossings > 0, "The whale must cross between the user's displays")
        }
        let path = WhalePath(frames: userFrames, seed: 1)
        let laptop = userFrames[1], lg = userFrames[0]
        guard var pose = path.pose(elapsed: 10) else { throw Failure.failed("The whale must be up 10 s into a session") }
        pose.x = -900
        try require(path.isVisible(pose, in: laptop) && !path.isVisible(pose, in: lg), "Only the display under the whale draws it")
        pose.x = 0
        try require(path.isVisible(pose, in: laptop) && path.isVisible(pose, in: lg), "A whale on the seam draws on both displays")
    }

    private static func neverLeavesTheEdge() throws {
        let layouts: [[CGRect]] = [userFrames, [CGRect(x: 0, y: 0, width: 1_512, height: 982)],
                                   [CGRect(x: 0, y: 0, width: 1_440, height: 900), CGRect(x: -1_280, y: 0, width: 1_280, height: 800), CGRect(x: 1_440, y: 0, width: 1_280, height: 800)]]
        for frames in layouts {
            let path = WhalePath(frames: frames, seed: 5)
            let minX = frames.map(\.minX).min()!, maxX = frames.map(\.maxX).max()!
            var turnedAtRight = false, turnedAtLeft = false
            var lastYaw: Double?
            for step in 0..<Int(WhalePath.cycle * 12 * 20) {
                guard let pose = path.pose(elapsed: Double(step) / 20) else { lastYaw = nil; continue }
                let reach = 0.5 * length * CGFloat(abs(cos(pose.yaw)) * pose.scale) + 20
                try require(pose.x - reach >= minX && pose.x + reach <= maxX, "The whale must never swim out through an outer edge")
                if let y = lastYaw { try require(abs(remainder(pose.yaw - y, 2 * .pi)) < 0.1, "Turns must be smooth") }
                if abs(remainder(pose.yaw - .pi / 2, 2 * .pi)) < 0.05 { turnedAtRight = turnedAtRight || abs(pose.x - path.rightLimit) < 2 }
                if abs(remainder(pose.yaw - 3 * .pi / 2, 2 * .pi)) < 0.05 { turnedAtLeft = turnedAtLeft || abs(pose.x - path.leftLimit) < 2 }
                lastYaw = pose.yaw
            }
            try require(turnedAtRight && turnedAtLeft, "The whale must turn around at both outer edges")
        }
    }

    private static func appearances() throws {
        let path = WhalePath(frames: userFrames, seed: 9)
        for k in 0..<20 {
            let start = Double(k) * WhalePath.cycle
            let up = path.visibleDuration(cycle: k)
            try require(up >= 26 && up <= 38, "Appearances must last 26-38 s")
            let out = WhalePath.riseDuration + up + WhalePath.diveDuration
            try require(WhalePath.cycle - out >= 18, "The whale must spend quiet time in the deep")
            let first = path.pose(elapsed: start)
            try require(first?.scale == WhalePath.deepScale && first?.brightness == 0, "It must rise out of the deep, small and dark")
            try require([0, Double.pi].contains(first?.yaw ?? -1), "It must rise on a straight leg")
            let last = path.pose(elapsed: start + out - 0.001)
            try require((last?.brightness ?? 1) < 0.01 && (last?.scale ?? 1) < WhalePath.deepScale + 0.01, "It must dive away, small and dark")
            try require(path.pose(elapsed: start + out + 0.001) == nil && path.pose(elapsed: start + WhalePath.cycle - 0.001) == nil, "The deep must be empty")
            let full = path.pose(elapsed: start + WhalePath.riseDuration + 0.5)
            try require(full?.scale == 1 && (full?.brightness ?? 0) > 0.5, "Between rising and diving it must be fully up")
        }
    }

    private static func breaches() throws {
        let path = WhalePath(frames: userFrames, seed: 42)
        let twin = WhalePath(frames: userFrames, seed: 42)
        let other = WhalePath(frames: userFrames, seed: 43)
        var count = 0, differs = false
        for k in 0..<400 {
            differs = differs || (path.breachStart(cycle: k) == nil) != (other.breachStart(cycle: k) == nil)
            guard let start = path.breachStart(cycle: k) else { continue }
            count += 1
            try require(twin.breachStart(cycle: k) == start, "Every window must compute the same breach")
            try require(start >= WhalePath.riseDuration && start + WhalePath.breachDuration <= WhalePath.riseDuration + path.visibleDuration(cycle: k),
                        "A breach must happen while the whale is fully up")
            guard k < 40 else { continue }
            let t0 = Double(k) * WhalePath.cycle + start
            for edge in [t0, t0 + WhalePath.breachDuration] {
                let a = path.pose(elapsed: edge - 0.0005), b = path.pose(elapsed: edge + 0.0005)
                try require(abs((a?.y ?? 0) - (b?.y ?? 9)) < 0.5 && cos((a?.roll ?? 0) - (b?.roll ?? 9)) > 0.999, "A breach must start and end without a jump")
                try require(a?.z == b?.z, "A breach must happen on a straight leg")
            }
            let apex = path.pose(elapsed: t0 + 0.42 * WhalePath.breachDuration), before = path.pose(elapsed: t0 - 0.0005)
            try require((apex?.y ?? 0) - (before?.y ?? 0) > 250, "The whale must leap at the apex")
            let landing = t0 + WhalePath.crashPoint * WhalePath.breachDuration
            try require(cos(path.pose(elapsed: landing)?.roll ?? 0) < -0.9, "It must roll onto its back by the landing")
            try require(path.splash(elapsed: landing - 0.01) == nil, "No splash before the landing")
            let splash = path.splash(elapsed: landing + 0.5)
            try require(splash?.cycle == k && abs((splash?.age ?? 0) - 0.5) < 0.000001 && splash == twin.splash(elapsed: landing + 0.5),
                        "Every display must see the same splash at the same moment")
            try require(path.splash(elapsed: landing + WhalePath.splashDuration + 0.01) == nil, "The splash must settle")
        }
        let rate = Double(count) / 400
        try require(rate > 0.3 && rate <= WhalePath.breachChance + 0.06, "Breaches must be occasional (\(rate))")
        try require(differs, "Each session must get its own breach schedule")
    }

    private static func require(_ condition: @autoclosure () -> Bool, _ message: String) throws {
        if !condition() { throw Failure.failed(message) }
    }

    private enum Failure: Error {
        case failed(String)
    }
}
