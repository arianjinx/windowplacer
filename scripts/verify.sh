#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
trap 'echo "verify: RED. The failing check is printed above. Fix the code, never the check." >&2' ERR
[ -d "$HOME/.local/bin" ] && PATH="$HOME/.local/bin:$PATH"
[ -d "$HOME/.bun/bin" ] && PATH="$HOME/.bun/bin:$PATH"
export PATH

# The Linux half runs on any machine. The app half needs a Mac: VERIFY_SKIP_APP=1 skips it on Linux.
failures=0
fail() { printf 'verify: %s\n' "$1" >&2; failures=$((failures + 1)); }

# Every shell script parses.
while IFS= read -r f; do
  case $(head -1 "$f") in '#!'*sh*) bash -n "$f" || fail "$f does not parse" ;; esac
done < <(git ls-files .agents .githooks scripts)

# Install: the frozen lockfile, offline.
bun install --frozen-lockfile --offline >/dev/null 2>&1 \
  || fail "bun install --frozen-lockfile --offline failed; run .agents/setup once online"

# Supply: Bun pinned, exact versions, a 3-day cooldown, and no install scripts.
grep -qx 'exact = true' bunfig.toml || fail "bunfig.toml must set exact = true under [install]"
grep -qx 'minimumReleaseAge = 259200' bunfig.toml || fail "bunfig.toml must keep the 3-day cooldown, minimumReleaseAge = 259200"
jq -e '.packageManager | test("^bun@[0-9]+\\.[0-9]+\\.[0-9]+$")' package.json >/dev/null \
  || fail "package.json must pin packageManager to bun@<exact version>"
jq -e '.trustedDependencies == []' package.json >/dev/null \
  || fail "package.json trustedDependencies must be [] until a named package needs its install script"

# Agent files: CLAUDE.md holds only @AGENTS.md, and each harness runs .agents/setup.
[ -f CLAUDE.md ] && [ ! -L CLAUDE.md ] && [ "$(cat CLAUDE.md)" = "@AGENTS.md" ] \
  || fail "CLAUDE.md must be a regular file holding only the line @AGENTS.md"
grep -q 'bash .agents/setup' .agents/environment.json || fail ".agents/environment.json must run bash .agents/setup"
grep -q 'bash .agents/setup' .cursor/environment.json || fail ".cursor/environment.json must run bash .agents/setup"
grep -q '.agents/setup' .claude/settings.json || fail ".claude/settings.json must run .agents/setup on a remote session start"
[ -f LAUNCH.md ] || fail "LAUNCH.md is missing at the repo root"

# Workflows: none. The pre-push hook is the gate and scripts/release.sh runs on the owner's Mac.
[ -z "$(git ls-files '.github/workflows/*')" ] \
  || fail "no GitHub Actions workflow; the pre-push hook is the gate and scripts/release.sh runs on the owner's Mac"

# Ship: every sub-package manifest below the root is named by scripts/ or root package.json.
gate_text=$(cat scripts/* package.json 2>/dev/null | grep -vE '^[[:space:]]*#' || true)
for manifest in $(git ls-files -- ':(glob)*/**/package.json' ':(glob)*/**/Cargo.toml' ':(glob)*/**/go.mod' \
  ':(glob)*/**/pyproject.toml' ':(glob)*/**/Package.swift' ':(glob)*/**/settings.gradle*'); do
  dir=$(dirname "$manifest") named=0
  while [ "$dir" != . ]; do
    if grep -qF -- "$dir" <<<"$gate_text"; then named=1 && break; fi
    dir=$(dirname "$dir")
  done
  [ "$named" = 1 ] || fail "$manifest is a package the gate never names; check $(dirname "$manifest") in scripts/verify.sh"
done
if grep -qE '\.swift$' <<<"$(git ls-files)" && ! grep -qE 'swift build' <<<"$gate_text"; then
  fail "this repo has Swift code but the gate never runs swift build"
fi

# Supply scripts: no download piped into a shell, no moving latest URL, and SHA-256 beside each setup download.
setup_files=(.agents scripts ':(glob)**/Dockerfile*' ':(glob)**/*.sh' ':!scripts/verify.sh')
piped='(curl|wget)[^|#]*\|[[:space:]]*(sudo[[:space:]]+)?(ba|z)?sh([[:space:]]|$)'
substituted='(ba|z)?sh[[:space:]]+(-c[[:space:]]+)?["'\'']?(<\(|\$\()[[:space:]]*(curl|wget)'
if git grep --untracked -nIE -e "$piped" -e "$substituted" -- "${setup_files[@]}" >&2; then
  fail "a download is piped into a shell; save it, check its SHA-256, then run it"
fi
if git grep --untracked -nIE 'https?://[^[:space:]"'\'']*latest' -- "${setup_files[@]}" >&2; then
  fail "a download comes from a moving latest URL; pin the release"
fi
for file in $(git grep --untracked -lIE '(curl[^|#]*(-[A-Za-z]*[oO][[:space:]]|--output)|wget[[:space:]])' -- .agents ':(glob)**/Dockerfile*'); do
  grep -qE 'sha256sum|shasum -a 256' "$file" || fail "$file downloads a file with no SHA-256 check"
done

# Swift: the maker's Swift rules, held by a lint that needs no toolchain.
scripts/swift-lint >/dev/null || fail "scripts/swift-lint found code that breaks the Swift rules; its findings are above"

# Dependencies: none. A third-party package needs a dependency audit rung in scripts/score first.
if grep -q '\.package(' apps/app/Package.swift; then
  fail "apps/app/Package.swift adds a third-party package; add an audit rung to scripts/score before it lands"
fi

# Advisories: no lockfile this push changes locks a package with a known advisory in OSV. A lockfile counts when it, or
# the osv-scanner.toml beside it, differs from where the branch left origin/main. ADVISORIES=all, or no origin/main,
# scans every one. The owner's daily run finds a warning published later against an unchanged lockfile.
landed=
[ "${ADVISORIES:-}" = all ] || landed=$(git merge-base HEAD refs/remotes/origin/main 2>/dev/null) || landed=
locks=$(for lock in $(git ls-files -- '*bun.lock' '*package-lock.json' '*Package.resolved' '*Cargo.lock'); do
  [ -n "$landed" ] && git --literal-pathspecs diff --quiet "$landed" -- "$lock" "$(dirname "$lock")/osv-scanner.toml" || echo "$lock"
done)
if [ -z "$locks" ]; then
  :
elif ! command -v osv-scanner >/dev/null; then
  fail "install osv-scanner (https://github.com/google/osv-scanner); run bash .agents/setup"
else
  osv_exit=0
  osv=$(osv-scanner scan source $(printf -- '--lockfile=%s ' $locks) 2>&1) || osv_exit=$?
  case $osv_exit in
    0) ;;
    1) printf '%s\n' "$osv" >&2; fail "a locked package has a known advisory in OSV; bump it, or accept it in an osv-scanner.toml next to its lockfile" ;;
    *) printf '%s\n' "$osv" | grep -i error >&2 || true; fail "osv-scanner could not check $(echo $locks); it needs api.osv.dev" ;;
  esac
