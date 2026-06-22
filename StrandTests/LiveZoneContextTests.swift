import XCTest
@testable import Strand

final class LiveZoneContextTests: XCTestCase {

    func testCoachingOnCopyNamesZoneFiveThresholdAndAutomations() {
        let copy = LiveView.zoneCoachingDetail(coachingOn: true, zone5Bpm: 162)

        XCTAssertTrue(copy.contains("Zone 5"))
        XCTAssertTrue(copy.contains(">= 162 bpm"))
        XCTAssertTrue(copy.contains("Automations > Haptic coaching"))
    }

    func testCoachingOffCopyExplainsHowToEnableBuzz() {
        let copy = LiveView.zoneCoachingDetail(coachingOn: false, zone5Bpm: 162)

        XCTAssertTrue(copy.contains("Turn on HR-zone coaching"))
        XCTAssertTrue(copy.contains(">= 162 bpm"))
    }

    func testAccessibilitySummarizesMaxHeartRateTopZoneAndCoachingState() {
        XCTAssertEqual(
            LiveView.zoneContextAccessibility(maxHR: 180, zone5Bpm: 162, coachingOn: true),
            "Heart-rate zones. Max heart rate 180 beats per minute. Top zone starts at 162 beats per minute. Coaching is on."
        )
        XCTAssertTrue(LiveView.zoneContextAccessibility(maxHR: 180, zone5Bpm: 162, coachingOn: false)
            .hasSuffix("Coaching is off."))
    }
}
