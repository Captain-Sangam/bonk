import AppKit
import SwiftUI

/// The agents-screen runner: this display's masked part of the run along the arrangement's bottom edge.
struct FoxRunView: View {
    let path: FoxRunPath
    let screenIndex: Int
    let screenFrame: CGRect
    let sessionStartedAt: TimeInterval
    let frames: [NSImage]
    /// Travel per eight-frame loop; previews pass each option's own stride.
    var cycleDistance = FoxRunPath.cycleDistance

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.pinnedRenderDate) private var pinnedRenderDate

    /// Art baseline: y = 600 of a 640 px cell, after the 12 px crop.
    private static let baseline = FoxRunPath.foxWidth * (600 - 12) / (640 - 24)
    private let groundGap: CGFloat = 28
    private let accent = Color(red: 0.486, green: 0.549, blue: 1.0)   // #7c8cff

    var body: some View {
        // Reduce Motion: the screen's own motion pauses, and the runner is not drawn.
        if !reduceMotion, !frames.isEmpty {
            GeometryReader { geometry in
                TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
                    let elapsed = (pinnedRenderDate ?? timeline.date).timeIntervalSinceReferenceDate - sessionStartedAt
                    if let x = path.globalX(elapsed: elapsed), path.overlaps(screenIndex: screenIndex, globalX: x) {
                        runner(
                            frames[FoxRunPath.frameIndex(elapsed: elapsed, cycleDistance: cycleDistance) % frames.count],
                            at: x,
                            size: geometry.size
                        )
                    }
                }
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
        }
    }

    private func runner(_ frame: NSImage, at globalX: CGFloat, size: CGSize) -> some View {
        let width = FoxRunPath.foxWidth
        let sprite = Image(nsImage: frame)
            .resizable()
            .interpolation(.high)
            .frame(width: width, height: width)
        return ZStack(alignment: .topLeading) {
            ZStack {
                Ellipse()
                    .fill(accent.opacity(0.45))
                    .frame(width: width * 0.62, height: 5)
                    .blur(radius: 7)
                    .offset(y: Self.baseline - width / 2)
                // Same two-pass glow as the waveform: a blurred bloom under the crisp art.
                sprite.blur(radius: 6).opacity(0.55)
                sprite
            }
            .position(
                x: globalX - screenFrame.minX + width / 2,
                y: size.height - groundGap - Self.baseline + width / 2
            )
        }
        .frame(width: size.width, height: size.height)
        .mask {
            Path { mask in
                for span in path.spans(for: screenIndex) {
                    mask.addRect(CGRect(
                        x: span.minX - screenFrame.minX,
                        y: 0,
                        width: span.maxX - span.minX,
                        height: size.height
                    ))
                }
            }
        }
    }
}

private struct PinnedRenderDateKey: EnvironmentKey {
    static let defaultValue: Date? = nil
}

extension EnvironmentValues {
    /// Offscreen preview renders pin the agents screen's animation clock; nil follows the live timeline.
    var pinnedRenderDate: Date? {
        get { self[PinnedRenderDateKey.self] }
        set { self[PinnedRenderDateKey.self] = newValue }
    }
}
