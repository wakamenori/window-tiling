# Window Tiling

A macOS background app with no menu bar or Dock icon. Swift 6 sources in `Sources/`, built with plain `swiftc` by `scripts/build` (no Xcode project, no SwiftPM).

## Build and run

- `./scripts/build` builds, signs, and installs `~/Applications/Window Tiling.app`. It does not restart a running copy: quit the app first, then reopen it after the build, or the old binary keeps running.
- `./scripts/build --test` runs strict Swift lint, type-checks the app, and runs the geometry tests.
- Format the app and tests with `xcrun swift-format format -i -r Sources Tests`.
- Opening the app while it runs shows the settings window. That is the only way to reach it.

## Investigating placement problems

Every placement is logged at `notice` level, and failures at `error` level, under subsystem `com.wakamenori.window-tiling`. Read past events instead of asking the user to reproduce them:

```sh
log show --last 1d --predicate 'subsystem == "com.wakamenori.window-tiling"'
```

Each placement logs the app bundle ID, screen bounds, work area, the frame before the move, the requested frame, the applied frame, and whether they matched.

## Shortcuts

Global hotkeys are registered with Carbon `RegisterEventHotKey` in `Sources/Shortcuts.swift`. Each placement has a primary key (Return or an arrow) and an alias (K, H, L). The settings window opens on launch only when a primary key fails to register. While the picker is open, ⌃⌥K moves the selection up instead of maximizing.
