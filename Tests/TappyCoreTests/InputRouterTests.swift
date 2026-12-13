import XCTest
@testable import TappyCore

final class InputRouterTests: XCTestCase {
    let next = ButtonID(0x0C, 0xB5)

    func test_detectingAddsButtonAndPostsNothing() {
        var router = InputRouter()
        router.detecting = true
        var config = Config.empty
        XCTAssertEqual(router.handle(.press(next), config: &config, frontmostBundleID: nil), .detected(next))
        XCTAssertEqual(config.knownButtons, [next])
        XCTAssertFalse(router.detecting)
        // the release of the detect press is swallowed too
        XCTAssertEqual(router.handle(.release(next), config: &config, frontmostBundleID: nil), .nothing)
    }

    func test_detectingKnownButtonDoesNotDuplicate() {
        var router = InputRouter()
        var config = Config.empty
        config.knownButtons = [next]
        router.detecting = true
        _ = router.handle(.press(next), config: &config, frontmostBundleID: nil)
        XCTAssertEqual(config.knownButtons, [next])
    }

    func test_detectingTouchReportsTouchAndKeepsDetecting() {
        var router = InputRouter()
        router.detecting = true
        var config = Config.empty
        XCTAssertEqual(router.handle(.touch, config: &config, frontmostBundleID: nil), .touchDetected)
        XCTAssertTrue(router.detecting)
    }

    func test_normalPressAndReleasePerformResolvedAction() {
        var router = InputRouter()
        var config = Config.empty
        config.global[next] = .media(.playPause)
        XCTAssertEqual(router.handle(.press(next), config: &config, frontmostBundleID: nil),
                       .perform(.media(.playPause), next, down: true))
        config.global[next] = .none
        XCTAssertEqual(router.handle(.release(next), config: &config, frontmostBundleID: nil),
                       .perform(.media(.playPause), next, down: false))
    }

    func test_releaseWithoutPressDoesNothing() {
        var router = InputRouter()
        var config = Config.empty
        XCTAssertEqual(router.handle(.release(next), config: &config, frontmostBundleID: nil), .nothing)
    }

    func test_normalPressRemembersButton() {
        var router = InputRouter()
        var config = Config.empty
        _ = router.handle(.press(next), config: &config, frontmostBundleID: nil)
        XCTAssertEqual(config.knownButtons, [next])
    }
}

final class InputRouterReleaseTests: XCTestCase {
    let next = ButtonID(0x0C, 0xB5)
    let right = ButtonID(0x07, 0x4F)

    func test_releaseAllFlushesHeldButtons() {
        var router = InputRouter()
        var config = Config.empty
        config.global[next] = .keyCombo(KeyCombo(keyCode: 124, modifiers: [.command]))
        _ = router.handle(.press(next), config: &config, frontmostBundleID: nil)
        let flushed = router.releaseAll()
        XCTAssertEqual(flushed.count, 1)
        XCTAssertEqual(flushed.first?.0, .keyCombo(KeyCombo(keyCode: 124, modifiers: [.command])))
        XCTAssertEqual(flushed.first?.1, next)
        XCTAssertTrue(router.releaseAll().isEmpty)
    }

    func test_lostDetectReleaseDoesNotSwallowNextRelease() {
        var router = InputRouter()
        var config = Config.empty
        config.global[next] = .media(.playPause)
        router.detecting = true
        _ = router.handle(.press(next), config: &config, frontmostBundleID: nil) // detect press, release lost
        _ = router.handle(.press(next), config: &config, frontmostBundleID: nil) // next normal press
        XCTAssertEqual(router.handle(.release(next), config: &config, frontmostBundleID: nil),
                       .perform(.media(.playPause), next, down: false))
    }

    func test_releaseAllClearsSwallowedReleases() {
        var router = InputRouter()
        var config = Config.empty
        router.detecting = true
        _ = router.handle(.press(next), config: &config, frontmostBundleID: nil)
        _ = router.releaseAll()
        config.global[next] = .media(.playPause)
        _ = router.handle(.press(next), config: &config, frontmostBundleID: nil)
        XCTAssertEqual(router.handle(.release(next), config: &config, frontmostBundleID: nil),
                       .perform(.media(.playPause), next, down: false))
    }

    func test_originalKeyboardPressKeepsHeldModifiers() {
        var router = InputRouter()
        var config = Config.empty
        XCTAssertEqual(router.handle(.press(right), config: &config, frontmostBundleID: nil, heldModifiers: [.command, .shift]),
                       .perform(.keyCombo(KeyCombo(keyCode: 124, modifiers: [.command, .shift])), right, down: true))
    }

    func test_originalConsumerPressStaysOriginal() {
        var router = InputRouter()
        var config = Config.empty
        XCTAssertEqual(router.handle(.press(next), config: &config, frontmostBundleID: nil, heldModifiers: [.command]),
                       .perform(.original, next, down: true))
    }
}

final class DecoderModifierTests: XCTestCase {
    func test_tracksHeldModifiers() {
        var d = ButtonDecoder()
        _ = d.decode(usagePage: 0x07, usage: 0xE3, value: 1) // left GUI
        _ = d.decode(usagePage: 0x07, usage: 0xE5, value: 1) // right shift
        XCTAssertEqual(d.modifiers, [.command, .shift])
        _ = d.decode(usagePage: 0x07, usage: 0xE3, value: 0)
        XCTAssertEqual(d.modifiers, [.shift])
    }

    func test_leftAndRightShiftBothHeld() {
        var d = ButtonDecoder()
        _ = d.decode(usagePage: 0x07, usage: 0xE1, value: 1)
        _ = d.decode(usagePage: 0x07, usage: 0xE5, value: 1)
        _ = d.decode(usagePage: 0x07, usage: 0xE1, value: 0)
        XCTAssertEqual(d.modifiers, [.shift])
    }

    func test_keyTableHasFunctionKeysAndPunctuation() {
        XCTAssertEqual(HIDKeyTable.macKeyCode(forKeyboardUsage: 0x3A), 122) // F1
        XCTAssertEqual(HIDKeyTable.macKeyCode(forKeyboardUsage: 0x45), 111) // F12
        XCTAssertEqual(HIDKeyTable.macKeyCode(forKeyboardUsage: 0x2D), 27)  // -
        XCTAssertEqual(HIDKeyTable.name(forKeyboardUsage: 0x3E), "F5")
    }
}