fi

if [ "${VERIFY_SKIP_APP:-}" = 1 ]; then
  # Without a Mac, the core still runs when a Swift toolchain is here: SwiftPM leaves the AppKit target out on Linux.
  if [ "$(uname)" != Darwin ] && command -v swift >/dev/null; then
    swift test --package-path apps/app 2>&1 | tail -1 || fail "swift test --package-path apps/app failed"
  fi
  echo "verify: app not built (needs Mac)"
elif [ "$(uname)" != Darwin ]; then
  fail "the app half needs a Mac; run VERIFY_SKIP_APP=1 scripts/verify.sh on Linux"
else
  swift test --package-path apps/app 2>&1 | tail -1 || fail "swift test --package-path apps/app failed"
  swift build --package-path apps/app -c release --arch arm64 >/dev/null || fail "the arm64 release build failed"
fi

if [ "$failures" -gt 0 ]; then
  echo "verify: $failures check(s) failed" >&2
  false
fi

# Privacy: no tracked file names this computer or its home folder.
privacy=(-e "$HOME/")
if [ "$(uname)" = Darwin ]; then privacy+=(-e "$(scutil --get LocalHostName)"); fi
if git grep -nIF "${privacy[@]}" -- . >&2; then
  echo "verify: a tracked file names this computer or its home folder" >&2
  exit 1
fi

# Agents: no commit missing from the upstream names an agent as author, committer or Co-authored-by trailer.
# The list matches the goal guide's scripts/commit-as-owner.sh. An Amp-Thread-ID trailer is fine; it names no one.
agent='(^|[^a-z])(amp|antigravity|claude|codex|copilot|cursor|devin|gemini|agent|bot)([^a-z]|$)|ampcode\.com|anthropic\.com|openai\.com|\[bot\]'
if upstream=$(git rev-parse -q --verify '@{u}' 2>/dev/null); then unpushed=("$upstream..HEAD"); else unpushed=(HEAD --not --remotes); fi
who=$(git log --format='%h %an <%ae> | %cn <%ce> | %(trailers:key=Co-authored-by,valueonly,separator=%x20)' "${unpushed[@]}")
if printf '%s\n' "$who" | grep -iE "$agent" >&2; then
  echo "verify: an unpushed commit names an agent; recommit it as the owner with the goal guide's scripts/commit-as-owner.sh" >&2
  exit 1
fi

# Secrets: none in any commit or in the changes not yet committed.
# A secret found in history stays a leak after the line is gone: rotate it,
# then add its fingerprint to .gitleaksignore.
if ! command -v gitleaks >/dev/null; then
  echo "verify: install gitleaks (https://github.com/gitleaks/gitleaks) to scan for secrets" >&2
  exit 1
fi
gitleaks git --no-banner --redact .
git diff HEAD | gitleaks stdin --no-banner --redact
# git diff skips new files until they are added, so scan each untracked, unignored file too.
git ls-files -z --others --exclude-standard | xargs -0 -r -n1 gitleaks dir --no-banner --redact --log-level warn

echo "verify: green"
