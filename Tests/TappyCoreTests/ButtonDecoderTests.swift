import XCTest
@testable import TappyCore

final class ButtonDecoderTests: XCTestCase {
    var decoder = ButtonDecoder()

    func test_consumerPressAndRelease() {
        XCTAssertEqual(decoder.decode(usagePage: 0x0C, usage: 0xB5, value: 1), .press(ButtonID(0x0C, 0xB5)))
        XCTAssertEqual(decoder.decode(usagePage: 0x0C, usage: 0xB5, value: 0), .release(ButtonID(0x0C, 0xB5)))
    }

    func test_keyboardKeyPress() {
        XCTAssertEqual(decoder.decode(usagePage: 0x07, usage: 0x4F, value: 1), .press(ButtonID(0x07, 0x4F)))
    }

    func test_ignoresRolloverAndEmptyUsages() {
        for usage: UInt32 in [0, 1, 0xFFFF_FFFF] {
            XCTAssertEqual(decoder.decode(usagePage: 0x07, usage: usage, value: 1), .ignored, "usage \(usage)")
        }
        for usage: UInt32 in 0xE0...0xE7 {
            XCTAssertEqual(decoder.decode(usagePage: 0x07, usage: usage, value: 1), .ignored, "modifier \(usage)")
        }
    }

    func test_digitizerReportsTouch() {
        XCTAssertEqual(decoder.decode(usagePage: 0x0D, usage: 0x42, value: 1), .touch)
        XCTAssertEqual(decoder.decode(usagePage: 0x0D, usage: 0x42, value: 0), .ignored)
    }

    func test_unknownPageIgnored() {
        XCTAssertEqual(decoder.decode(usagePage: 0x01, usage: 0x30, value: 500), .ignored)
    }

    func test_keyTableArrows() {
        XCTAssertEqual(HIDKeyTable.macKeyCode(forKeyboardUsage: 0x4F), 124)
        XCTAssertEqual(HIDKeyTable.macKeyCode(forKeyboardUsage: 0x50), 123)
        XCTAssertEqual(HIDKeyTable.macKeyCode(forKeyboardUsage: 0x4B), 116)
        XCTAssertNil(HIDKeyTable.macKeyCode(forKeyboardUsage: 0x99))
    }

    func test_keyboardDisplayNameUsesTable() {
        XCTAssertEqual(ButtonID(0x07, 0x4F).displayName, "Right Arrow")
        XCTAssertEqual(ButtonID(0x07, 0x99).displayName, "Key 0x99")
    }
}
