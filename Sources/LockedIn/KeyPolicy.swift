struct KeyModifiers: OptionSet, Sendable {
    let rawValue: UInt8

    static let command = Self(rawValue: 1 << 0)
    static let option = Self(rawValue: 1 << 1)
    static let control = Self(rawValue: 1 << 2)
    static let shift = Self(rawValue: 1 << 3)
    static let function = Self(rawValue: 1 << 4)
    static let capsLock = Self(rawValue: 1 << 5)
}

enum KeyInput: Equatable, Sendable {
    case keyboard(keyCode: UInt16, modifiers: KeyModifiers)
    case auxiliary(keyType: Int)
}

enum KeyDecision: Equatable, Sendable {
    case passThrough
    case swallow
    case quit
}

enum KeyPolicy {
    private static let allowedKeyCodes: Set<UInt16> = [
        0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 11, 12, 13, 14, 15, 16, 17,
        31, 32, 34, 35, 37, 38, 40, 45, 46,
        18, 19, 20, 21, 22, 23, 25, 26, 28, 29,
        36, 49, 123, 124, 125, 126,
    ]
    private static let allowedAuxiliaryKeyTypes: Set<Int> = [0, 1, 2, 3, 7]
    private static let quitModifiers: KeyModifiers = [.control, .option, .command]
    private static let qKeyCode: UInt16 = 12

    static func decision(for input: KeyInput) -> KeyDecision {
        switch input {
        case let .keyboard(keyCode, modifiers):
            if keyCode == qKeyCode, modifiers == quitModifiers { return .quit }
            return modifiers.isEmpty && allowedKeyCodes.contains(keyCode) ? .passThrough : .swallow
        case let .auxiliary(keyType):
            return allowedAuxiliaryKeyTypes.contains(keyType) ? .passThrough : .swallow
        }
    }
}
