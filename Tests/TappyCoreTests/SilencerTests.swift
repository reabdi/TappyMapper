import XCTest
@testable import TappyCore

final class SilencerTests: XCTestCase {
    let volUp = ButtonID(0x0C, 0xE9), volDown = ButtonID(0x0C, 0xEA)
    let next = ButtonID(0x0C, 0xB5), prev = ButtonID(0x0C, 0xB6)

    func testTappyConsumerKeysAreSilencedEvenBeforeDetection() {
        let a = Silencer.assignments(known: [])
        XCTAssertEqual(a.map(\.source), [volDown, volUp, prev, next])
        XCTAssertEqual(a.map(\.spareUsage), [0x68, 0x6B, 0x6C, 0x6D])
    }

    func testKnownKeyboardButtonIsAddedOnceAndConsumerDuplicatesAreNot() {
        let right = ButtonID(0x07, 0x4F)
        let a = Silencer.assignments(known: [next, right, right])
        XCTAssertEqual(a.map(\.source), [volDown, volUp, prev, next, right])
        XCTAssertEqual(a.last?.spareUsage, 0x6E)
    }

    func testModifiersOtherPagesAndSpareKeysAreNeverRemapped() {
        let a = Silencer.assignments(known: [ButtonID(0x07, 0xE3), ButtonID(0x0D, 0x42), ButtonID(0x07, 0x6D), ButtonID(0x0C, 0)])
        XCTAssertEqual(a.count, 4)
    }

    func testStopsWhenSpareKeysRunOut() {
        let keys = (0x04...0x0D).map { ButtonID(0x07, UInt32($0)) }
        let a = Silencer.assignments(known: keys)
        XCTAssertEqual(a.count, Silencer.spareKeyboardUsages.count)
    }

    func testUserKeyMappingJSON() {
        let json = Silencer.userKeyMappingJSON([Silencer.Assignment(source: volUp, spareUsage: 0x68)])
        XCTAssertEqual(json, #"{"UserKeyMapping":[{"HIDKeyboardModifierMappingSrc":51539607785,"HIDKeyboardModifierMappingDst":30064771176}]}"#)
        XCTAssertEqual(Silencer.userKeyMappingJSON([]), #"{"UserKeyMapping":[]}"#)
    }

    func testSpareMacKeyCodesMatchSpareUsages() {
        let codes = Silencer.spareKeyboardUsages.compactMap { HIDKeyTable.macKeyCode(forKeyboardUsage: $0) }
        XCTAssertEqual(Set(codes), Silencer.spareMacKeyCodes)
    }
}
