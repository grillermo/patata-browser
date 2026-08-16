import AppKit
@preconcurrency import ApplicationServices

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var webController: WebController?
    private var eventTap: EventTap?
    private var kioskWindowController: KioskWindowController?
    private var noSleepAssertion: NoSleepAssertion?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let accessibilityOptions = [
            kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true,
        ] as CFDictionary

        guard AXIsProcessTrustedWithOptions(accessibilityOptions) else {
            showAccessibilityError(
                "LockedIn requires Accessibility access to secure the kiosk. "
                    + "Open System Settings → Privacy & Security → Accessibility, "
                    + "enable LockedIn, then relaunch the app."
            )
            NSApp.terminate(nil)
            return
        }

        NSApp.presentationOptions = [
            .hideDock,
            .hideMenuBar,
            .disableProcessSwitching,
            .disableForceQuit,
            .disableSessionTermination,
            .disableHideApplication,
            .disableAppleMenu,
        ]

        let webController = WebController()
        let kioskWindowController = KioskWindowController(webController: webController)
        let noSleepAssertion = NoSleepAssertion()

        self.webController = webController
        self.kioskWindowController = kioskWindowController
        self.noSleepAssertion = noSleepAssertion

        kioskWindowController.show()
        noSleepAssertion.start()

        let eventTap = EventTap(
            isFrontmost: { NSRunningApplication.current.isActive },
            onQuit: {
                DispatchQueue.main.async {
                    NSApp.terminate(nil)
                }
            }
        )
        self.eventTap = eventTap

        do {
            try eventTap.start()
        } catch {
            eventTap.stop()
            NSApp.presentationOptions = []
            kioskWindowController.close()
            noSleepAssertion.stop()
            showAccessibilityError(
                "LockedIn could not start its kiosk keyboard protection. "
                    + "Verify that LockedIn is enabled in System Settings → Privacy & Security "
                    + "→ Accessibility, then relaunch the app."
            )
            NSApp.terminate(nil)
            return
        }

        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationWillTerminate(_ notification: Notification) {
        eventTap?.stop()
        kioskWindowController?.close()
        noSleepAssertion?.stop()
        NSApp.presentationOptions = []
    }

    private func showAccessibilityError(_ informativeText: String) {
        let alert = NSAlert()
        alert.alertStyle = .critical
        alert.messageText = "Accessibility Permission Required"
        alert.informativeText = informativeText
        alert.addButton(withTitle: "Quit")
        alert.runModal()
    }
}
