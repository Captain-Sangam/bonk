import AppKit
import BonkCore
import Foundation

enum WhaleChecks {
    static func run() throws {
        try pathGeometry()
        try swimming()
        try breaches()
        try bundledArt()
        print("Whale checks passed: display spans, seams, gaps, laps, direction, depth, breach schedule, splash, bundled art")
    }

    private static let width = WhalePath.width

    private static func pathGeometry() throws {
        let unordered = WhalePath(frames: [
            CGRect(x: 0, y: 0, width: 800, height: 600),
            CGRect(x: -1_000, y: 100, width: 1_000, height: 700)
        ])
        try require(unordered.spans.map(\.screenIndex) == [1, 0], "Displays must follow spatial order")
        try require(unordered.pose(elapsed: 0)?.center.x == -1_000 - width / 2, "The swim must start left of the leftmost display")
        try require(unordered.overlaps(screenIndex: 1, x: -1_000 - width / 2 + 10, halfWidth: width / 2), "Leftmost display must be reached first")
        try require(!unordered.overlaps(screenIndex: 0, x: -1_000 - width / 2 + 10, halfWidth: width / 2), "Primary display must not be reached first")
        try require(unordered.spans.map(\.minX) == [-1_000, 0] && unordered.spans.map(\.maxX) == [0, 800], "Different bottoms must keep full side-by-side spans")
        try require(unordered.overlaps(screenIndex: 0, x: 0, halfWidth: width / 2) && unordered.overlaps(screenIndex: 1, x: 0, halfWidth: width / 2), "A seam must draw on both displays")

        let overhang = WhalePath(frames: [
            CGRect(x: -560, y: 900, width: 2_560, height: 1_440),
            CGRect(x: 0, y: 0, width: 1_440, height: 900)
        ])
        try require(overhang.spans.map(\.screenIndex) == [0, 1, 0], "External overhang ownership is wrong")
        try require(overhang.spans.map(\.minX) == [-560, 0, 1_440] && overhang.spans.map(\.maxX) == [0, 1_440, 2_000], "External/laptop span bounds are wrong")
        try require(overhang.spans.map(\.minY) == [900, 0, 900], "Spans must carry their owner's bottom edge")
        try require(overhang.spans(for: 0).count == 2, "Overhanging display needs two masks")
        let end = overhang.pose(elapsed: overhang.travelDuration - 0.001)?.center.x ?? 0
        try require(abs(end - (2_000 + width / 2 - 0.001 * WhalePath.speed)) < 0.001, "The swim must end past the external's right edge")

        let stacked = WhalePath(frames: [
            CGRect(x: 0, y: 900, width: 1_440, height: 900),
            CGRect(x: 0, y: 0, width: 1_440, height: 900)
        ])
        try require(stacked.spans(for: 0).isEmpty && stacked.spans(for: 1).count == 1, "Fully stacked upper display must own no span")

        let tied = WhalePath(frames: [
            CGRect(x: 0, y: 0, width: 800, height: 600),
            CGRect(x: 200, y: 0, width: 800, height: 600)
        ])
        try require(tied.spans.map(\.screenIndex) == [0, 1] && tied.spans[0].maxX == 800, "Ties must prefer the lower index and merge adjacent spans")

        let gap = WhalePath(frames: [
            CGRect(x: 0, y: 0, width: 500, height: 600),
            CGRect(x: 1_000, y: 0, width: 500, height: 600)
        ])
        let atGap = TimeInterval((750 + width / 2) / WhalePath.speed)
        try require(abs((gap.pose(elapsed: atGap)?.center.x ?? 0) - 750) < 0.001, "A gap must be crossed at the swim speed")
        try require(!gap.overlaps(screenIndex: 0, x: 750, halfWidth: 200) && !gap.overlaps(screenIndex: 1, x: 750, halfWidth: 200), "A gap must have no owner")

        for empty in [WhalePath(frames: []), WhalePath(frames: [CGRect(x: 0, y: 0, width: 0, height: 900)])] {
            try require(empty.spans.isEmpty && empty.extent == 0 && empty.pose(elapsed: 0) == nil && empty.splash(elapsed: 5) == nil
                        && empty.breachStart(lap: 0) == nil && empty.lapPeriod > 0, "Empty and zero-extent layouts must be safe")
        }
    }

