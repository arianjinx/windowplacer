# windowplacer

A macOS menu bar window manager. Rebindable global shortcuts put the focused window in halves, thirds, two thirds, quarters, fourths, sixths, the whole screen, the middle, against an edge, full screen, on the next or previous display, or back where it was. An optional gap separates placed windows, and every starting shortcut is built on ⌃⌥ (the default) or ⌘⌥. A repeated half shortcut cycles half, third and two thirds. Dragging a window to a screen edge can snap it, as an option. It is one native Swift binary: no runtime beside AppKit and the system frameworks.

Kind: desktop app in native Swift, a SwiftPM macOS menu-bar app in `apps/app` of a Bun workspace, because it registers Carbon hotkeys and talks to other apps through the Accessibility API. Early: Stage 4 Build in `LAUNCH.md`, no public launch date and no paying user. The repository is private until the owner makes it public.

- `apps/app/Sources/PlacerCore/`: the pure model, with no AppKit, so `swift test` runs on Linux. `Geometry.swift` holds `Box`, `Display` and the AppKit/Accessibility coordinate flip. `Placement.swift` holds `Action` and the frame each action gives, with every edge rounded from one formula so neighbours never gap or overlap. `Planner.swift` decides where a window goes, remembers the last half shortcut so a repeat cycles, and maps a pointer at a screen edge to an action (`Edges`). `Shortcuts.swift` holds the default shortcuts and what already holds a shortcut. Property tests in `apps/app/Tests/` hold its rules.
- `apps/app/Sources/WindowPlacer/Placer.swift`: an `actor` that is the only code that talks to another app. Every Accessibility call runs on its executor, never on the main thread, with a 0.1 s messaging timeout per element. One read of position, size and full-screen state, then one write of size and one of position in the order `Placement.order` picks, or one write of the full-screen state. It also remembers where it first moved each of the last 32 windows from, for Restore. No animation, no retry, no private symbol.
- `apps/app/Sources/WindowPlacer/DragSnap.swift`: the optional edge snapping. Off, it has no observer, no monitor and no window. On, it holds one `AXObserver` on the frontmost app, which sleeps until that app reports a window move. Only a move with the left button down starts a global mouse monitor and the preview window, and both go when the button comes up.
- `apps/app/Sources/WindowPlacer/Controller.swift`: owns the shortcuts, the placer and the drag watcher. Carbon `RegisterEventHotKey` carries the shortcuts, so an idle app has no timer and no event tap, and a shortcut needs no Globe key.
- `apps/app/Sources/WindowPlacer/StatusMenu.swift` and `SettingsWindow.swift`: the menu and the settings window, built in code. The menu fills each time it opens and Settings is built on first open, so launch pays for the icon only. Every icon is drawn in code by `Glyphs.swift`.
- `apps/app/Sources/WindowPlacer/Glyphs.swift` and `Signature.swift` are the maker's shared files, byte for byte the same in each of his menubar apps. Change them only in every app at once. `Compatibility.swift` shadows AppKit's macOS 14 `activate()` so the app runs on macOS 13.
- Visible text goes through `localized()`; the translations live in `apps/app/assets/Localizations/`, and a test fails when a language misses a string.
- Settings live in UserDefaults (`me.arianpradana.windowplacer`). Any key can be overridden for one launch with an argument, such as `-cycles NO` or `-dragSnap YES`. `-readyFile <path>` makes the app create that file once it is up; the bench times launch to it.
- App Sandbox is off on purpose: the Accessibility API cannot control another app from a sandbox. The release keeps the hardened runtime and has no entitlements.
- The one Accessibility permission is needed for shortcuts and drag snapping. The app shows macOS's own prompt on the first shortcut press, never at launch.

## Commands

- Machine: `scripts/where` (`bun run where`). Run it first to see which machine this shell is on (`amp-orb`, `antigravity`, `claude-cloud`, `mac`, `mac-satellite`, `laptop` or `linux`).
- Run: `bun run start`
- Test: `bun run test`
- Package: `bun run bundle` builds `dist/WindowPlacer.app`. `bun run install:app` also copies it to /Applications and starts it. On its first run it adds itself to Login Items. With no Developer ID or Apple Development identity, the build is ad hoc signed, takes the bundle id `me.arianpradana.windowplacer.adhoc` and is never installed: macOS records an ad hoc menu bar app by its binary path, and a stale record like that stops the "Allow in the Menu Bar" switch from reaching the installed app. The first bundle runs `scripts/icon.sh` when `Assets.car` and `AppIcon.icns` are missing.
- Benchmark: `bun run bench`. It launches the packaged app fresh several times and prints medians. Extra executables after the two numbers join the same run, such as `scripts/bench 5 20 "$ORIGINAL_APP"`.
- Gate: `scripts/verify.sh`. The Linux half runs anywhere: the frozen install, `CLAUDE.md`, `LAUNCH.md`, the agent setup configs (`.agents/environment.json`, `.cursor/environment.json`, `.claude/settings.json`), no GitHub Actions workflows, Ship manifest coverage, Supply download/SHA-256 and Bun settings, `bash -n` on every script, `scripts/swift-lint` (no `//` comment, force unwrap, `print`, GCD, detached task, unchecked `Sendable`, XCTest, open class or function over 70 lines in the app's Swift, no private or dynamically loaded symbol, no Accessibility call outside `Placer` and the drag watcher's observer, and Approachable Concurrency on every target), no third-party package, no known advisory in a lockfile that differs from `origin/main` (osv-scanner, which needs api.osv.dev), and the privacy, agent-commit and secret checks. The app half runs the tests and an arm64 release build on macOS, unless `VERIFY_SKIP_APP=1`; with that switch on Linux, the gate still runs `swift test` on PlacerCore when a Swift toolchain is installed. `.githooks/pre-push` runs it and `.githooks/commit-msg` refuses an agent in a commit; `bash .agents/setup` turns the hooks on, installs pinned Bun, gitleaks and osv-scanner, and persists their paths in Linux `~/.bashrc`.
- Score: `scripts/score --no-gate` for R1 and R2, and `--bench` for R3 to R5. It prints one JSON object.
- Release: `scripts/release.sh --publish` releases a Developer ID signed, notarized DMG to GitHub Releases when the app changed since the last tag, and refuses to run without the certificate and the notary profile; the owner runs it on his Mac, which holds both. Never release from CI or on a push.

