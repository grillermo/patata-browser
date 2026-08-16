# LockedIn Kiosk Browser Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a minimal native macOS kiosk app that displays `https://tinyfingers.net/` across all displays, permits only the specified child-safe inputs, and quits only on Ctrl-Option-Command-Q.

**Architecture:** A SwiftPM executable launches an AppKit application. Pure `KeyPolicy` and `URLPolicy` units contain all security-sensitive decisions; small adapters connect them to a session event tap and `WKWebView`, while `KioskWindowController` owns one content window plus black filler windows and `AppDelegate` owns process-wide lockdown state. A shell script assembles and signs the executable as `LockedIn.app`.

**Tech Stack:** Swift 6.2, SwiftPM, AppKit, WebKit (`WKWebView`), CoreGraphics (`CGEventTap`), ApplicationServices accessibility APIs, IOKit power assertions, swift-testing, macOS 14+.

## Global Constraints

- Target macOS Sonoma and Sequoia; develop and verify with macOS 15.7.7, Xcode 26.3, and Swift 6.2.
- Load only `https://tinyfingers.net/`; do not add Electron, Node, or another runtime.
- Pass all pointer input without observing or modifying it.
- Pass only unmodified A-Z, 0-9, Space, arrow keys, and Return to web content.
- Pass system volume up/down/mute and brightness up/down events.
- Swallow all other keyboard and system-defined media-key events while LockedIn is frontmost.
- Quit only for the exact Ctrl-Option-Command-Q key-down chord.
- Cover `KeyPolicy` and the URL allowlist with swift-testing; verify macOS window and event-tap wiring manually.
- Accessibility permission is a required first-run prerequisite; prompt for it and exit safely when it is absent.
- Document the display-sleep-password mitigation as optional; never change that system setting from code.
- Use ad-hoc signing by default and allow an explicit stable signing identity for repeat development builds.
- Keep the implementation near the spec's approximately 500-line target; do not add dependency-injection frameworks, third-party packages, or unrelated abstractions.

---

## File Structure

| Path | Responsibility |
|---|---|
| `Package.swift` | Declares the macOS executable, tests, platform floor, and Apple framework links. |
| `Sources/LockedIn/main.swift` | Creates and runs `NSApplication` while retaining its delegate. |
| `Sources/LockedIn/KeyPolicy.swift` | Defines pure key/media inputs and returns pass, swallow, or quit decisions. |
| `Sources/LockedIn/URLPolicy.swift` | Defines the exact HTTPS host allowlist. |
| `Sources/LockedIn/WebController.swift` | Hosts `WKWebView`, enforces `URLPolicy`, and owns offline/retry UI. |
| `Sources/LockedIn/EventTap.swift` | Converts Quartz events into policy inputs, filters them, and re-enables a timed-out tap. |
| `Sources/LockedIn/KioskWindow.swift` | Defines key-capable borderless windows and rebuilds them for the current display set. |
| `Sources/LockedIn/NoSleepAssertion.swift` | Acquires and releases the display-idle-sleep assertion. |
| `Sources/LockedIn/AppDelegate.swift` | Checks Accessibility, configures presentation lockdown, and wires all runtime owners together. |
| `Tests/LockedInTests/KeyPolicyTests.swift` | Exhaustively checks allowed keys, modifiers, quit behavior, F-keys, and media keys. |
| `Tests/LockedInTests/URLPolicyTests.swift` | Checks exact scheme/host acceptance and hostile lookalikes. |
| `Resources/Info.plist` | Supplies app bundle identity and minimum-system metadata. |
| `scripts/build-app.sh` | Builds, assembles, and signs `dist/LockedIn.app`. |
| `README.md` | Documents build, permission, launch, exit, limitations, and stable signing. |
| `docs/manual-test-checklist.md` | Provides the required keyboard, multi-display, navigation, sleep, and failure-mode acceptance run. |

---

### Task 1: Swift Package and Pure Key Policy

**Files:**
- Create: `Package.swift`
- Create: `Sources/LockedIn/KeyPolicy.swift`
- Create: `Tests/LockedInTests/KeyPolicyTests.swift`

