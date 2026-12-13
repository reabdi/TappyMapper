import Foundation

/// One input the Tappy can send, identified by its HID usage page and usage.
public struct ButtonID: Hashable, Codable, Sendable {
    public let usagePage: UInt32
    public let usage: UInt32

    public init(usagePage: UInt32, usage: UInt32) {
        self.usagePage = usagePage
        self.usage = usage
    }

    public init(_ usagePage: UInt32, _ usage: UInt32) {
        self.init(usagePage: usagePage, usage: usage)
    }

    public var displayName: String {
        switch (usagePage, usage) {
        case (0x0C, 0xE9): return "Volume Up"
        case (0x0C, 0xEA): return "Volume Down"
        case (0x0C, 0xB5): return "Next Track"
        case (0x0C, 0xB6): return "Previous Track"
        case (0x07, _):
            return HIDKeyTable.name(forKeyboardUsage: usage) ?? String(format: "Key 0x%02X", usage)
        default:
            return String(format: "Input 0x%02X/0x%02X", usagePage, usage)
        }
    }
}

public struct ModifierSet: OptionSet, Hashable, Codable, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    public static let command = ModifierSet(rawValue: 1 << 0)
    public static let option = ModifierSet(rawValue: 1 << 1)
    public static let control = ModifierSet(rawValue: 1 << 2)
    public static let shift = ModifierSet(rawValue: 1 << 3)
}

public struct KeyCombo: Hashable, Codable, Sendable {
    public let keyCode: UInt16
    public let modifiers: ModifierSet

    public init(keyCode: UInt16, modifiers: ModifierSet = []) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }
}

public enum MediaKey: String, Codable, CaseIterable, Sendable {
    case volumeUp, volumeDown, mute, playPause, next, previous, brightnessUp, brightnessDown
}

public enum Action: Hashable, Codable, Sendable {
    /// Send whatever the Tappy originally sends.
    case original
    /// Swallow the press.
    case none
    case keyCombo(KeyCombo)
    case media(MediaKey)
}

/// The four swappable keycap shapes; the user picks which cap sits on each button.
public enum ButtonLabel: String, Codable, CaseIterable, Sendable {
    case cross = "✕"
    case circle = "○"
    case heart = "♥"
    case coffee = "☕"
}

public struct Config: Codable, Equatable, Sendable {
    public var version: Int = 1
    public var knownButtons: [ButtonID] = []
    public var global: [ButtonID: Action] = [:]
    /// Keyed by app bundle identifier.
    public var perApp: [String: [ButtonID: Action]] = [:]
    public var labels: [ButtonID: ButtonLabel] = [:]

    public init() {}

    public static let empty = Config()

    // Dictionaries keyed by ButtonID are stored as arrays of {button, value} pairs for readable JSON.
    private struct Pair<V: Codable>: Codable {
        let button: ButtonID
        let value: V
    }

    private enum CodingKeys: String, CodingKey {
        case version, knownButtons, global, perApp, labels
    }

    private static func pairs<V: Codable>(_ d: [ButtonID: V]) -> [Pair<V>] {
        d.map { Pair(button: $0.key, value: $0.value) }
            .sorted { ($0.button.usagePage, $0.button.usage) < ($1.button.usagePage, $1.button.usage) }
    }

    private static func dict<V: Codable>(_ p: [Pair<V>]) -> [ButtonID: V] {
        Dictionary(p.map { ($0.button, $0.value) }, uniquingKeysWith: { _, last in last })
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
        knownButtons = try c.decodeIfPresent([ButtonID].self, forKey: .knownButtons) ?? []
        global = Self.dict(try c.decodeIfPresent([Pair<Action>].self, forKey: .global) ?? [])
        let apps = try c.decodeIfPresent([String: [Pair<Action>]].self, forKey: .perApp) ?? [:]
        perApp = apps.mapValues(Self.dict)
        labels = Self.dict(try c.decodeIfPresent([Pair<ButtonLabel>].self, forKey: .labels) ?? [])
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(version, forKey: .version)
        try c.encode(knownButtons, forKey: .knownButtons)
        try c.encode(Self.pairs(global), forKey: .global)
        try c.encode(perApp.mapValues(Self.pairs), forKey: .perApp)
        try c.encode(Self.pairs(labels), forKey: .labels)
    }
}
