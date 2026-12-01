import Foundation

/// The lower edge of the real display arrangement, in global screen coordinates.
public struct FoxRunPath: Sendable {
    public static let speed: CGFloat = 400
    public static let foxWidth: CGFloat = 138
    /// Travel per eight-frame loop, matched to the art so it does not skate. The rover's wheels
    /// turn once per loop: 2 pi x 94.75 px rolling radius, of a 616 px frame drawn at 138 pt.
    public static let cycleDistance: CGFloat = 133
    public static let frameCount = 8
    public static let pauseDuration: TimeInterval = 2

    public struct Span: Equatable, Sendable {
        public let screenIndex: Int
        public let minX: CGFloat
        public let maxX: CGFloat
    }

    public let spans: [Span]
    public let extent: CGFloat
    public let travelDuration: TimeInterval

    public var lapPeriod: TimeInterval { travelDuration + Self.pauseDuration }

    public init(frames: [CGRect]) {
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
                spans[spans.count - 1] = Span(screenIndex: owner.offset, minX: last.minX, maxX: right)
            } else {
                spans.append(Span(screenIndex: owner.offset, minX: left, maxX: right))
            }
        }
        self.spans = spans
        if let first = spans.first, let last = spans.last {
            extent = last.maxX - first.minX
            travelDuration = TimeInterval((extent + Self.foxWidth) / Self.speed)
        } else {
            extent = 0
            travelDuration = 0
        }
    }

    public func spans(for screenIndex: Int) -> [Span] {
        spans.filter { $0.screenIndex == screenIndex }
    }

    /// The sprite's left edge; the pause begins once its left edge leaves the path.
    public func globalX(elapsed: TimeInterval) -> CGFloat? {
        guard let first = spans.first else { return nil }
        let phase = max(0, elapsed).truncatingRemainder(dividingBy: lapPeriod)
        guard phase < travelDuration else { return nil }
        return first.minX - Self.foxWidth + CGFloat(phase) * Self.speed
    }

    public func overlaps(screenIndex: Int, globalX: CGFloat) -> Bool {
        spans.contains {
            $0.screenIndex == screenIndex && globalX < $0.maxX && globalX + Self.foxWidth > $0.minX
        }
    }

    /// Always in `0..<frameCount`, whatever the constants; frame 0 when they make no sense.
    public static func frameIndex(
        elapsed: TimeInterval,
        speed: CGFloat = FoxRunPath.speed,
        cycleDistance: CGFloat = FoxRunPath.cycleDistance
    ) -> Int {
        let cycles = max(0, elapsed) * Double(speed / cycleDistance)
        guard cycles.isFinite, cycles >= 0 else { return 0 }
        let index = Int((cycles - cycles.rounded(.down)) * Double(frameCount))
        return min(max(index, 0), frameCount - 1)
    }
}
