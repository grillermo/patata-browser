# Manual Acceptance Checklist

Run every item on at least one macOS 14 Sonoma Mac and one macOS 15 Sequoia Mac, including a two-display configuration on one of them. Record the OS version, hardware, signing mode, and pass/fail result next to each run. Do not release while a blocked-key or navigation item fails.

## Run record

- Date:
- macOS version:
- Hardware:
- Display configuration:
- Signing mode:
- Tester:
- Overall result:

## Checklist

- [ ] Clean first launch prompts for Accessibility and exits without swallowing keys.
- [ ] Relaunch after permission fills the primary screen with tinyfingers.net and every other attached display with black.
- [ ] Connecting/disconnecting a display rebuilds coverage without exposing the desktop.
- [ ] A-Z, 0-9, Space, arrows, Return, mouse buttons, scrolling, and pointer movement reach the page.
- [ ] Esc, Tab, Delete, F1-F12, playback keys, Launchpad, Mission Control, Spotlight, Cmd-Tab, Cmd-Q, Cmd-W, Cmd-H, Cmd-M, Ctrl-Cmd-Q, Option-Cmd-Esc, and modified letter/number keys do nothing.
- [ ] Volume up/down/mute and brightness up/down still affect the system.
- [ ] Ctrl-Option-Command-Q exits; adding Shift does not exit.
- [ ] Links and redirects to `http://tinyfingers.net`, subdomains, and unrelated hosts are canceled.
- [ ] With networking disabled, the friendly error UI appears; after restoring networking, Retry returns to the page.
- [ ] The display remains awake past the configured idle-display timeout.
- [ ] While another app is frontmost through an external/remote action, Patatata Browser no longer swallows keyboard input.
- [ ] After forced termination or reboot, normal keyboard shortcuts work.
- [ ] A deliberate power/Touch ID press still sleeps or locks, matching the documented hardware limitation.
