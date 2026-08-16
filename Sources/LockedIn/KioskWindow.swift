import AppKit

final class PrimaryKioskWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

final class FillerKioskWindow: NSWindow {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

private enum KioskWindowRole {
    case primary
    case filler
}

@MainActor
final class KioskWindowController {
    private let webController: WebController
    private var primaryWindow: NSWindow?
    private var fillerWindows: [NSWindow] = []
    private var screenParametersObserver: NSObjectProtocol?
    private var isShowing = false

    init(webController: WebController) {
        self.webController = webController
    }

    func show() {
        isShowing = true
        rebuildWindows()

        guard screenParametersObserver == nil else { return }
        screenParametersObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isShowing else { return }
                self.rebuildWindows()
            }
        }
    }

    func close() {
        isShowing = false
        if let screenParametersObserver {
            NotificationCenter.default.removeObserver(screenParametersObserver)
            self.screenParametersObserver = nil
        }
        closeWindows()
    }

    private func rebuildWindows() {
        closeWindows()

        let screens = NSScreen.screens
        guard let webScreen = NSScreen.main ?? screens.first else { return }

        let webWindow = makeWindow(
            for: webScreen,
            contentView: webController.view,
            role: .primary
        )
        primaryWindow = webWindow

        fillerWindows = screens.filter { $0 != webScreen }.map { screen in
            makeWindow(for: screen, contentView: NSView(), role: .filler)
        }

        webWindow.makeKeyAndOrderFront(nil)
    }

    private func closeWindows() {
        primaryWindow?.close()
        fillerWindows.forEach { $0.close() }
        primaryWindow = nil
        fillerWindows = []
    }

    private func makeWindow(
        for screen: NSScreen,
        contentView: NSView,
        role: KioskWindowRole
    ) -> NSWindow {
        let window: NSWindow = switch role {
        case .primary:
            PrimaryKioskWindow(
                contentRect: screen.frame,
                styleMask: [.borderless],
                backing: .buffered,
                defer: false,
                screen: screen
            )
        case .filler:
            FillerKioskWindow(
                contentRect: screen.frame,
                styleMask: [.borderless],
                backing: .buffered,
                defer: false,
                screen: screen
            )
        }
        window.level = .screenSaver
        window.backgroundColor = .black
        window.isOpaque = true
        window.hasShadow = false
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        window.setFrame(screen.frame, display: true)
        window.contentView = contentView
        window.orderFrontRegardless()
        return window
    }
}
