import BonkCore
import Foundation

enum FoxRunChecks {
    static func run() throws {
        try pathGeometry()
        try timing()
        print("Fox run checks passed: display spans, seams, gaps, resting point, timing")
    }

    private static func pathGeometry() throws {
        let unordered = FoxRunPath(frames: [
            CGRect(x: 0, y: 0, width: 800, height: 600),
            CGRect(x: -1_000, y: 100, width: 1_000, height: 700)
        ])
        try require(unordered.spans.map(\.screenIndex) == [1, 0], "Displays must follow spatial order")
        try require(unordered.globalX(elapsed: 0) == -1_138, "Run must start left of the leftmost display")
        try require(unordered.overlaps(screenIndex: 1, globalX: -1_130), "Leftmost display must be reached first")
        try require(!unordered.overlaps(screenIndex: 0, globalX: -1_130), "Primary display must not run first")
        try require(unordered.restingPoint?.screenIndex == 1 && unordered.restingPoint?.position == CGPoint(x: -1_000, y: 100), "Rest must use the leftmost span")

        let overhang = FoxRunPath(frames: [
            CGRect(x: -560, y: 900, width: 2_560, height: 1_440),
            CGRect(x: 0, y: 0, width: 1_440, height: 900)
        ])
        try require(overhang.spans.map(\.screenIndex) == [0, 1, 0], "External overhang ownership is wrong")
        try require(overhang.spans.map(\.minX) == [-560, 0, 1_440] && overhang.spans.map(\.maxX) == [0, 1_440, 2_000], "External/laptop span bounds are wrong")
        try require(overhang.spans(for: 0).count == 2, "Overhanging display needs two masks")
        try require(abs((overhang.globalX(elapsed: overhang.travelDuration - 0.001) ?? 0) - 1_999.8) < 0.0001, "Run must end at the external's right edge")

        let stacked = FoxRunPath(frames: [
            CGRect(x: 0, y: 900, width: 1_440, height: 900),
            CGRect(x: 0, y: 0, width: 1_440, height: 900)
        ])
        try require(stacked.spans(for: 0).isEmpty && stacked.spans(for: 1).count == 1, "Fully stacked upper display must own no span")
        try require(unordered.spans.map(\.minX) == [-1_000, 0] && unordered.spans.map(\.maxX) == [0, 800], "Different bottoms must retain full side-by-side spans")
        try require(unordered.overlaps(screenIndex: 0, globalX: -69) && unordered.overlaps(screenIndex: 1, globalX: -69), "A seam must draw on both displays")

        let tied = FoxRunPath(frames: [
            CGRect(x: 0, y: 0, width: 800, height: 600),
            CGRect(x: 200, y: 0, width: 800, height: 600)
        ])
        try require(tied.spans.map(\.screenIndex) == [0, 1] && tied.spans[0].maxX == 800, "Ties must prefer the lower index and merge adjacent spans")

        let gap = FoxRunPath(frames: [
            CGRect(x: 0, y: 0, width: 500, height: 600),
            CGRect(x: 1_000, y: 0, width: 500, height: 600)
        ])
        let gapTime = TimeInterval((600 + FoxRunPath.foxWidth) / FoxRunPath.speed)
        try require(abs((gap.globalX(elapsed: gapTime) ?? 0) - 600) < 0.0001 && abs((gap.globalX(elapsed: gapTime + 0.5) ?? 0) - 700) < 0.0001, "Gap must be crossed at 200 points/second")
        try require(!gap.overlaps(screenIndex: 0, globalX: 600) && !gap.overlaps(screenIndex: 1, globalX: 600), "Gap must have no owner")

        for empty in [FoxRunPath(frames: []), FoxRunPath(frames: [CGRect(x: 0, y: 0, width: 0, height: 900)])] {
            try require(empty.spans.isEmpty && empty.extent == 0 && empty.globalX(elapsed: 0) == nil && empty.restingPoint == nil && empty.lapPeriod > 0, "Empty and zero-extent layouts must be safe")
        }
    }

    private static func timing() throws {
        let path = FoxRunPath(frames: [CGRect(x: 0, y: 0, width: 1_000, height: 800)])
        try require(path.lapPeriod == (1_000 + 138) / 200.0 + 2, "Lap period is wrong")
        try require(path.globalX(elapsed: path.travelDuration) == nil && path.globalX(elapsed: path.lapPeriod - 0.001) == nil, "Last two seconds must be off-screen")
        try require(path.globalX(elapsed: path.lapPeriod) == -138, "Next lap must restart off-screen")
        for frame in 0..<16 {
            try require(FoxRunPath.frameIndex(elapsed: Double(frame) * 12.5 / 200) == frame % 8, "Run frame must advance per 12.5 points and wrap at eight")
        }
    }

    private static func require(_ condition: @autoclosure () -> Bool, _ message: String) throws {
        if !condition() { throw Failure.failed(message) }
    }

    private enum Failure: Error {
        case failed(String)
    }
}