**Interfaces:**
- Consumes: No earlier application interfaces.
- Produces: `KeyModifiers`, `KeyInput`, `KeyDecision`, and `KeyPolicy.decision(for:) -> KeyDecision` for `EventTap`.

- [ ] **Step 1: Declare the package and failing policy tests**

Create `Package.swift`:

```swift
// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "LockedIn",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "LockedIn", targets: ["LockedIn"])],
    targets: [
        .executableTarget(
            name: "LockedIn",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("IOKit"),
                .linkedFramework("WebKit"),
            ]
        ),
        .testTarget(name: "LockedInTests", dependencies: ["LockedIn"]),
    ]
)
```

Create `Tests/LockedInTests/KeyPolicyTests.swift` with concrete virtual key codes from `<HIToolbox/Events.h>`:

```swift
import Testing
@testable import LockedIn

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
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `swift test --filter KeyPolicyTests`

Expected: compilation fails because `KeyPolicy`, `KeyInput`, and `KeyModifiers` do not exist.

- [ ] **Step 3: Implement the pure policy**

Create `Sources/LockedIn/KeyPolicy.swift`:

```swift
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
```

The auxiliary values are the stable `NX_KEYTYPE_*` values for sound up/down, brightness up/down, and mute. Keep the numbers inside this pure unit so it has no AppKit/CoreGraphics dependency.

- [ ] **Step 4: Run the policy tests**

Run: `swift test --filter KeyPolicyTests`

Expected: all six tests pass.

- [ ] **Step 5: Commit**

```bash
git add Package.swift Sources/LockedIn/KeyPolicy.swift Tests/LockedInTests/KeyPolicyTests.swift
git commit -m "feat: define locked-in key policy"
```

---

### Task 2: Exact Navigation Allowlist

**Files:**
- Create: `Sources/LockedIn/URLPolicy.swift`
- Create: `Tests/LockedInTests/URLPolicyTests.swift`

**Interfaces:**
- Consumes: `Foundation.URL`.
- Produces: `URLPolicy.homeURL` and `URLPolicy.allows(_:) -> Bool` for `WebController`.

- [ ] **Step 1: Write hostile-input URL tests**

Create `Tests/LockedInTests/URLPolicyTests.swift`:

```swift
import Foundation
import Testing
@testable import LockedIn

@Suite("URL policy")
struct URLPolicyTests {
    @Test func exactHTTPSHostIsAllowed() throws {
        #expect(URLPolicy.allows(try #require(URL(string: "https://tinyfingers.net/"))))
        #expect(URLPolicy.allows(try #require(URL(string: "https://TINYFINGERS.NET/play?x=1"))))
    }

    @Test func otherSchemesAreRejected() throws {
        for value in ["http://tinyfingers.net/", "file:///tmp/page.html", "javascript:alert(1)"] {
            #expect(!URLPolicy.allows(try #require(URL(string: value))))
        }
    }

    @Test func lookalikeAndSubdomainHostsAreRejected() throws {
        for value in [
            "https://www.tinyfingers.net/",
            "https://evil.tinyfingers.net/",
            "https://tinyfingers.net.evil.example/",
            "https://tinyfingers.net@evil.example/",
        ] {
            #expect(!URLPolicy.allows(try #require(URL(string: value))))
        }
    }

    @Test func missingHostIsRejected() throws {
        #expect(!URLPolicy.allows(try #require(URL(string: "https:tinyfingers.net"))))
    }
}
```

- [ ] **Step 2: Verify the tests fail**

Run: `swift test --filter URLPolicyTests`

Expected: compilation fails because `URLPolicy` does not exist.

- [ ] **Step 3: Implement exact scheme and host matching**

Create `Sources/LockedIn/URLPolicy.swift`:

```swift
import Foundation

enum URLPolicy {
    static let homeURL = URL(string: "https://tinyfingers.net/")!

