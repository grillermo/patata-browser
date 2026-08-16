import Testing
@testable import PatatataBrowser

@Suite("Key policy")
struct KeyPolicyTests {
    private let allowed: [UInt16] = [
        0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 11, 12, 13, 14, 15, 16, 17,
        31, 32, 34, 35, 37, 38, 40, 45, 46,
        18, 19, 20, 21, 22, 23, 25, 26, 28, 29,
        36, 49, 123, 124, 125, 126,
    ]

    @Test func allowedPlainKeysPass() {
        for keyCode in allowed {
            #expect(KeyPolicy.decision(for: .keyboard(keyCode: keyCode, modifiers: [])) == .passThrough)
        }
    }

    @Test func exactQuitChordQuitsOnlyOnQ() {
        let chord: KeyModifiers = [.control, .option, .command]
        #expect(KeyPolicy.decision(for: .keyboard(keyCode: 12, modifiers: chord)) == .quit)
        #expect(KeyPolicy.decision(for: .keyboard(keyCode: 13, modifiers: chord)) == .swallow)
        #expect(KeyPolicy.decision(for: .keyboard(keyCode: 12, modifiers: [chord, .shift])) == .swallow)
    }

    @Test func anySemanticModifierSwallowsOtherwiseAllowedKeys() {
        let modifiers: [KeyModifiers] = [.command, .option, .control, .shift, .function, .capsLock]
        for modifier in modifiers {
            #expect(KeyPolicy.decision(for: .keyboard(keyCode: 0, modifiers: modifier)) == .swallow)
        }
    }

    @Test func escapeTabAndFunctionKeysAreSwallowed() {
        let blocked: [UInt16] = [53, 48, 122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111]
        for keyCode in blocked {
            #expect(KeyPolicy.decision(for: .keyboard(keyCode: keyCode, modifiers: [])) == .swallow)
        }
    }

    @Test func onlyApprovedAuxiliaryKeysPass() {
        for keyType in [0, 1, 2, 3, 7] {
            #expect(KeyPolicy.decision(for: .auxiliary(keyType: keyType)) == .passThrough)
        }
        for keyType in [4, 8, 16, 19] {
            #expect(KeyPolicy.decision(for: .auxiliary(keyType: keyType)) == .swallow)
        }
    }

    @Test func unknownKeysAreSwallowedByDefault() {
        #expect(KeyPolicy.decision(for: .keyboard(keyCode: 51, modifiers: [])) == .swallow)
        #expect(KeyPolicy.decision(for: .keyboard(keyCode: 500, modifiers: [])) == .swallow)
    }
}