    private static func swimming() throws {
        let path = WhalePath(frames: [CGRect(x: 0, y: 0, width: 1_000, height: 800)], seed: 7)
        try require(abs(path.lapPeriod - (Double((1_000 + width) / WhalePath.speed) + WhalePath.pauseDuration)) < 0.000001, "Lap period is wrong")
        try require(WhalePath.pauseDuration >= 10, "The whale must leave quiet gaps between appearances")
        try require(path.pose(elapsed: path.travelDuration) == nil && path.pose(elapsed: path.lapPeriod - 0.001) == nil, "The pause must be empty")
        try require(path.pose(elapsed: -1) == nil, "Negative time must be safe")
        let forward = path.pose(elapsed: 0), back = path.pose(elapsed: path.lapPeriod)
        try require(forward?.facing == 1 && back?.facing == -1, "Laps must alternate direction")
        try require(back?.center.x == 1_000 + width / 2, "A returning lap must start past the right edge")
        for step in stride(from: 0.0, to: path.travelDuration, by: 0.5) where path.breachStart(lap: 0) == nil {
            let y = path.pose(elapsed: step)?.center.y ?? 0
            try require(y > WhalePath.depth - 60 - 15 && y < WhalePath.depth + 60 + 15, "Swimming must stay in its lane")
        }

        let steps = WhalePath(frames: [CGRect(x: 0, y: 0, width: 1_000, height: 800), CGRect(x: 1_000, y: 300, width: 1_000, height: 800)])
        let left = steps.pose(elapsed: TimeInterval((700 + width / 2) / WhalePath.speed))?.center.y ?? 0
        let seam = steps.pose(elapsed: TimeInterval((1_000 + width / 2) / WhalePath.speed))?.center.y ?? 0
        let right = steps.pose(elapsed: TimeInterval((1_300 + width / 2) / WhalePath.speed))?.center.y ?? 0
        try require(seam > left + 50 && seam < right - 50, "The lane must ease between displays with different bottoms")
    }

    private static func breaches() throws {
        let frames = [CGRect(x: -1_920, y: 0, width: 1_920, height: 1_080), CGRect(x: 0, y: 0, width: 1_512, height: 982)]
        let path = WhalePath(frames: frames, seed: 42)
        let twin = WhalePath(frames: frames, seed: 42)
        let other = WhalePath(frames: frames, seed: 43)
        var count = 0
        var differs = false
        for lap in 0..<400 {
            differs = differs || (path.breachStart(lap: lap) == nil) != (other.breachStart(lap: lap) == nil)
            guard let start = path.breachStart(lap: lap) else { continue }
            count += 1
            try require(twin.breachStart(lap: lap) == start, "Every window must compute the same breach")
            try require(start >= 0 && start + WhalePath.breachDuration <= path.travelDuration, "A breach must happen while the whale is out")
            let lapStart = Double(lap) * path.lapPeriod
            guard lap < 40 else { continue }
            for edge in [start, start + WhalePath.breachDuration] {
                let before = path.pose(elapsed: lapStart + edge - 0.0005), after = path.pose(elapsed: lapStart + edge + 0.0005)
                try require(abs((before?.center.y ?? 0) - (after?.center.y ?? 9)) < 0.5 && abs((before?.pitch ?? 0) - (after?.pitch ?? 9)) < 0.01,
                            "A breach must start and end without a jump")
            }
            let apex = path.pose(elapsed: lapStart + start + 0.42 * WhalePath.breachDuration)
            let swim = path.pose(elapsed: lapStart + start - 0.0005)
            try require((apex?.center.y ?? 0) - (swim?.center.y ?? 0) > 250, "The whale must leap at the apex")
            let landing = lapStart + start + WhalePath.crashPoint * WhalePath.breachDuration
            try require((path.pose(elapsed: landing)?.roll ?? 1) < -0.85, "The whale must land on its back")
            try require(path.splash(elapsed: landing - 0.01) == nil, "No splash before the landing")
            let splash = path.splash(elapsed: landing + 0.5)
            try require(splash?.lap == lap && abs((splash?.age ?? 0) - 0.5) < 0.000001 && splash == twin.splash(elapsed: landing + 0.5),
                        "Every display must see the same splash at the same moment")
            try require(path.splash(elapsed: landing + WhalePath.splashDuration + 0.01) == nil, "The splash must settle")
        }
        let rate = Double(count) / 400
        try require(abs(rate - WhalePath.breachChance) < 0.08, "Breaches must be occasional (\(rate))")
        try require(differs, "Each session must get its own breach schedule")
        let tiny = WhalePath(frames: [CGRect(x: 0, y: 0, width: 50, height: 300)], seed: 1)
        try require((0..<200).allSatisfy { tiny.breachStart(lap: $0) == nil }, "No breach where it cannot fit")
    }

    private static func bundledArt() throws {
        guard let body = BonkBrandAssets.whaleBody?.cgImage(forProposedRect: nil, context: nil, hints: nil),
              let fin = BonkBrandAssets.whaleFin?.cgImage(forProposedRect: nil, context: nil, hints: nil)
        else { throw Failure.failed("Bundled whale layers could not be loaded") }
        try require(body.width == fin.width && body.height == fin.height, "Whale layers must share one canvas")
        try require(CGFloat(body.width) >= 3 * width, "Whale art must be at least 3x its drawn width, regardless of DPI")
        let alpha: [CGImageAlphaInfo] = [.first, .last, .premultipliedFirst, .premultipliedLast]
        try require(alpha.contains(body.alphaInfo) && alpha.contains(fin.alphaInfo), "Whale layers must have an alpha channel")
    }

    private static func require(_ condition: @autoclosure () -> Bool, _ message: String) throws {
        if !condition() { throw Failure.failed(message) }
    }

    private enum Failure: Error {
        case failed(String)
    }
}
