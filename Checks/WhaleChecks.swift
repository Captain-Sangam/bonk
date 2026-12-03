import BonkCore
import Foundation

enum WhaleChecks {
    static func run() throws {
        try spans()
        try userSeam()
        try neverLeavesTheEdge()
        try alwaysPresent()
        try fitsTheDisplays()
        try breaches()
        try laptopBreaches()
        try laptopBelow()
        print("Whale checks passed: spans, seamless global path on the user's displays, outer-edge turns, always present, fits at 2x, breach schedule, splash, laptop-only breaches, laptop below an external")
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
        try require(zip(steps, steps.dropFirst()).allSatisfy { abs($0 - $1) < 2 } && overhang.lane(at: -560) > 1_300 && overhang.lane(at: 720) < 1_000,
                    "Lanes must ease between displays with no common band")

        let stacked = WhalePath(frames: [CGRect(x: 0, y: 900, width: 1_440, height: 900), CGRect(x: 0, y: 0, width: 1_440, height: 900)])
        try require(stacked.spans.allSatisfy { $0.screenIndex == 1 } && stacked.spans.count == 1, "Fully stacked upper display must own no span")

        let tied = WhalePath(frames: [CGRect(x: 0, y: 0, width: 800, height: 600), CGRect(x: 200, y: 0, width: 800, height: 600)])
        try require(tied.spans.map(\.screenIndex) == [0, 1] && tied.spans[0].maxX == 800, "Ties must prefer the lower index and merge adjacent spans")

        for empty in [WhalePath(frames: []), WhalePath(frames: [CGRect(x: 0, y: 0, width: 0, height: 900)])] {
            try require(empty.spans.isEmpty && empty.pose(elapsed: 5) == nil && empty.splash(elapsed: 5) == nil && empty.breachStart(slot: 0) == nil,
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
            for step in 0..<Int(240 * 120) {
                let t = Double(step) / 120
                guard let pose = path.pose(elapsed: t) else { throw Failure.failed("The whale must never be missing") }
                let p = WhalePath.screen(pose)
                if let q = previous {
                    // At 120 Hz, nothing moves more than a few points between frames: no step, no flutter.
                    try require(hypot(p.x - q.x, p.y - q.y) < 5, "The global position must be continuous (\(p) after \(q))")
                    if (q.x < 0) != (p.x < 0) {
                        crossings += 1
                        try require(abs(p.y - q.y) < 5, "Crossing the seam must not step in height")
                    }
                }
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
            for step in 0..<Int(600 * 20) {
                guard let pose = path.pose(elapsed: Double(step) / 20) else { throw Failure.failed("The whale must never be missing") }
                let reach = 0.5 * length * CGFloat(abs(cos(pose.yaw))) + 20
                try require(pose.x - reach >= minX && pose.x + reach <= maxX, "The whale must never swim out through an outer edge")
                if let y = lastYaw { try require(abs(remainder(pose.yaw - y, 2 * .pi)) < 0.1, "Turns must be smooth") }
                if abs(remainder(pose.yaw - .pi / 2, 2 * .pi)) < 0.05 { turnedAtRight = turnedAtRight || abs(pose.x - path.rightLimit) < 2 }
                if abs(remainder(pose.yaw - 3 * .pi / 2, 2 * .pi)) < 0.05 { turnedAtLeft = turnedAtLeft || abs(pose.x - path.leftLimit) < 2 }
                lastYaw = pose.yaw
            }
            try require(turnedAtRight && turnedAtLeft, "The whale must turn around at both outer edges")
        }
    }

    private static func alwaysPresent() throws {
        try require(WhalePath.length >= 846, "The whale is drawn at twice its first 3D size")
        for (frames, seed) in [(userFrames, UInt64(9)), ([CGRect(x: 0, y: 0, width: 1_512, height: 982)], 4)] {
            let path = WhalePath(frames: frames, seed: seed)
            for step in 0..<Int(900 * 4) {
                let t = Double(step) / 4
                guard let pose = path.pose(elapsed: t) else { throw Failure.failed("No gaps: the whale must always be there") }
                try require(frames.contains { path.isVisible(pose, in: $0) }, "The whale must always be on some display")
                if t > WhalePath.fadeIn { try require(pose.brightness > 0.6, "After fading in, the whale must stay lit") }
            }
            try require(path.pose(elapsed: 0)?.brightness == 0 && (path.pose(elapsed: WhalePath.fadeIn)?.brightness ?? 0) > 0.6, "It fades in at the session start")
        }
    }

    private static func fitsTheDisplays() throws {
        // On the user's displays the whale, breaches included, stays inside the band both share,
        // so it is whole wherever it crosses the seam and the leap stays on screen.
        for seed: UInt64 in [1, 2, 3, 9, 42] {
            let path = WhalePath(frames: userFrames, seed: seed)
            try require(path.leapLift > 0, "There must be room to breach on the user's displays")
            var breached = false
            for step in 0..<Int(600 * 8) {
                let t = Double(step) / 8
                guard let pose = path.pose(elapsed: t) else { continue }
                let b = WhalePath.screenBounds(pose)
                try require(b.minY >= 721 && b.maxY <= 1_890, "At 2x the whale must fit the shared band (\(b.minY)...\(b.maxY) at \(t) s)")
                try require(b.minX >= -1_800 && b.maxX <= 3_360, "At 2x the whale must stay inside the outer edges")
                breached = breached || pose.roll > 1
            }
            try require(breached, "A ten-minute session must include a breach")
        }
    }

    private static func breaches() throws {
        let path = WhalePath(frames: userFrames, seed: 42)
        let twin = WhalePath(frames: userFrames, seed: 42)
        let other = WhalePath(frames: userFrames, seed: 43)
        var count = 0, differs = false
        for k in 0..<400 {
            differs = differs || (path.breachStart(slot: k) == nil) != (other.breachStart(slot: k) == nil)
            guard let t0 = path.breachStart(slot: k) else { continue }
            count += 1
            try require(twin.breachStart(slot: k) == t0, "Every window must compute the same breach")
            try require(t0 >= Double(k) * WhalePath.breachSlot && t0 + path.breachDuration <= Double(k + 1) * WhalePath.breachSlot,
                        "A breach must fit inside its slot")
            guard k < 40 else { continue }
            for edge in [t0, t0 + path.breachDuration] {
                let a = path.pose(elapsed: edge - 0.0005), b = path.pose(elapsed: edge + 0.0005)
                try require(abs((a?.y ?? 0) - (b?.y ?? 9)) < 0.5 && cos((a?.roll ?? 0) - (b?.roll ?? 9)) > 0.999, "A breach must start and end without a jump")
                try require(a?.z == b?.z, "A breach must happen on a straight leg")
            }
            let apex = path.pose(elapsed: t0 + 0.42 * path.breachDuration), before = path.pose(elapsed: t0 - 0.0005)
            try require((apex?.y ?? 0) - (before?.y ?? 0) > 0.7 * path.leapLift, "The whale must leap at the apex")
            let landing = t0 + WhalePath.crashPoint * path.breachDuration
            try require(cos(path.pose(elapsed: landing)?.roll ?? 0) < -0.9, "It must roll onto its back by the landing")
            try require(path.splash(elapsed: landing - 0.01) == nil, "No splash before the landing")
            let splash = path.splash(elapsed: landing + 0.5)
            try require(splash?.slot == k && abs((splash?.age ?? 0) - 0.5) < 0.000001 && splash == twin.splash(elapsed: landing + 0.5),
                        "Every display must see the same splash at the same moment")
            try require(path.splash(elapsed: landing + WhalePath.splashDuration + 0.01) == nil, "The splash must settle")
        }
        let rate = Double(count) / 400
        try require(rate > 0.25 && rate <= WhalePath.breachChance + 0.06, "Breaches must be occasional (\(rate))")
        try require(differs, "Each session must get its own breach schedule")
    }

    /// A MacBook on its own has short straight legs, so its breaches are shorter, but they still
    /// happen within ten minutes and the leap stays below the top edge.
    private static func laptopBreaches() throws {
        for frame in [CGRect(x: 0, y: 0, width: 1_512, height: 982), CGRect(x: 0, y: 0, width: 1_280, height: 800)] {
            for seed: UInt64 in [1, 2, 3] {
                let path = WhalePath(frames: [frame], seed: seed)
                try require(path.breachDuration >= WhalePath.shortestBreach && path.breachDuration < WhalePath.longestBreach,
                            "A short leg must get a shorter breach (\(path.breachDuration) s)")
                var count = 0
                for k in 0..<14 {
                    guard let t0 = path.breachStart(slot: k), t0 + path.breachDuration <= 600 else { continue }
                    count += 1
                    for step in 0...20 {
                        guard let pose = path.pose(elapsed: t0 + Double(step) / 20 * path.breachDuration) else { throw Failure.failed("The whale must never be missing") }
                        let b = WhalePath.screenBounds(pose)
                        try require(b.maxY <= frame.maxY && b.minX >= frame.minX && b.maxX <= frame.maxX,
                                    "A laptop breach must stay on screen (\(b) at \(frame.size))")
                    }
                }
                try require(count > 0, "A ten-minute session on a \(frame.width) display must include a breach")
            }
        }
    }

    /// An external display above a centred laptop, sharing no vertical band: the lane eases down
    /// no steeper than 0.6, the whale noses down and up along it, and every drawn point, flippers
    /// included, stays on one of the two displays.
    private static func laptopBelow() throws {
        let external = CGRect(x: 0, y: 0, width: 3_360, height: 1_890), laptop = CGRect(x: 816, y: -1_117, width: 1_728, height: 1_117)
        for seed: UInt64 in [1, 2] {
            let path = WhalePath(frames: [external, laptop], seed: seed)
            try require(path.sharedLane == nil, "These displays share no band")
            try require(stride(from: 0.0, through: 3_360, by: 4).allSatisfy { abs(path.slope(at: CGFloat($0))) <= 0.601 }, "The lane must be no steeper than 0.6")
            var noseDown = false, noseUp = false
            for step in 0..<Int(600 * 4) {
                guard let pose = path.pose(elapsed: Double(step) / 4) else { throw Failure.failed("The whale must never be missing") }
                try require(WhalePath.screenPoints(pose).allSatisfy { external.contains($0) || laptop.contains($0) },
                            "The flippers must stay on the displays (whale at \(pose.x), \(pose.y))")
                // The lane's climb in the direction of travel.
                let climb = Double(path.slope(at: pose.x)) * cos(pose.yaw)
                if climb < -0.3 { try require(pose.pitch < -0.2, "Going down the lane, the whale must nose down"); noseDown = true }
                if climb > 0.3 { try require(pose.pitch > 0.2, "Going up the lane, the whale must nose up"); noseUp = true }
            }
            try require(noseDown && noseUp, "The whale must follow the lane's slope")
        }
    }

    private static func require(_ condition: @autoclosure () -> Bool, _ message: String) throws {
        if !condition() { throw Failure.failed(message) }
    }

    private enum Failure: Error {
        case failed(String)
    }
}
