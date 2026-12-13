/// Picks the action for a button: per-app rule, then global mapping, then the Tappy's original input.
public func resolve(_ button: ButtonID, config: Config, frontmostBundleID: String?) -> Action {
    if let bundle = frontmostBundleID, let action = config.perApp[bundle]?[button] {
        return action
    }
    return config.global[button] ?? .original
}

/// Remembers the action chosen at press time so the release always matches it,
/// even if the mapping or the frontmost app changes while the button is held.
public struct PressTracker: Sendable {
    private var held: [ButtonID: Action] = [:]

    public init() {}

    public mutating func press(_ button: ButtonID, action: Action) {
        held[button] = action
    }

    public mutating func release(_ button: ButtonID) -> Action? {
        held.removeValue(forKey: button)
    }

    public mutating func releaseAll() -> [(Action, ButtonID)] {
        defer { held.removeAll() }
        return held.map { ($0.value, $0.key) }
    }
}

extension MediaKey {
    /// The media key a consumer-page Tappy input originally stands for, if any.
    public static func original(for button: ButtonID) -> MediaKey? {
        guard button.usagePage == 0x0C else { return nil }
        switch button.usage {
        case 0xE9: return .volumeUp
        case 0xEA: return .volumeDown
        case 0xB5: return .next
        case 0xB6: return .previous
        case 0xCD: return .playPause
        case 0xE2: return .mute
        default: return nil
        }
    }
}
