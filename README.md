<p><img src="docs/icon.png" width="96" height="96" alt="WindowPlacer icon"></p>

# WindowPlacer

macOS menu bar app that snaps windows to halves, thirds and quarters from the keyboard. One native Swift binary.

WindowPlacer puts the focused window where you want it with a keyboard shortcut: left or right half, top or bottom half, thirds, two thirds, quarters, the whole screen, the middle of the screen, or the next display. Press a half shortcut again and the window steps from half to a third to two thirds, then back. You can change every shortcut.

It does nothing while you are not using it. There is no timer and no background watching. A window that hangs costs one missed snap, not a frozen WindowPlacer.

## Install

1. Download `WindowPlacer-<version>.dmg` from the [latest release](https://github.com/arianjinx/windowplacer/releases/latest).
2. Open the DMG and drag WindowPlacer onto the Applications folder.
3. Open WindowPlacer from Applications. Its window icon appears in the menu bar.
4. Press any shortcut once. macOS asks for access. Allow WindowPlacer in System Settings › Privacy & Security › System & App Protection Override on macOS 27.3 and later (Device Control and Data Access on 27.0 to 27.2, Accessibility on 13 to 26).

WindowPlacer needs macOS 13 or later on a Mac with Apple silicon. Each release is signed and notarized by Apple, so it opens with no warning. On its first run it adds itself to System Settings › General › Login Items & Extensions (Login Items on macOS 13 and 14), so it starts each time you log in. Turn that off with Start at Login in its menu.

## Use

| Shortcut | ⌘⌥ set | What it does |
| --- | --- | --- |
| ⌃⌥← → ↑ ↓ | ⌘⌥← → ↑ ↓ | Left, right, top or bottom half. Press again for a third, then two thirds |
| ⌃⌥D F G | ⌥⇧⌘1 2 3 | Left, center or right third |
| ⌃⌥E T | ⌘⌥E R | Left or right two thirds |
| ⌃⌥U I J K | ⌥⇧⌘5 6 7 8 | Top left, top right, bottom left or bottom right quarter |
| ⌃⌥↩ | ⌘⌥↩ | Maximize |
| ⌃⌥C | ⌘⌥G | Center, at the window's own size |
| ⌃⌥⌫ | ⌘⌥Z | Restore the window to where it was before WindowPlacer moved it |
| ⌃⌥⌘→ ← | ⌃⌥⌘→ ← | Move to the next or previous display |

Change any shortcut in Settings, from the menu bar icon. The recorder refuses a shortcut that macOS, a standard menu command or another app already uses, and says which.

More Placements, in the menu and in Settings, adds fourths, sixths, maximize width or height, a comfortable size, full screen, and moving a window to an edge at its own size. They start without a shortcut. Give any of them one in Settings.

Shortcut keys, in Settings, moves every starting shortcut from ⌃⌥ to ⌘⌥, as the second column shows. It is not the default because most browsers and code editors use ⌘⌥← and ⌘⌥→ to switch tabs, and WindowPlacer would take those keys from every app. The ⌘⌥ set keeps the ⌃⌥ letter where ⌘⌥ is free and moves the ones macOS, Finder and browsers already use: ⌘⌥D shows the Dock, ⌘⌥F finds and replaces, ⌘⌥U, I and J open a browser's page source and developer tools, ⌘⌥T shows Finder's toolbar, ⌘⌥C copies a file's path and ⌘⌥⌫ deletes a file at once. Its number shortcuts add ⇧, because ⌘⌥1 to ⌘⌥9 set headings and lists in Notion, and they skip ⌥⇧⌘4, which macOS uses. A shortcut you recorded yourself keeps its keys.

Gap between windows, in Settings, leaves that many points between placed windows and around the screen's edge. With Stage Manager on and its recent apps showing, every placement leaves the strip of recent apps in view.

Drag to an edge is an option in Settings, off by default. When it is on, dragging a window to the left or right edge of a screen snaps it to that half, the top edge maximizes it, and a corner snaps a quarter. A preview shows where the window will land. WindowPlacer watches nothing until a window starts moving with the mouse button down. macOS 15 and later also tile windows at screen edges, so Settings offers to turn that off when you turn this on.

WindowPlacer is in English, Indonesian, German, Spanish, French, Japanese and Simplified Chinese.

## Permissions

| Permission | When it asks | Why |
| --- | --- | --- |
| System & App Protection Override on macOS 27.3 and later (Device Control and Data Access on 27.0 to 27.2, Accessibility on 13 to 26) | The first time you press a shortcut | To move and resize other apps' windows. This is how any app moves another app's windows. |

WindowPlacer uses only the public Accessibility API. It reads no window content, records no keystrokes outside its own shortcuts, and makes no network connections.

From macOS 27.3 you can let WindowPlacer control only the apps you choose. A shortcut in any other app beeps, and the WindowPlacer menu then names that app with a link to the setting that allows it.

## Uninstall

1. Open the WindowPlacer menu and turn off Start at Login.
2. Choose Quit WindowPlacer from the same menu.
3. Drag WindowPlacer from Applications to the Trash.
4. To remove its settings too, run:

   ```sh
   defaults delete me.arianpradana.windowplacer
   ```

## Build from source

You need a Mac with Apple silicon, Xcode with Swift 6.2 or later, and [Bun](https://bun.sh).

```sh
bash .agents/setup
bun run install:app
```

`bun run install:app` builds `dist/WindowPlacer.app`, copies it to Applications and opens it. It needs a Developer ID or Apple Development certificate. Without one, run `scripts/bundle.sh` and open the app in `dist/`. `scripts/release.sh` builds the DMG for a release. [AGENTS.md](AGENTS.md) lists every command and how the code is laid out, [GOAL.md](GOAL.md) holds the goals the project measures itself against, [DEVICE_CHECKS.md](DEVICE_CHECKS.md) lists what only a person on a Mac can check, and [docs/DEVIATIONS.md](docs/DEVIATIONS.md) says where WindowPlacer departs from them.

## Contributing

This is a personal project. Open an issue before you send a pull request.

## License

[MIT](LICENSE), © 2026 Arian Pradana.

Made by [arianjinx](https://arianpradana.me).
