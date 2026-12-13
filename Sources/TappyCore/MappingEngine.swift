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
}
