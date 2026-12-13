/// Keeps the Tappy's own key presses from reaching macOS.
///
/// macOS won't let an ordinary app take exclusive hold of a keyboard-type device, so instead
/// the Tappy's keys are remapped (for the Tappy only, via `hidutil`'s UserKeyMapping) to spare
/// keys no Mac keyboard has, and an event tap drops those spare keys. The app still reads the
/// Tappy's real button codes over a shared connection and sends the chosen action itself.
public enum Silencer {
    public struct Assignment: Equatable, Sendable {
        public let source: ButtonID
        public let spareUsage: UInt32

        public init(source: ButtonID, spareUsage: UInt32) {
            self.source = source
            self.spareUsage = spareUsage
        }
    }

    /// F13, F16…F20. F14/F15 are skipped: some setups treat them as brightness keys.
    public static let spareKeyboardUsages: [UInt32] = [0x68, 0x6B, 0x6C, 0x6D, 0x6E, 0x6F]
    public static let spareMacKeyCodes: Set<UInt16> = [105, 106, 64, 79, 80, 90]

    /// The consumer keys in the Tappy's report descriptor: Vol−, Vol+, Scan Previous, Scan Next.
    public static let tappyConsumerButtons: [ButtonID] = [
        ButtonID(0x0C, 0xEA), ButtonID(0x0C, 0xE9), ButtonID(0x0C, 0xB6), ButtonID(0x0C, 0xB5),
    ]

    /// Which Tappy codes to remap, and to which spare key. The descriptor's consumer keys come
    /// first so they're silenced before any button has been detected.
    public static func assignments(known: [ButtonID]) -> [Assignment] {
        var sources: [ButtonID] = []
        for button in tappyConsumerButtons + known where isRemappable(button) && !sources.contains(button) {
            sources.append(button)
        }
        return zip(sources, spareKeyboardUsages).map { Assignment(source: $0, spareUsage: $1) }
    }

    private static func isRemappable(_ button: ButtonID) -> Bool {
        switch button.usagePage {
        case 0x0C: return button.usage != 0
        case 0x07: return (0x04...0xDF).contains(button.usage) && !spareKeyboardUsages.contains(button.usage)
        default: return false
        }
    }

    /// The `hidutil property --set` argument. An empty list clears the remap.
    public static func userKeyMappingJSON(_ assignments: [Assignment]) -> String {
        let items = assignments.map {
            let src = UInt64($0.source.usagePage) << 32 | UInt64($0.source.usage)
            let dst = UInt64(0x07) << 32 | UInt64($0.spareUsage)
            return #"{"HIDKeyboardModifierMappingSrc":\#(src),"HIDKeyboardModifierMappingDst":\#(dst)}"#
        }
        return #"{"UserKeyMapping":[\#(items.joined(separator: ","))]}"#
    }
}
