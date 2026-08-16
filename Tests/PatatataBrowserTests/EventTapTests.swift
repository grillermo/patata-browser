import AppKit
import Testing
@testable import PatatataBrowser

@MainActor
@Suite("Event tap")
struct EventTapTests {
    @Test func failedSystemEventConversionProducesNoInput() throws {
        let event = try #require(CGEvent(source: nil))

        #expect(EventTap.auxiliaryInput(from: event) == nil)
    }

    @Test func approvedMediaKeyTypesArePreserved() throws {
        for keyType in [0, 1, 2, 3, 7] {
            let data1 = keyType << 16
            let nsEvent = try #require(NSEvent.otherEvent(
                with: .systemDefined,
                location: .zero,
                modifierFlags: [],
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                subtype: 8,
                data1: data1,
                data2: 0
            ))
            let event = try #require(nsEvent.cgEvent)

            #expect(EventTap.auxiliaryInput(from: event) == .auxiliary(keyType: keyType))
        }
    }
}
