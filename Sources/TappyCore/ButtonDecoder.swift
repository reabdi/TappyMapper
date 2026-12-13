/// What one HID input value from the Tappy means.
public enum DecodedInput: Equatable, Sendable {
    case press(ButtonID)
    case release(ButtonID)
    /// A digitizer (screen-tap) report: macOS ignores these, so they can't be remapped.
    case touch
    case ignored
}

public struct ButtonDecoder: Sendable {
    public init() {}

    public mutating func decode(usagePage: UInt32, usage: UInt32, value: Int) -> DecodedInput {
        switch usagePage {
        case 0x07: // Keyboard
            // 0/1/0xFFFFFFFF are "no key"/rollover; 0xE0–0xE7 are modifiers, not buttons.
            guard (0x04...0xDF).contains(usage) else { return .ignored }
        case 0x0C: // Consumer
            guard usage != 0 else { return .ignored }
        case 0x0D: // Digitizer
            return value != 0 ? .touch : .ignored
        default:
            return .ignored
        }
        let id = ButtonID(usagePage, usage)
        return value != 0 ? .press(id) : .release(id)
    }
}
