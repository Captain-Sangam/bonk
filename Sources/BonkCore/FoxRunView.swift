import SwiftUI

struct FoxRunView: View {
    let path: FoxRunPath
    let screenIndex: Int
    let screenFrame: CGRect
    let sessionStartedAt: TimeInterval

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let bottomInset: CGFloat = 8
    private let characterHeight: CGFloat = 146

    var body: some View {
        GeometryReader { geometry in
            if reduceMotion {
                if let rest = path.restingPoint, rest.screenIndex == screenIndex {
                    fox(at: rest.position.x, state: .sleeping, size: geometry.size)
                }
            } else {
                // ponytail: Use a sleeping schedule only if measured energy use
                // justifies replacing this inexpensive per-window timeline.
                TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
                    let elapsed = timeline.date.timeIntervalSinceReferenceDate - sessionStartedAt
                    if let x = path.globalX(elapsed: elapsed), path.overlaps(screenIndex: screenIndex, globalX: x) {
                        fox(at: x, state: .run, size: geometry.size)
                    }
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private func fox(at globalX: CGFloat, state: CharacterState, size: CGSize) -> some View {
        ZStack(alignment: .topLeading) {
            BonkCharacterView(presentation: CharacterPresentation(
                state: state,
                facing: 1,
                reactionStartedAt: sessionStartedAt
            ))
            .position(
                x: globalX - screenFrame.minX + FoxRunPath.foxWidth / 2,
                y: size.height - bottomInset - characterHeight / 2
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