    static func allows(_ url: URL) -> Bool {
        url.scheme?.lowercased() == "https" && url.host?.lowercased() == "tinyfingers.net"
    }
}
```

- [ ] **Step 4: Run all pure policy tests**

Run: `swift test`

Expected: ten tests pass with no failures.

- [ ] **Step 5: Commit**

```bash
git add Sources/LockedIn/URLPolicy.swift Tests/LockedInTests/URLPolicyTests.swift
git commit -m "feat: restrict kiosk navigation host"
```

---

### Task 3: Web Content and Offline Retry UI

**Files:**
- Create: `Sources/LockedIn/WebController.swift`

**Interfaces:**
- Consumes: `URLPolicy.homeURL` and `URLPolicy.allows(_:)` from Task 2.
- Produces: `@MainActor final class WebController: NSViewController`, whose `view` is installed in the primary kiosk window and whose `loadHome()` retries the site.

- [ ] **Step 1: Implement the web view and a local error overlay**

Create `Sources/LockedIn/WebController.swift`. Use a `WKWebView` filling the controller view and a centered `NSStackView` containing the exact strings `No internet connection`, `Check the connection, then try again.`, and a `Retry` button. Configure Auto Layout in `loadView()`, make the overlay hidden initially, and implement:

```swift
@MainActor
final class WebController: NSViewController, WKNavigationDelegate, WKUIDelegate {
    private let webView = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())
    private let errorView = NSStackView()

    func loadHome() {
        errorView.isHidden = true
        webView.isHidden = false
        webView.load(URLRequest(url: URLPolicy.homeURL))
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        guard let url = navigationAction.request.url, URLPolicy.allows(url) else {
            decisionHandler(.cancel)
            return
        }
        if navigationAction.targetFrame == nil {
            webView.load(navigationAction.request)
            decisionHandler(.cancel)
        } else {
            decisionHandler(.allow)
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        errorView.isHidden = true
        webView.isHidden = false
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        showLoadError(error)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        showLoadError(error)
    }

    private func showLoadError(_ error: Error) {
        guard (error as NSError).code != NSURLErrorCancelled else { return }
        webView.isHidden = true
        errorView.isHidden = false
    }
}
```

Set `webView.navigationDelegate = self` and `webView.uiDelegate = self` before calling `loadHome()`. Connect the button with `#selector(retry)` and have `retry()` call `loadHome()`. Do not use an HTML error page, because a native overlay cannot accidentally escape the URL policy.

- [ ] **Step 2: Compile and run policy regressions**

Run: `swift test`

Expected: the package compiles and all ten policy tests pass.

- [ ] **Step 3: Commit**

```bash
git add Sources/LockedIn/WebController.swift
git commit -m "feat: add allowlisted web view with retry"
```

---

### Task 4: Frontmost-Scoped Self-Healing Event Tap

**Files:**
- Create: `Sources/LockedIn/EventTap.swift`

**Interfaces:**
- Consumes: `KeyPolicy.decision(for:)`, `KeyInput`, and `KeyModifiers` from Task 1; injected closures `isFrontmost: () -> Bool` and `onQuit: () -> Void`.
- Produces: `EventTap.start() throws` and `EventTap.stop()` for `AppDelegate`.

- [ ] **Step 1: Implement event conversion and filtering**

Create `EventTapError.permissionDenied` and an `@MainActor final class EventTap`. In `start()`, create an active `.cgSessionEventTap` at `.headInsertEventTap` for only `.keyDown`, `.keyUp`, `.flagsChanged`, and `.systemDefined`; add its run-loop source to `.main` in `.commonModes`. A null tap must throw `permissionDenied`.

Use this callback decision order:

```swift
private func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
        return Unmanaged.passUnretained(event)
    }
    guard isFrontmost() else { return Unmanaged.passUnretained(event) }
    if type == .flagsChanged { return nil }

    let input: KeyInput
    if type == .systemDefined {
        let data1 = NSEvent(cgEvent: event)?.data1 ?? 0
        input = .auxiliary(keyType: (data1 & 0xffff_0000) >> 16)
    } else {
        let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
        input = .keyboard(keyCode: keyCode, modifiers: Self.modifiers(from: event.flags))
    }

    switch KeyPolicy.decision(for: input) {
    case .passThrough:
        return Unmanaged.passUnretained(event)
    case .swallow:
        return nil
    case .quit:
        if type == .keyDown { onQuit() }
        return nil
    }
}
```

