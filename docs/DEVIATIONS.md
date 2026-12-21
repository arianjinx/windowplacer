# Deviations

Intended differences from a rule in GOAL.md, with the reason.

## Apple silicon only

`dist/WindowPlacer.app` holds an arm64 binary and no Intel slice, as the maker's other menubar apps do. Intel Macs top out at macOS 26, and the app runs only on the owner's Apple silicon Mac. To bring Intel back, add `--arch x86_64` to `scripts/bundle.sh` and test it on an Intel Mac, not under Rosetta.

## The minimum is macOS 13

`Signature.swift` calls `SMAppService` for Start at Login, which needs macOS 13. That file must stay the same in every app, so WindowPlacer cannot go below macOS 13 until the shared standard changes. Its other macOS 14 call, `NSApp.activate()`, resolves to the shadow in `apps/app/Sources/WindowPlacer/Compatibility.swift`.

## The app target is left out of `swift build` on Linux

`apps/app/Package.swift` adds the `WindowPlacer` target only `#if os(macOS)`, so a Linux cloud agent (Antigravity or Amp orb) builds and tests `PlacerCore` and its tests when Swift is installed. AppKit and the Accessibility API exist only on a Mac, so the app target is compiled only by the Mac half of the gate.

## `-readyFile` is how launch time is measured

Some apps time launch to their first window. WindowPlacer shows no window at launch, so it writes the file named by `-readyFile` once the status item and shortcuts are up. The flag is read from UserDefaults like any launch argument and does nothing when absent.

## R5 measures footprint and idle CPU, not time per snap

Time per snap needs Accessibility permission, which a benchmark started from a script does not have. `DEVICE_CHECKS.md` has the by-hand comparison until a driver exists.
