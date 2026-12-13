import XCTest
@testable import TappyCore

final class KeyComboDisplayTests: XCTestCase {
    func test_modifiersInMacOrderThenKey() {
        let combo = KeyCombo(keyCode: 124, modifiers: [.shift, .command, .option, .control])
        XCTAssertEqual(combo.displayString, "⌃⌥⇧⌘→")
    }

    func test_plainKeys() {
        XCTAssertEqual(KeyCombo(keyCode: 121).displayString, "Page Down")
        XCTAssertEqual(KeyCombo(keyCode: 116, modifiers: [.shift]).displayString, "⇧ Page Up")
        XCTAssertEqual(KeyCombo(keyCode: 0).displayString, "A")
        XCTAssertEqual(KeyCombo(keyCode: 49).displayString, "Space")
        XCTAssertEqual(KeyCombo(keyCode: 96).displayString, "F5")
    }

    func test_unknownKeyCode() {
        XCTAssertEqual(KeyCombo(keyCode: 200).displayString, "Key 200")
    }

    func test_mediaKeyTitles() {
        XCTAssertEqual(MediaKey.playPause.title, "Play / Pause")
        XCTAssertEqual(MediaKey.next.title, "Next Track")
    }
}
