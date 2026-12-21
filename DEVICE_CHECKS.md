# Checks only a person on a Mac can make

Linux cloud agents (Antigravity and Amp orbs) compile and test `PlacerCore` only. Everything below needs the AppKit target, a real display and WindowPlacer allowed in System Settings › Privacy & Security › System & App Protection Override on macOS 27.3 and later (Device Control and Data Access on 27.0 to 27.2, Accessibility on 13 to 26).

## Build and test

```sh
bash .agents/setup
scripts/verify.sh
scripts/icon.sh
scripts/score --no-gate
```

Commit `apps/app/assets/Assets.car` and `AppIcon.icns` that `scripts/icon.sh` writes. The first run is also the first time the AppKit code compiles; fix any compiler error before anything else.

## Permission

1. `bun run install:app`, then press ⌃⌥← in any app. macOS asks for access. Allow WindowPlacer in System & App Protection Override on macOS 27.3 and later (Device Control and Data Access on 27.0 to 27.2, Accessibility on 13 to 26).
2. Before the permission, the menu shows "Allow WindowPlacer in System & App Protection Override…" at the top (with the list name of the running macOS) and a shortcut press beeps. After it, the item is gone.
3. On macOS 27.3 or later, allow WindowPlacer for one chosen app only. A shortcut in another app beeps, and the menu then shows "Allow Access to Place <App> Windows…" at the top. Note which error the refused call returned: the app expects `kAXErrorAPIDisabled`, and treats `kAXErrorCannotComplete` as a slow app. Check that the item opens the pane that holds the per-app choice, then allow the app: its next shortcut places the window and the item is gone.
4. A rebuild changes the ad-hoc signature, and macOS then asks again. Remove the old WindowPlacer entry in System Settings › Privacy & Security › System & App Protection Override on macOS 27.3 and later (Device Control and Data Access on 27.0 to 27.2, Accessibility on 13 to 26) and add it back.
5. To bench with drag snapping on, allow the terminal that runs `scripts/bench` in System & App Protection Override on macOS 27.3 and later (Device Control and Data Access on 27.0 to 27.2, Accessibility on 13 to 26), because it launches the binary directly.

## By hand

- Every default shortcut puts a Finder window where its title says, on a display with a menu bar and a Dock, and on a second display.
- A repeated ⌃⌥← goes half, third, two thirds, half. Moving the window by hand between presses restarts it.
- A terminal window that snaps to a character grid still cycles on repeat.
- A window that cannot resize, such as a System Settings window, moves and does not error.
- A full-screen window beeps and moves nothing.
- ⌃⌥⌘→ on one display beeps and does nothing. On two displays the window keeps its share of the screen and stays on the target display, and a repeat moves it back.
- A hung app, such as one paused with `kill -STOP <pid>`, makes one shortcut beep after about a tenth of a second and leaves WindowPlacer responsive.
- ⌃⌥⌫ after two placements puts the window back where it was before the first. Moving it by hand and placing it again restores to the hand-placed spot.
- Every action under More Placements does what its title says. Full screen toggles in and out.
- Stage Manager on with recent apps shown: Maximize and Left half leave the whole recent-apps strip visible; with the Dock on the left the strip is on the right and Right half leaves it clear. With recent apps hidden, or Stage Manager off, Maximize fills the screen again at the next shortcut.
- Gap 10 in Settings: left and right halves sit 10 points apart and 10 from each screen edge; gap 0 gives the old frames.
- Shortcut keys set to ⌥⌘: ⌘⌥← places the left half and ⌘⌥1 the left third in Finder, the ⌃⌥ shortcuts no longer do, the menu prints the new keys, and a shortcut recorded by hand keeps its keys.
- Settings: record a new shortcut, clear one, record one macOS or another app holds and read the warning, then Reset to Defaults…. The window fits 16 shortcut rows on the smallest display in use.
- Drag snapping off: `sample $(pgrep WindowPlacer) 3` shows no AXObserver activity. On: dragging a window to each edge and corner shows the preview and snaps on release, and releasing elsewhere does nothing. Quit an app, open it again, and drag its first window to an edge as soon as it appears: it snaps, without switching away and back. With macOS edge tiling on, the Settings sheet offers to turn it off, and Turn Off stops macOS tiling at the same edges.
- The menu bar icon (a window, left half filled), the menu with the key equivalents printed beside each action, and the app icon in the DMG look right in light and dark.
- Compare with the original on the same Mac: time from shortcut press to the window settled, on a slow app and a fast one, and footprint and idle CPU through `scripts/score --bench`.

## Release

`scripts/release.sh` signs and notarizes with the owner's Developer ID and notarytool profile. Run it only when the owner says so.
