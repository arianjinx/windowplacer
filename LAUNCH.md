# WindowPlacer launch
Stage: 4 Build. Platforms: macOS.
Kill rule: personal macOS menu bar app; keep if it beats the app it replaces on footprint and idle CPU and starts in under 100 ms.
Money: free, $0. Distributed as a Developer ID signed and notarized DMG on GitHub Releases once public.
Next owner step: finish the manual checks in DEVICE_CHECKS.md, reach R3 under 100 ms on the Mac, and decide when to make the repository public.

| Gate | Result | Proof (command, URL or screenshot) | Date |
|---|---|---|---|
| Repo and skeleton | pass | `scripts/verify.sh` green; baseline R0..R6 at `a219974` (`R1 5/5`, `R2 6/6`, `R3 113 ms`, `R4 12.0 MB / 0.12 ms/s`) | 17 December 2026 |
| Signed and notarized DMG | pass | `scripts/release.sh --publish` built `v1.1.0` from the owner's Mac (commit `ad40340`) | 21 December 2026 |
| Release check (Stage 5) | pending | `DEVICE_CHECKS.md` manual checks and `R3 < 100 ms` wait on the owner's Mac | pending |

| Approval log: what | Owner's words, quoted | Commit | Date |
|---|---|---|---|