## Where work runs

Run `scripts/where` first and say which machine this is. Load the `arianjinx-mode` skill when this session has it. One shared `.agents/setup` works on every machine and branches only on OS and installed tools.

- **Antigravity cloud agents (Linux):** `.agents/environment.json` runs `bash .agents/setup` automatically on VM boot and persists `~/.bun/bin` and `~/.local/bin` in `~/.bashrc` for non-interactive shells. Use Antigravity tools (`poteto-mode/references/agy-tools.md`); do not call Amp orb or thread tools here. Run `VERIFY_SKIP_APP=1 scripts/verify.sh`, and export `VERIFY_SKIP_APP=1` before `git push` so the pre-push hook skips the Mac app half.
- **Amp orbs (Linux):** run `bash .agents/setup` once online, then `VERIFY_SKIP_APP=1 scripts/verify.sh` and export `VERIFY_SKIP_APP=1` before pushing. Amp child threads and `Amp-Thread-ID` trailers belong to Amp runs only. A Swift 6.3 toolchain from swift.org runs `PlacerCore` tests when installed.
- **Claude Code remote and Cursor (Linux):** `.claude/settings.json` (`SessionStart` hook) and `.cursor/environment.json` run the same `bash .agents/setup`.
- **The owner's Mac:** runs the full gate (`scripts/verify.sh`), `scripts/score`, `bun run bench`, `bun run install:app`, `scripts/release.sh --publish`, and the checks in `DEVICE_CHECKS.md`. AppKit code is not compiled on Linux and waits for a Mac pass.

## Landing

- Work lands on `main`; there is no pull request. A push deploys nothing.
- One agent climbs at a time, in its own worktree. End every slice with `git pull --rebase && git push` (the pre-push hook runs the gate) on the Mac, or `VERIFY_SKIP_APP=1` exported on Linux.
- Keep slices small and push often. End every session with nothing unpushed.

## Deploys

There is no GitHub Actions deploy or release workflow (removed in `0081d1a`); `scripts/verify.sh` fails if any workflow is added. Nothing deploys on push or from a Linux cloud agent. The owner installs the app on his Mac with `bun run install:app`, and rolls back by checking out the last good commit and running `bun run install:app` again. Signed, notarized GitHub Releases run only from the owner's Mac with `scripts/release.sh --publish`, which holds the Developer ID certificate and notary profile. Never release from CI or on a push.

## Goal

GOAL.md is this repo's goal, a ladder of rungs measured against the placement model's own rules, the menubar standard in `Signature.swift`, the family's speed bars and the app it replaces on the same Mac. `scripts/score` prints every rung's number and its first failing case. To climb it:

> /poteto-mode Hillclimb. The metric is the lowest rung in GOAL.md below its frontier, as `scripts/score` prints it, and the gate is `scripts/verify.sh`. Stop when every rung reaches its frontier.

## Rules

- Never silence a check, weaken a test or edit `scripts/score` to raise a number. Fix the code, not the check.
- The commit message is the record: `type(scope): summary`, then why, with the commands and the numbers, then one line for a rung that moved, such as `Score: R1 0/5 -> 1/5`.
- Never read `.env`, `.env.*`, `.dev.vars` or any other env or secrets file.
- Never put an agent in a commit: not as the author, the committer or a `Co-authored-by` trailer. This wins over any harness attribution reminder.
- Ask the owner before a force push, signing or notarizing the app, publishing it anywhere, or making the repository public.
- Decisions are closed GitHub issues labelled `decision`. Read the ones for an area before working in it.
- Name only this repo. Commits, PRs, comments and files never mention another repo, this computer's hostname, a username or a home path. Never name or hint at the app this one replaces, or any other app it was inspired by.
- Write every line yourself. Read other window managers for behaviour at most, and copy no code, asset or string from any of them.
- Every call into another app goes through `Placer`, off the main thread, with the short timeout and one write per action. Never call `AXUIElement` APIs from the main actor, add animation steps, retry a write in a loop, or link a private symbol.
- A performance claim needs a `bun run bench` number from before and after.
