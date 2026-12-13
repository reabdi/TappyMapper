/// What the app should do in response to one Tappy input.
public enum RouterEffect: Equatable, Sendable {
    case perform(Action, ButtonID, down: Bool)
    case detected(ButtonID)
    case touchDetected
    case nothing
}

/// Decides between "learn this button" (detect mode) and "remap this press" (normal mode).
public struct InputRouter: Sendable {
    public var detecting = false
    private var tracker = PressTracker()
    private var swallowRelease: Set<ButtonID> = []

    public init() {}

    /// Ends every press still in progress (device gone, HID restarted, app quitting):
    /// returns the actions whose key-up must still be sent so nothing stays held down.
    public mutating func releaseAll() -> [(Action, ButtonID)] {
        swallowRelease.removeAll()
        return tracker.releaseAll()
    }

    public mutating func handle(_ input: DecodedInput, config: inout Config, frontmostBundleID: String?,
                                heldModifiers: ModifierSet = []) -> RouterEffect {
        switch input {
        case .ignored:
            return .nothing
        case .touch:
            return detecting ? .touchDetected : .nothing
        case .press(let button):
            // A new press means any earlier release we meant to swallow was lost.
            swallowRelease.remove(button)
            if !config.knownButtons.contains(button) {
                config.knownButtons.append(button)
            }
            if detecting {
                detecting = false
                swallowRelease.insert(button)
                return .detected(button)
            }
            var action = resolve(button, config: config, frontmostBundleID: frontmostBundleID)
            // "Original" keyboard keys are re-sent with whatever modifiers the Tappy held with them.
            if action == .original, button.usagePage == 0x07,
               let code = HIDKeyTable.macKeyCode(forKeyboardUsage: button.usage) {
                action = .keyCombo(KeyCombo(keyCode: code, modifiers: heldModifiers))
            }
            tracker.press(button, action: action)
            return .perform(action, button, down: true)
        case .release(let button):
            if swallowRelease.remove(button) != nil { return .nothing }
            guard let action = tracker.release(button) else { return .nothing }
            return .perform(action, button, down: false)
        }
    }
}
