# patatata-browser — a kiosk browser for tinyfingers.net

## Goal

A minimal macOS app that opens `https://tinyfingers.net/` fullscreen and locks the
machine down so small children can bash the keyboard without escaping the page.
Quits only on Ctrl-Option-Cmd-Q.

Target: macOS Sonoma and Sequoia (developed on 15.7.7, Xcode 26.3, Swift 6.2).

## Decisions

- **Allowed to the page:** A–Z, 0–9, spacebar, arrow keys, Return, and all pointer input.
- **Allowed to the system:** volume up/down/mute, brightness up/down.
- **Pointer:** everything passes through. Trackpad gestures are not an escape route
  because disabling process switching also kills three-finger space swipes and
  Mission Control gestures.
- **Lockdown level:** full kiosk — fullscreen on all displays, menu bar and Dock
  hidden, Cmd-Tab and force-quit disabled, screen kept awake, navigation locked to
  `tinyfingers.net`.

## Stack

Native Swift: a SwiftPM executable plus a small script that assembles the
`PatatataBrowser.app` bundle. No Electron, no Node, no runtime to install; ~500 lines
total, launches instantly.

This is the only stack where F-keys and Mission Control can be reliably swallowed.
Electron's `globalShortcut` cannot intercept system-reserved keys.

The page renders in a `WKWebView` — the same engine as Safari, so tinyfingers
behaves identically to what the kids already know.

**Hard requirement:** the app needs Accessibility permission (System Settings →
Privacy & Security → Accessibility), granted once. `CGEventTap` is the only API on
macOS that sees keys before the system does. Without it, Esc and F3 are
unblockable.

## Components

| Unit | Responsibility |
|---|---|
| `KeyPolicy` | Pure function: `(keycode, modifiers) → .passThrough / .swallow / .quit`. No system dependencies, fully unit-tested. |
| `EventTap` | Owns the `CGEventTap`. Asks `KeyPolicy` what to do, drops or forwards. Self-heals if macOS disables the tap on timeout. |
| `KioskWindow` | Borderless fullscreen window above the menu bar, plus black filler windows on any other displays. |
| `WebController` | Loads `https://tinyfingers.net/`, refuses navigation to any other host, shows a friendly "no internet" screen with a retry. |
| `AppDelegate` | Wires it together, sets presentation options, holds the no-sleep assertion. |

## Blocking, precisely

**Swallowed:** Esc, Tab, F1–F12 (as function keys), Mission Control, Spotlight,
Launchpad, Cmd-Tab, Cmd-Q, Cmd-W, Cmd-H, Cmd-M, Ctrl-Cmd-Q (lock screen),
force-quit, and every other modifier combination.

**Quits:** Ctrl-Option-Cmd-Q only.

**Cannot be blocked:** the power / Touch ID button. It is wired to the SMC and
sleeps or locks the machine before any app sees the press. No software on Apple
silicon can intercept it.

Two mitigations:

1. The app holds a no-display-sleep assertion, so a power-button press is the only
   thing that can blank the screen.
2. Optionally turn off "require password immediately after sleep" for this Mac, so
   a stray press means one more press to come back rather than a password prompt.
   This is a System Settings change, not code. *(Pending user decision.)*

## Safety

An event tap that swallows keys is a system-wide object, so the failure mode
matters. Three guards:

- The tap only swallows while Patatata Browser is the frontmost app.
- The tap dies with the process, so force-quitting from another machine or a
  reboot always restores the keyboard.
- If macOS disables the tap for slowness (`kCGEventTapDisabledByTimeout`), it
  re-enables itself rather than silently half-working.

## Testing

`KeyPolicy` and the URL allowlist get real unit tests via swift-testing — that is
where the logic lives and where a bug means a key leaks through. The window and
tap wiring is verified by hand against a checklist: press every key on the top
strip, confirm nothing happens.

## Known rough edge

macOS ties Accessibility permission to an app's code signature. With ad-hoc
signing, every rebuild asks for the permission again. Fine for a one-time build.
If iteration gets annoying, set up a stable self-signed certificate so it is
granted once forever. Start without it.

## Open questions

- Confirm Accessibility permission is acceptable.
- Include the display-sleep-password mitigation as a documented step?
