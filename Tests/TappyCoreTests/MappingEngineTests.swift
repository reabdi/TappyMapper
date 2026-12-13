import XCTest
@testable import TappyCore

final class MappingEngineTests: XCTestCase {
    let next = ButtonID(0x0C, 0xB5)
    let cmdRight = Action.keyCombo(KeyCombo(keyCode: 124, modifiers: [.command]))
    let pageDown = Action.keyCombo(KeyCombo(keyCode: 121))

    func config() -> Config {
        var c = Config.empty
        c.global[next] = cmdRight
        c.perApp["com.apple.Preview"] = [next: pageDown]
        return c
    }

    func test_perAppOverridesGlobal() {
        XCTAssertEqual(resolve(next, config: config(), frontmostBundleID: "com.apple.Preview"), pageDown)
    }

    func test_fallsBackToGlobal() {
        XCTAssertEqual(resolve(next, config: config(), frontmostBundleID: "com.apple.TextEdit"), cmdRight)
    }

    func test_unmappedIsOriginal() {
        XCTAssertEqual(resolve(ButtonID(0x0C, 0xE9), config: config(), frontmostBundleID: nil), .original)
    }

    func test_nilFrontmostUsesGlobal() {
        XCTAssertEqual(resolve(next, config: config(), frontmostBundleID: nil), cmdRight)
    }

    func test_releaseUsesActionResolvedAtPress() {
        var tracker = PressTracker()
        var c = config()
        tracker.press(next, action: resolve(next, config: c, frontmostBundleID: nil))
        c.global[next] = .media(.volumeUp) // mapping changes while held
        XCTAssertEqual(tracker.release(next), cmdRight)
        XCTAssertNil(tracker.release(next))
    }
}

final class OriginalMediaTests: XCTestCase {
    func test_consumerUsagesMapBackToMediaKeys() {
        XCTAssertEqual(MediaKey.original(for: ButtonID(0x0C, 0xE9)), .volumeUp)
        XCTAssertEqual(MediaKey.original(for: ButtonID(0x0C, 0xEA)), .volumeDown)
        XCTAssertEqual(MediaKey.original(for: ButtonID(0x0C, 0xB5)), .next)
        XCTAssertEqual(MediaKey.original(for: ButtonID(0x0C, 0xB6)), .previous)
        XCTAssertNil(MediaKey.original(for: ButtonID(0x07, 0xE9)))
    }
}
