import IOKit.pwr_mgt

final class NoSleepAssertion {
    private var assertionID: IOPMAssertionID?

    func start() {
        guard assertionID == nil else { return }

        var newID: IOPMAssertionID = 0
        let result = IOPMAssertionCreateWithName(
            kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            "Patatata Browser kiosk session" as CFString,
            &newID
        )

        if result == kIOReturnSuccess {
            assertionID = newID
        }
    }

    func stop() {
        guard let assertionID else { return }

        IOPMAssertionRelease(assertionID)
        self.assertionID = nil
    }

    deinit {
        stop()
    }
}
