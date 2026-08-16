import AppKit
import Testing
@testable import PatatataBrowser

@MainActor
@Suite("Kiosk windows")
struct KioskWindowTests {
    @Test func onlyPrimaryWindowCanBecomeKeyAndMain() {
        let contentRect = NSRect(x: 0, y: 0, width: 100, height: 100)
        let primary = PrimaryKioskWindow(
            contentRect: contentRect,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        let filler = FillerKioskWindow(
            contentRect: contentRect,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )

        #expect(primary.canBecomeKey)
        #expect(primary.canBecomeMain)
        #expect(!filler.canBecomeKey)
        #expect(!filler.canBecomeMain)
    }
}
