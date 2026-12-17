# Goal: WindowPlacer never places a window wrong, never freezes, and costs no more than an empty AppKit menubar app

WindowPlacer climbs a ladder with pstack's poteto-mode Hillclimb. Each rung has a number from `scripts/score`, and a frontier that something real already reached: the placement model's own rules, the menubar standard in `Signature.swift`, the family's speed bars, and the window manager it replaces, measured side by side on the same Mac. A rung counts only on a commit where `scripts/verify.sh` passes.

| Rung | Name | Law | Score (higher is better, unless it says lower) | Baseline | Frontier |
|---|---|---|---|---|---|
| R0 | Gate | All three | `scripts/verify.sh` passes: tests, a release build, and no secret, home path or agent in a commit | yes | yes |
| R1 | Rules | Never wrong | rules of the placement model held by a seeded property test in the `Properties` suite, of the 5 below | 5/5 | 5/5 |
| R2 | Package | Never wrong | checks the packaged `dist/WindowPlacer.app` passes: it builds, its signature verifies, bundle id `me.arianpradana.windowplacer`, no Dock icon, version from `package.json`, the minimum macOS that `apps/app/Package.swift` targets | 6/6 | 6/6 |
| R3 | Start | Never slow | `--bench`: milliseconds from launch to ready (`-readyFile` written), median of the runs, lower is better | 113 ms | under 100 ms |
| R4 | Floor | Never slow | `--bench`: physical footprint in MB and idle CPU in ms a second, both with drag snapping on, lower is better | 12.0 MB, 0.12 ms/s | under 20 MB and 0% CPU |
| R5 | Beat the original | Never slow | `--bench` with the original's executable beside it: footprint and idle CPU, both no higher than the original's, on the same Mac in the same run | not measured | at or below the original on both |
| R6 | Taste | A person | the owner signs off on the menu, the settings window, the default shortcuts and how snapping feels | manual | the owner's yes |

R1 passes on Linux with Swift 6.3, so its baseline is measured. Every other rung needs the Mac. The Baseline column came from the first Mac pass, on 17 December 2026 at commit `a219974` on an Apple M4 with macOS 27.2 (median of 5 runs, 20 s idle, installed copy quit, other menu bar apps running), and is never overwritten. R3 starts above its frontier: 113 ms against under 100 ms. R5 stays not measured until `ORIGINAL_APP` names the original's executable. R4's 0% CPU means under 1 ms of CPU time a second, which is what `scripts/score` checks, not a figure from Activity Monitor.

Every rung serves one of three laws: the code is never wrong, never leaks, and is never slow. Framework, language, architecture and infrastructure are free choices made for those laws. Change any of them when it moves a rung and no law breaks.

Climb in order: a rung above an unmet one does not count. Speed rungs start after every correctness rung reaches its frontier. R6 is a person, not a model: agents stop at R5.

## The model's rules (R1)

Each rule is one `@Test` in a `@Suite struct Properties` under `apps/app/Tests/PlacerCoreTests/`, named exactly as below. It checks the rule over many generated inputs from a fixed seed, not one example.

1. `a placed window is never bigger than its display's visible area`: for any window, any one to three displays and any action, the frame the planner gives is inside a display's visible area, so a window never lands under the menu bar or the Dock or off screen.
2. `three presses of a half return to the first size`: pressing a half shortcut four times gives half, a third, two thirds, then half again, and the first three sizes differ.
3. `thirds always tile the visible width`: left, center and right third share their edges exactly, for any width, odd widths included.
4. `flipping twice returns the box`: converting a box between AppKit and Accessibility coordinates and back changes nothing.
5. `carrying a window to another display keeps it inside that display`: next display always leaves the window fully on the target display, whatever its size.

## Measuring

- `scripts/score --no-gate` measures R1 and R2 in a few seconds. `--bench` adds R3 to R5: it launches the app fresh several times and sits idle about 20 s each, so run it on an idle Mac, never beside a build. `--all` lists every failing case, not only the first.
- R5 compares with the original, the app WindowPlacer replaces, when `ORIGINAL_APP` names its executable. Quit both installed apps before the run; a second copy skews idle CPU. The original ignores `-readyFile`, so its launch time reads -1 and only footprint and idle CPU count.
- Time per snap is not scored yet. Measuring it needs Accessibility permission, so the Mac pass checks it by hand against the original, as `DEVICE_CHECKS.md` says. A driver that scores it is the next rung to add.
- A speed claim needs at least 6 interleaved pairs through `scripts/bench`, each from a fresh `scripts/bundle.sh` of the same commit. One `scripts/score --bench` run is a baseline, not a claim that a change is faster.
- Where to look: for R1, the rule above and `apps/app/Sources/PlacerCore/`. For R2, `scripts/bundle.sh`. For R3 and R4, what runs before `Store.signalReady()` in `main.swift`, and anything that wakes at idle. For R5, whatever the original measures lower.
- An R1 test must fail first: break the rule on purpose, watch the test fail, then restore the code. A test that restates the code does not count.
- Never edit `scripts/score` to raise a number.

## Sources of truth

In order of trust:

1. What the placement model and the packaged app actually do, measured by `scripts/score`.
2. `Signature.swift`, the menubar standard shared by the maker's menubar apps. It stays byte-identical across them; change it only together with the others.
3. The README and `AGENTS.md`.

Every intended difference from a rule here goes in `docs/DEVIATIONS.md`, with the reason.

## Out of scope

- Saved layouts, restoring windows after a display change, a radial menu and tiling. Each one comes later, if at all.
- A notarized build for other Macs. It needs a Developer ID, which is the owner's call.
- Signing, uploading or publishing the app anywhere, and making the repository public.
- Changing `Signature.swift` or `Glyphs.swift` on its own, without the other menubar apps.
- Copying any code, asset or string from another window manager. Other window managers are behaviour reference only, whatever their license.

## Direction for the maker's menu bar apps

This app is one of the maker's menu bar apps, which share a signature, a brand and a Swift guideline. The owner set their direction on 17 December 2026:

- The apps rebuild third-party Mac apps he installs.
- Every app aims at two speed bars: it beats the app it replaces, side by side on the same Mac, and it starts in under 100 ms and idles under 20 MB with 0% CPU. A benchmark run stays quick.
- Every app ships free, signed and notarized, on GitHub Releases.
