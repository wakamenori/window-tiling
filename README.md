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
| `Control+Option+Return` | Maximize the focused window. |
| `Control+Option+Left Arrow` | Snap the focused window left and show candidates for the right half. |
| `Control+Option+Right Arrow` | Snap the focused window right and show candidates for the left half. |

In the picker, use the arrow keys to select a window and press `Return` to place it. You can also click a window to place it. For quicker selection, hold `Control` and press `N` to move down or `P` to move up. Once the selection moves, release `Control` to place the selected window.

Press `Esc`, `Control+Esc`, or `Control+G` to close the picker. The first window stays in place.

## Start at login

In **System Settings → General**, open **Login Items** or **Login Items & Extensions**, depending on your macOS version. Add `~/Applications/Window Tiling.app` to **Open at Login**.

## Run tests

```sh
./scripts/build --test
```