`modifiers(from:)` must map only `.maskCommand`, `.maskAlternate`, `.maskControl`, `.maskShift`, `.maskSecondaryFn`, and `.maskAlphaShift` into `KeyModifiers`. Deliberately ignore `.maskNumericPad`, because macOS sets it on arrow keys even when no modifier is held. `stop()` must remove the run-loop source, disable the tap, and nil both retained Core Foundation objects. The C callback must recover `EventTap` with `Unmanaged.fromOpaque(userInfo).takeUnretainedValue()`; the owner remains strongly held by `AppDelegate`. Declare the C callback `nonisolated`, then call `MainActor.assumeIsolated { owner.handle(type:event:) }`; this is valid because the tap source is installed only on `CFRunLoop.main` and keeps AppKit access explicit under Swift 6 isolation.

- [ ] **Step 2: Verify the adapter compiles without weakening strict concurrency**

Run: `swift test`

Expected: all tests pass and Swift 6 emits no concurrency errors. Keep event-tap work on the main run loop; do not add `@unchecked Sendable` to silence a compiler error.

- [ ] **Step 3: Commit**

```bash
git add Sources/LockedIn/EventTap.swift
git commit -m "feat: filter kiosk keyboard events"
```

---

### Task 5: Full-Display Kiosk Windows

**Files:**
- Create: `Sources/LockedIn/KioskWindow.swift`

**Interfaces:**
- Consumes: `WebController.view` from Task 3.
- Produces: `@MainActor final class KioskWindowController`, initialized with a `WebController`, with `show()` and `close()` lifecycle methods for `AppDelegate`.

- [ ] **Step 1: Implement a key-capable borderless window and display rebuild**

Create a private `KioskWindow: NSWindow` overriding `canBecomeKey` and `canBecomeMain` to return `true`. Implement `KioskWindowController` with one retained primary window and an array of filler windows. `show()` calls `rebuildWindows()` and observes `NSApplication.didChangeScreenParametersNotification`; `close()` removes the observer and closes every window.

`makeWindow(for:contentView:)` must use:

```swift
let window = KioskWindow(
    contentRect: screen.frame,
    styleMask: [.borderless],
    backing: .buffered,
    defer: false,
    screen: screen
)
window.level = .screenSaver
window.backgroundColor = .black
window.isOpaque = true
window.hasShadow = false
window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
window.setFrame(screen.frame, display: true)
window.contentView = contentView
window.orderFrontRegardless()
```

In `rebuildWindows()`, close old windows, choose `NSScreen.main ?? NSScreen.screens.first` for the web window, install the web controller view there, create a plain black `NSView` for every other screen, then call `makeKeyAndOrderFront(nil)` on the web window. Guard an empty screen list without crashing.

- [ ] **Step 2: Compile the window wiring**

Run: `swift test`

Expected: all tests pass and the package builds.

- [ ] **Step 3: Commit**

```bash
git add Sources/LockedIn/KioskWindow.swift
git commit -m "feat: cover every display with kiosk windows"
```

---

### Task 6: Accessibility, Presentation Lockdown, and No-Sleep Lifecycle

**Files:**
- Create: `Sources/LockedIn/NoSleepAssertion.swift`
- Create: `Sources/LockedIn/AppDelegate.swift`
- Create: `Sources/LockedIn/main.swift`

**Interfaces:**
- Consumes: `WebController`, `EventTap`, and `KioskWindowController` from Tasks 3-5.
- Produces: the runnable `LockedIn` executable and deterministic acquisition/release of all system-wide resources.

- [ ] **Step 1: Implement the display-sleep assertion owner**

Create `NoSleepAssertion` with an optional `IOPMAssertionID`. Its `start()` declares `var newID: IOPMAssertionID = 0` and calls:

```swift
let result = IOPMAssertionCreateWithName(
    kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
    IOPMAssertionLevel(kIOPMAssertionLevelOn),
    "LockedIn kiosk session" as CFString,
    &newID
)
```

Store `newID` only when `result == kIOReturnSuccess`. `stop()` calls `IOPMAssertionRelease(id)` and clears it; `deinit` also calls `stop()`. Import `IOKit.pwr_mgt`.

- [ ] **Step 2: Wire startup, permission failure, and cleanup**

Create an `@MainActor final class AppDelegate: NSObject, NSApplicationDelegate`. In `applicationDidFinishLaunching`:

1. Call `AXIsProcessTrustedWithOptions` with `kAXTrustedCheckOptionPrompt: true`.
2. If false, show an `NSAlert` explaining `System Settings → Privacy & Security → Accessibility`, say the app must be relaunched after enabling it, then terminate without creating an event tap.
3. Set `NSApp.presentationOptions` to `[.hideDock, .hideMenuBar, .disableProcessSwitching, .disableForceQuit, .disableSessionTermination, .disableHideApplication, .disableAppleMenu]`. Do not use newer presentation flags unavailable on the macOS 14 deployment target.
4. Create `WebController`, `KioskWindowController`, and `NoSleepAssertion`; show/start them.
5. Create `EventTap(isFrontmost: { NSRunningApplication.current.isActive }, onQuit: { DispatchQueue.main.async { NSApp.terminate(nil) } })`, retain it, and call `start()`.
6. If event-tap creation throws, restore `presentationOptions = []`, close windows, stop the power assertion, show a permission error, and terminate.
7. Call `NSApp.activate(ignoringOtherApps: true)` after windows exist.

Use this exact shutdown ordering in `applicationWillTerminate`: `eventTap.stop()`, `kioskWindowController.close()`, `noSleepAssertion.stop()`, then `NSApp.presentationOptions = []`.

Create `Sources/LockedIn/main.swift`:

```swift
import AppKit

let application = NSApplication.shared
let delegate = AppDelegate()
application.delegate = delegate
application.setActivationPolicy(.regular)
application.run()
withExtendedLifetime(delegate) {}
```

- [ ] **Step 3: Build the runnable executable**

Run: `swift build -c debug`

Expected: build completes and `.build/debug/LockedIn` exists.

- [ ] **Step 4: Run all automated tests**

Run: `swift test`

Expected: all ten policy tests pass.

- [ ] **Step 5: Commit**

```bash
git add Sources/LockedIn/NoSleepAssertion.swift Sources/LockedIn/AppDelegate.swift Sources/LockedIn/main.swift
git commit -m "feat: wire kiosk application lifecycle"
```

---

### Task 7: App Bundle, Operator Documentation, and Manual Acceptance

**Files:**
- Create: `Resources/Info.plist`
- Create: `scripts/build-app.sh`
- Create: `README.md`
- Create: `docs/manual-test-checklist.md`

**Interfaces:**
- Consumes: the release executable product named `LockedIn`.
- Produces: `dist/LockedIn.app`, signed with `${CODESIGN_IDENTITY:--}`, plus repeatable setup and acceptance instructions.

- [ ] **Step 1: Add bundle metadata and the assembly script**

Create an XML property list with `CFBundleExecutable=LockedIn`, `CFBundleIdentifier=net.tinyfingers.LockedIn`, `CFBundleName=LockedIn`, `CFBundleDisplayName=LockedIn`, `CFBundlePackageType=APPL`, `CFBundleShortVersionString=1.0.0`, `CFBundleVersion=1`, `LSMinimumSystemVersion=14.0`, `NSHighResolutionCapable=true`, and `NSPrincipalClass=NSApplication`.

Create executable `scripts/build-app.sh`:

```bash
#!/bin/zsh
set -euo pipefail

script_dir="${0:A:h}"
project_dir="${script_dir:h}"
configuration="${CONFIGURATION:-release}"
signing_identity="${CODESIGN_IDENTITY:--}"
app_path="${project_dir}/dist/LockedIn.app"
contents_path="${app_path}/Contents"

cd "${project_dir}"
swift build -c "${configuration}"
binary_path="$(swift build -c "${configuration}" --show-bin-path)/LockedIn"

rm -rf "${app_path}"
mkdir -p "${contents_path}/MacOS" "${contents_path}/Resources"
cp "${binary_path}" "${contents_path}/MacOS/LockedIn"
cp "${project_dir}/Resources/Info.plist" "${contents_path}/Info.plist"
codesign --force --sign "${signing_identity}" "${app_path}"
codesign --verify --deep --strict --verbose=2 "${app_path}"
print "Built ${app_path}"
```

Run: `chmod +x scripts/build-app.sh && scripts/build-app.sh`

Expected: `dist/LockedIn.app` exists and `codesign --verify` succeeds.

