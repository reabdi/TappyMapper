import XCTest
@testable import TappyCore

final class ConfigStoreTests: XCTestCase {
    var dir: URL!
    var file: URL { dir.appendingPathComponent("sub/config.json") }

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: dir)
    }

    func test_missingFileGivesEmpty() {
        XCTAssertEqual(ConfigStore(fileURL: file).load(), .empty)
    }

    func test_saveThenLoad() throws {
        var c = Config.empty
        c.global[ButtonID(0x0C, 0xB5)] = .media(.playPause)
        c.labels[ButtonID(0x0C, 0xB5)] = .coffee
        try ConfigStore(fileURL: file).save(c)
        XCTAssertEqual(ConfigStore(fileURL: file).load(), c)
    }

    func test_corruptFileFallsBackAndBacksUp() throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("{not json".utf8).write(to: file)
        XCTAssertEqual(ConfigStore(fileURL: file).load(), .empty)
        let backup = file.appendingPathExtension("bak")
        XCTAssertEqual(try String(contentsOf: backup, encoding: .utf8), "{not json")
    }
}
