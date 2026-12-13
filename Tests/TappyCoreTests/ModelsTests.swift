import XCTest
@testable import TappyCore

final class ModelsTests: XCTestCase {
    func test_configRoundTripsThroughJSON() throws {
        let next = ButtonID(0x0C, 0xB5)
        let prev = ButtonID(0x0C, 0xB6)
        let up = ButtonID(0x0C, 0xE9)
        var config = Config.empty
        config.knownButtons = [next, prev, up]
        config.global[next] = .keyCombo(KeyCombo(keyCode: 124, modifiers: [.command]))
        config.global[prev] = .none
        config.global[up] = .original
        config.perApp["com.apple.iWork.Keynote"] = [next: .media(.next)]
        config.labels[next] = .heart

        let data = try JSONEncoder().encode(config)
        let decoded = try JSONDecoder().decode(Config.self, from: data)
        XCTAssertEqual(decoded, config)
    }

    func test_displayNameForKnownConsumerKeys() {
        XCTAssertEqual(ButtonID(0x0C, 0xE9).displayName, "Volume Up")
        XCTAssertEqual(ButtonID(0x0C, 0xB6).displayName, "Previous Track")
    }
}
