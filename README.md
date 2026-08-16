# patatata-browser

patatata-browser is a kiosk browser for tinyfingers.net.

## Requirements

- macOS 14 or 15
- Xcode 26.3 command-line tools
- Internet access

## Build and launch

Build the app bundle:

```bash
scripts/build-app.sh
```

Launch it:

```bash
open dist/PatatataBrowser.app
```

On first launch, enable Patatata Browser in System Settings → Privacy & Security → Accessibility, then relaunch it.

## Operator notes

- Quit only with Ctrl-Option-Command-Q.
- The power/Touch ID button cannot be intercepted; pressing it can still sleep or lock the Mac.
- On a dedicated child-use Mac, you may optionally disable “Require password after screen saver begins or display is turned off.” This reduces security and Patatata Browser never changes this setting.
- If the app misbehaves, reboot or terminate it remotely; the system-wide event tap dies with the process.
- Ad-hoc signing causes Accessibility permission to be requested after rebuilds. To retain trust, create a stable local code-signing certificate and build with:

  ```bash
  CODESIGN_IDENTITY="Patatata Browser Development" scripts/build-app.sh
  ```
