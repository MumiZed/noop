import XCTest
@testable import Strand

final class AICoachInstructionsTests: XCTestCase {

    func testCustomInstructionsTrimLineWhitespace() {
        let cleaned = AICoachEngine.cleanCustomInstructions("  Be direct  \r\n  Focus on cycling  \n")
        XCTAssertEqual(cleaned, "Be direct\nFocus on cycling")
    }

    func testCustomInstructionsAreLengthCapped() {
        let cleaned = AICoachEngine.cleanCustomInstructions(String(repeating: "a", count: 20), limit: 8)
        XCTAssertEqual(cleaned, "aaaaaaaa")
    }

    func testEmptyCustomInstructionsProduceNoPromptBlock() {
        XCTAssertNil(AICoachEngine.customInstructionBlock("   \n  "))
    }

    func testCustomInstructionsPromptBlock() {
        XCTAssertEqual(
            AICoachEngine.customInstructionBlock("Prioritize conservative plans."),
            "USER COACHING PREFERENCES:\nPrioritize conservative plans."
        )
    }
}
