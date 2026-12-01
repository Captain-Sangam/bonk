import AppKit
import BonkCore
import Foundation

enum FoxRunChecks {
    static func run() throws {
        try pathGeometry()
        try timing()
        try cropping()
        try bundledRunArt()
        print("Fox run checks passed: display spans, seams, gaps, timing, frame index safety, cropping, bundled runner art")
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

        let overhang = FoxRunPath(frames: [
            CGRect(x: -560, y: 900, width: 2_560, height: 1_440),
            CGRect(x: 0, y: 0, width: 1_440, height: 900)
        ])
        try require(overhang.spans.map(\.screenIndex) == [0, 1, 0], "External overhang ownership is wrong")
        try require(overhang.spans.map(\.minX) == [-560, 0, 1_440] && overhang.spans.map(\.maxX) == [0, 1_440, 2_000], "External/laptop span bounds are wrong")
        try require(overhang.spans(for: 0).count == 2, "Overhanging display needs two masks")
        try require(abs((overhang.globalX(elapsed: overhang.travelDuration - 0.001) ?? 0) - (2_000 - 0.001 * FoxRunPath.speed)) < 0.0001, "Run must end at the external's right edge")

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
        try require(abs((gap.globalX(elapsed: gapTime) ?? 0) - 600) < 0.0001 && abs((gap.globalX(elapsed: gapTime + 0.25) ?? 0) - (600 + 0.25 * FoxRunPath.speed)) < 0.0001, "Gap must be crossed at the run speed")
        try require(!gap.overlaps(screenIndex: 0, globalX: 600) && !gap.overlaps(screenIndex: 1, globalX: 600), "Gap must have no owner")

        for empty in [FoxRunPath(frames: []), FoxRunPath(frames: [CGRect(x: 0, y: 0, width: 0, height: 900)])] {
            try require(empty.spans.isEmpty && empty.extent == 0 && empty.globalX(elapsed: 0) == nil && empty.lapPeriod > 0, "Empty and zero-extent layouts must be safe")
        }
    }

    private static func timing() throws {
        let path = FoxRunPath(frames: [CGRect(x: 0, y: 0, width: 1_000, height: 800)])
        try require(FoxRunPath.speed >= 400, "The runner must stay at least twice the original 200 points/second")
        try require(abs(path.lapPeriod - (Double((1_000 + 138) / FoxRunPath.speed) + 2)) < 0.000001, "Lap period is wrong")
        try require(path.globalX(elapsed: path.travelDuration) == nil && path.globalX(elapsed: path.lapPeriod - 0.001) == nil, "Last two seconds must be off-screen")
        try require(path.globalX(elapsed: path.lapPeriod) == -138, "Next lap must restart off-screen")
        let step = Double(FoxRunPath.cycleDistance / FoxRunPath.speed) / 8
        for frame in 0..<16 {
            try require(FoxRunPath.frameIndex(elapsed: (Double(frame) + 0.5) * step) == frame % 8, "Run frame must advance once per eighth of the stride and wrap at eight")
        }
        // Any constants, sane or not, stay in range and never trap.
        for (speed, distance) in [(333.0, 77.0), (200.0, 100.0), (1.0, 1_000.0), (400.0, 0.0), (0.0, 0.0), (-50.0, 200.0), (.infinity, 200.0)] {
            for elapsed in [0, 0.1, 1.234, 59.99, 1e9, -3, .nan, .infinity] {
                let index = FoxRunPath.frameIndex(elapsed: elapsed, speed: CGFloat(speed), cycleDistance: CGFloat(distance))
                try require((0..<FoxRunPath.frameCount).contains(index), "Frame index must stay in range for speed \(speed), stride \(distance), elapsed \(elapsed)")
            }
        }
    }

    private static func cropping() throws {
        let colors: [[UInt8]] = [
            [255, 0, 0, 255], [0, 255, 0, 255], [0, 0, 255, 255], [255, 255, 0, 255],
            [255, 0, 255, 255], [0, 255, 255, 255], [255, 255, 255, 255], [0, 0, 0, 255]
        ]
        let sheet = try syntheticSheet(width: 1_280, height: 640, colors: colors)
        guard let frames = BonkBrandAssets.runFrames(from: sheet) else { throw Failure.failed("Synthetic sheet failed to crop") }
        try require(frames.count == 8, "Run sheet must have eight frames")
        for (index, frame) in frames.enumerated() {
            try require(frame.width == 296 && frame.height == 296, "Crop must exclude the 12-pixel margin")
            guard let pixel = frame.cropping(to: CGRect(x: frame.width / 2, y: frame.height / 2, width: 1, height: 1)),
                  let context = CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                          space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
                  let data = context.data
            else { throw Failure.failed("Could not sample cropped centre pixel") }
            context.draw(pixel, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            let bytes = data.assumingMemoryBound(to: UInt8.self)
            try require(Array(UnsafeBufferPointer(start: bytes, count: 4)) == colors[index], "Run frames must retain row-major cell colours")
        }
        let square = try syntheticSheet(width: 128, height: 128, colors: colors)
        let tooSmall = try syntheticSheet(width: 96, height: 48, colors: colors)
        try require(BonkBrandAssets.runFrames(from: square) == nil, "Square run sheet must fail safely")
        try require(BonkBrandAssets.runFrames(from: tooSmall) == nil, "Run cells too small for the inset must fail safely")
    }

    private static func bundledRunArt() throws {
        guard let image = BonkBrandAssets.runner?.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            throw Failure.failed("Bundled runner image could not be loaded")
        }
        // 640-pixel cells: the 616-pixel crop is over twice the 138-point draw on Retina.
        try require(image.width == 2_560 && image.height == 1_280, "Runner sheet must be 2560 by 1280 pixels, regardless of DPI")
        try require([CGImageAlphaInfo.first, .last, .premultipliedFirst, .premultipliedLast].contains(image.alphaInfo), "Runner sheet must have an alpha channel")
        try require(BonkBrandAssets.runFrames(from: image)?.count == 8, "Production cropper must return eight bundled runner frames")
    }

    private static func syntheticSheet(width: Int, height: Int, colors: [[UInt8]]) throws -> CGImage {
        var bytes: [UInt8] = []
        bytes.reserveCapacity(width * height * 4)
        for y in 0..<height {
            for x in 0..<width {
                bytes.append(contentsOf: colors[(y * 2 / height) * 4 + x * 4 / width])
            }
        }
        guard let provider = CGDataProvider(data: Data(bytes) as CFData),
              let image = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                                  bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue),
                                  provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        else { throw Failure.failed("Could not create synthetic sheet") }
        return image
    }

    private static func require(_ condition: @autoclosure () -> Bool, _ message: String) throws {
        if !condition() { throw Failure.failed(message) }
    }

    private enum Failure: Error {
        case failed(String)
    }
}
