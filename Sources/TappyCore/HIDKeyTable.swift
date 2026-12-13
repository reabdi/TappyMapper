/// Maps HID keyboard usages (page 0x07) to macOS virtual key codes and readable names.
public enum HIDKeyTable {
    private static let table: [UInt32: (code: UInt16, name: String)] = {
        var t: [UInt32: (UInt16, String)] = [:]
        let letters: [UInt16] = [0, 11, 8, 2, 14, 3, 5, 4, 34, 38, 40, 37, 46, 45, 31, 35, 12, 15, 1, 17, 32, 9, 13, 7, 16, 6]
        for (i, code) in letters.enumerated() {
            t[UInt32(0x04 + i)] = (code, String(UnicodeScalar(UInt8(65 + i))))
        }
        let digits: [UInt16] = [18, 19, 20, 21, 23, 22, 26, 28, 25, 29] // 1…9, 0
        for (i, code) in digits.enumerated() {
            t[UInt32(0x1E + i)] = (code, i == 9 ? "0" : String(i + 1))
        }
        let fKeys: [UInt16] = [122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111]
        for (i, code) in fKeys.enumerated() {
            t[UInt32(0x3A + i)] = (code, "F\(i + 1)")
        }
        let highFKeys: [UInt16] = [105, 107, 113, 106, 64, 79, 80, 90] // F13…F20
        for (i, code) in highFKeys.enumerated() {
            t[UInt32(0x68 + i)] = (code, "F\(i + 13)")
        }
        let punctuation: [(UInt32, UInt16, String)] = [
            (0x2D, 27, "-"), (0x2E, 24, "="), (0x2F, 33, "["), (0x30, 30, "]"), (0x31, 42, "\\"),
            (0x33, 41, ";"), (0x34, 39, "'"), (0x35, 50, "`"), (0x36, 43, ","), (0x37, 47, "."), (0x38, 44, "/"),
        ]
        for (usage, code, name) in punctuation { t[usage] = (code, name) }
        t[0x28] = (36, "Return")
        t[0x29] = (53, "Escape")
        t[0x2A] = (51, "Delete")
        t[0x2B] = (48, "Tab")
        t[0x2C] = (49, "Space")
        t[0x4A] = (115, "Home")
        t[0x4B] = (116, "Page Up")
        t[0x4C] = (117, "Forward Delete")
        t[0x4D] = (119, "End")
        t[0x4E] = (121, "Page Down")
        t[0x4F] = (124, "Right Arrow")
        t[0x50] = (123, "Left Arrow")
        t[0x51] = (125, "Down Arrow")
        t[0x52] = (126, "Up Arrow")
        return t
    }()

    public static func macKeyCode(forKeyboardUsage usage: UInt32) -> UInt16? { table[usage]?.code }
    public static func name(forKeyboardUsage usage: UInt32) -> String? { table[usage]?.name }
}
