# Window Tiling

A macOS background app with no menu bar or Dock icon. SwiftPM builds the Swift 6 targets with the Command Line Tools.

- `Sources/WindowTiling/` is the macOS app executable.
- `Sources/WindowTilingCore/` is the library for logic that can run without AppKit or ApplicationServices. Add pure logic here so the test executable can exercise it.
- `Tests/` is the `WindowTilingTests` executable. To add a suite, put an `NSObject` subclass that conforms to `TestSuite` in a Swift file here. Use `runner.run` to name cases and `test.expect` to assert results.

## Build and run

- `./scripts/build` builds, signs, and installs `~/Applications/Window Tiling.app`. It does not restart a running copy: quit the app first, then reopen it after the build, or the old binary keeps running.
- `./scripts/build --test` runs strict Swift lint, builds all targets, and runs the test executable.
- Format every Swift file with `xcrun swift-format format -i -r .`.
- Opening the app while it runs shows the settings window. That is the only way to reach it.

## Investigating placement problems

Every placement is logged at `notice` level, and failures at `error` level, under subsystem `com.wakamenori.window-tiling`. Read past events instead of asking the user to reproduce them. Use the full path, because zsh has its own `log` builtin that silently prints nothing:

```sh
/usr/bin/log show --last 1d --predicate 'subsystem == "com.wakamenori.window-tiling"'
```

Each placement logs the app bundle ID, screen bounds, work area, the frame before the move, the requested frame, the applied frame, and whether they matched.

## Shortcuts

Global hotkeys are registered with Carbon `RegisterEventHotKey` in `Sources/WindowTiling/Shortcuts.swift`. Each placement has a primary key (Return or an arrow) and an alias (K, H, L). The settings window opens on launch only when a primary key fails to register. While the picker is open, ⌃⌥K moves the selection up instead of maximizing.
