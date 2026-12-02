import AppKit
@testable import BonkCore
import SwiftUI
import XCTest

/// The away-screen clock must follow the time it is given, not a date or timer held in the view,
/// which froze it when a parent rebuilt the away-screen every agent scan.
@MainActor
final class AwayClockTests: XCTestCase {
    private func render(_ date: Date) -> Data? {
        let renderer = ImageRenderer(content: AwayClock(scale: 1)
            .environment(\.pinnedRenderDate, date)
            .frame(width: 320, height: 120)
            .background(Color.black))
        renderer.scale = 1
        return renderer.cgImage?.dataProvider?.data as Data?
    }

    func testClockShowsTheMinuteItIsGiven() throws {
        let calendar = Calendar.current
        let base = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 1, day: 5, hour: 3, minute: 7, second: 5)))
        let sameMinute = base.addingTimeInterval(45)
        let nextMinute = base.addingTimeInterval(60)
        XCTAssertEqual(render(base), render(sameMinute), "Times within one minute must show the same clock")
        XCTAssertNotEqual(render(base), render(nextMinute), "The clock must advance with the time it is given")
    }
}