- [ ] **Step 2: Document setup and the safety escape hatch**

Write `README.md` with these exact operator facts:

- Requirements: macOS 14 or 15, Xcode 26.3 command-line tools, internet access.
- Build with `scripts/build-app.sh`; launch with `open dist/LockedIn.app`.
- On first launch, enable LockedIn in System Settings → Privacy & Security → Accessibility, then relaunch.
- Quit only with Ctrl-Option-Command-Q.
- The power/Touch ID button cannot be intercepted; pressing it can still sleep or lock the Mac.
- Optionally disable “Require password after screen saver begins or display is turned off” on a dedicated child-use Mac; this reduces security and is never changed by LockedIn.
- If the app misbehaves, reboot or terminate it remotely; the system-wide event tap dies with the process.
- Ad-hoc signing causes Accessibility permission to be requested after rebuilds. To retain trust, build with `CODESIGN_IDENTITY="LockedIn Development" scripts/build-app.sh` after creating a stable local code-signing certificate.

- [ ] **Step 3: Write the manual acceptance checklist**

Create `docs/manual-test-checklist.md` with checkboxes for:

- Clean first launch prompts for Accessibility and exits without swallowing keys.
- Relaunch after permission fills the primary screen with tinyfingers.net and every other attached display with black.
- Connecting/disconnecting a display rebuilds coverage without exposing the desktop.
- A-Z, 0-9, Space, arrows, Return, mouse buttons, scrolling, and pointer movement reach the page.
- Esc, Tab, Delete, F1-F12, playback keys, Launchpad, Mission Control, Spotlight, Cmd-Tab, Cmd-Q, Cmd-W, Cmd-H, Cmd-M, Ctrl-Cmd-Q, Option-Cmd-Esc, and modified letter/number keys do nothing.
- Volume up/down/mute and brightness up/down still affect the system.
- Ctrl-Option-Command-Q exits; adding Shift does not exit.
- Links and redirects to `http://tinyfingers.net`, subdomains, and unrelated hosts are canceled.
- With networking disabled, the friendly error UI appears; after restoring networking, Retry returns to the page.
- The display remains awake past the configured idle-display timeout.
- While another app is frontmost through an external/remote action, LockedIn no longer swallows keyboard input.
- After forced termination or reboot, normal keyboard shortcuts work.
- A deliberate power/Touch ID press still sleeps or locks, matching the documented hardware limitation.

- [ ] **Step 4: Run final automated and bundle verification**

Run:

```bash
swift test
scripts/build-app.sh
plutil -lint Resources/Info.plist
codesign --verify --deep --strict --verbose=2 dist/LockedIn.app
```

Expected: all tests pass, the release build succeeds, the plist reports `OK`, and signature verification exits zero.

- [ ] **Step 5: Perform the manual checklist on macOS 14 and 15**

Run every item in `docs/manual-test-checklist.md` on at least one Sonoma Mac and one Sequoia Mac, including a two-display configuration on one of them. Record the OS version, hardware, signing mode, and pass/fail result next to each run; do not release while a blocked-key or navigation item fails.

- [ ] **Step 6: Commit**

```bash
git add Resources/Info.plist scripts/build-app.sh README.md docs/manual-test-checklist.md
git commit -m "build: package and document LockedIn app"
```

---

## Primary API References

- [NSApplication.PresentationOptions](https://developer.apple.com/documentation/appkit/nsapplication/presentationoptions-swift.struct) documents kiosk presentation flags and their required combinations.
- [CGEvent.tapCreate](https://developer.apple.com/documentation/coregraphics/cgevent/tapcreate(tap:place:options:eventsofinterest:callback:userinfo:)) documents accessibility-gated active event taps and run-loop attachment.
- [CGEventType](https://developer.apple.com/documentation/coregraphics/cgeventtype) documents timeout/user-input disable notifications.
- [WKNavigationDelegate](https://developer.apple.com/documentation/webkit/wknavigationdelegate) documents navigation policy and load-failure callbacks.
- [IOPMAssertionCreateWithName](https://developer.apple.com/documentation/iokit/1557134-iopmassertioncreatewithname) documents the display-idle-sleep assertion lifecycle.
