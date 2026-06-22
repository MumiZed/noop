import XCTest
@testable import Strand

/// Pins the #617 diagnostic: a strap can bond successfully, then macOS drops the link again within a
/// second, repeating every rescan. The detector only surfaces guidance after sustained quick timeouts.
final class PostBondTimeoutLoopDetectorTests: XCTestCase {

    func testTripsAfterThreeBondedTimeoutsInsideWindow() {
        var d = PostBondTimeoutLoopDetector(tripThreshold: 3, window: 25)
        let base = Date(timeIntervalSince1970: 100)

        XCTAssertFalse(d.connectionEnded(now: base, wasBonded: true, timedOut: true))
        XCTAssertFalse(d.connectionEnded(now: base.addingTimeInterval(5), wasBonded: true, timedOut: true))
        XCTAssertFalse(d.tripped)

        XCTAssertTrue(d.connectionEnded(now: base.addingTimeInterval(10), wasBonded: true, timedOut: true))
        XCTAssertTrue(d.tripped)
        XCTAssertEqual(d.recentTimeouts.count, 3)

        XCTAssertFalse(d.connectionEnded(now: base.addingTimeInterval(15), wasBonded: true, timedOut: true))
        XCTAssertTrue(d.tripped, "already-tripped loops should not re-emit the warning")
    }

    func testOldTimeoutsDoNotCountAcrossWindow() {
        var d = PostBondTimeoutLoopDetector(tripThreshold: 3, window: 10)
        let base = Date(timeIntervalSince1970: 100)

        XCTAssertFalse(d.connectionEnded(now: base, wasBonded: true, timedOut: true))
        XCTAssertFalse(d.connectionEnded(now: base.addingTimeInterval(20), wasBonded: true, timedOut: true))

        XCTAssertFalse(d.tripped)
        XCTAssertEqual(d.recentTimeouts.count, 1)
    }

    func testUnbondedOrNonTimeoutDropResetsSuspicion() {
        var d = PostBondTimeoutLoopDetector(tripThreshold: 3, window: 25)
        let base = Date(timeIntervalSince1970: 100)

        XCTAssertFalse(d.connectionEnded(now: base, wasBonded: true, timedOut: true))
        XCTAssertFalse(d.connectionEnded(now: base.addingTimeInterval(5), wasBonded: false, timedOut: true))
        XCTAssertEqual(d.recentTimeouts.count, 0)

        XCTAssertFalse(d.connectionEnded(now: base.addingTimeInterval(10), wasBonded: true, timedOut: true))
        XCTAssertFalse(d.connectionEnded(now: base.addingTimeInterval(15), wasBonded: true, timedOut: false))
        XCTAssertEqual(d.recentTimeouts.count, 0)
        XCTAssertFalse(d.tripped)
    }

    func testResetClearsWarningState() {
        var d = PostBondTimeoutLoopDetector(tripThreshold: 2, window: 25)
        let base = Date(timeIntervalSince1970: 100)

        XCTAssertFalse(d.connectionEnded(now: base, wasBonded: true, timedOut: true))
        XCTAssertTrue(d.connectionEnded(now: base.addingTimeInterval(5), wasBonded: true, timedOut: true))
        XCTAssertTrue(d.tripped)

        d.reset()

        XCTAssertFalse(d.tripped)
        XCTAssertEqual(d.recentTimeouts.count, 0)
    }
}
