# Window Tiling

Window Tiling is a keyboard-driven window manager for macOS. Snap a window to the left or right half of your display, then pick a second window for the other half. The app runs in the background without a menu bar or Dock icon.

## Install

You need macOS 14 or later and Xcode or the Command Line Tools with Swift 6. Clone this repository and run these commands from its root:

```sh
./scripts/build
open "$HOME/Applications/Window Tiling.app"
```

`./scripts/build` installs the signed app in `~/Applications`. The first build creates a local signing certificate, and later builds reuse it. To update the app, quit it from its settings window, then run the same commands again.

## Grant permissions

1. In **System Settings → Privacy & Security → Accessibility**, allow **Window Tiling** to move and resize windows.
2. To see thumbnails in the window picker, allow **Window Tiling** to record the screen in **Privacy & Security**. If macOS asks, quit and reopen the app. Until you grant permission, the picker shows app icons and window titles.

To reopen the app's settings window, open **Window Tiling** from Finder or Spotlight.

## Keyboard shortcuts

| Shortcut | Action |
| --- | --- |
| `Control+Option+Return` or `Control+Option+K` | Maximize the focused window. |
| `Control+Option+Left Arrow` or `Control+Option+H` | Snap the focused window left and show candidates for the right half. |
| `Control+Option+Right Arrow` or `Control+Option+L` | Snap the focused window right and show candidates for the left half. |

In the picker, use the arrow keys to select a window and press `Return` to place it. You can also click a window to place it. For quicker selection, hold `Control` and press `N` or `J` to move down, or `P` or `K` to move up. The selection wraps from the last window to the first and back. You can keep `Option` held too, so after `Control+Option+H` you can press `J` or `K` without letting go. While the picker is open, `Control+Option+K` moves the selection up instead of maximizing. Once the selection moves, release `Control` to place the selected window.

Press `Esc`, `Control+Esc`, or `Control+G` to close the picker. The first window stays in place.

## Start at login

Open the settings window and select **ログイン時に起動**. If macOS asks for approval, allow **Window Tiling** in **System Settings → General → Login Items**.

## Troubleshooting

The settings window lists every shortcut. If another app already uses one of them, the window marks that shortcut with ⚠.

Window Tiling logs every placement to the macOS system log, so you can look back at a problem without reproducing it. Each entry shows the app, the display, and the window frame before the move, the frame it requested, and the frame macOS applied. macOS deletes old entries on its own, usually after a few days to a few weeks.

```sh
/usr/bin/log show --last 1d --predicate 'subsystem == "com.wakamenori.window-tiling"'
```

## Run tests

Run strict Swift lint, build all SwiftPM targets, and run the test executable.

```sh
./scripts/build --test
```

The app executable lives in `Sources/WindowTiling/`. Put pure logic in the `WindowTilingCore` library under `Sources/WindowTilingCore/` so tests can run it without AppKit or ApplicationServices.

To add tests, add a case to an existing suite or create a Swift file in `Tests/` with an `NSObject` subclass that conforms to `TestSuite`. Call `runner.run` to name each case and `test.expect` to check its results. The `WindowTilingTests` executable discovers the new suite when it runs.

Format every Swift file with `xcrun swift-format format -i -r .`.
