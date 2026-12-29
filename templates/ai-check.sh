#!/usr/bin/env bash
# Runs the project's own checks. Any tool or git can call it.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"

export CI=true   # makes test runners such as Vitest run once instead of watching
strict=${AI_CHECK_STRICT:-0}
case "$strict" in
  0|1) ;;
  *) echo 'UNAVAILABLE: AI_CHECK_STRICT must be 0 or 1' >&2; exit 2 ;;
esac
ran=0

run_check() {
  echo "== $*"
  if "$@"; then
    ran=$((ran + 1))
  else
    echo "FAILED: $*" >&2
    exit 1
  fi
}

# Explicit commands let non-Node projects opt into the same hook. Each line is
# a shell command; only set this variable to commands you trust.
if [ -n "${AI_CHECK_COMMANDS:-}" ]; then
  while IFS= read -r command || [ -n "$command" ]; do
    [ -n "${command//[[:space:]]/}" ] || continue
    run_check bash -c "$command"
  done <<< "$AI_CHECK_COMMANDS"
elif [ -f package.json ]; then
  if ! command -v node >/dev/null 2>&1; then
    echo 'UNAVAILABLE: install Node to discover package.json scripts, or set AI_CHECK_COMMANDS' >&2
    exit 2
  fi
  if ! scripts=$(node -e '
    const scripts = require("./package.json").scripts || {};
    for (const name of ["typecheck", "type-check", "lint", "test"]) {
      if (typeof scripts[name] === "string" && scripts[name].trim()) console.log(name);
    }
  '); then
    echo 'UNAVAILABLE: cannot read package.json scripts' >&2
    exit 2
  fi
  if [ -n "$scripts" ]; then
    pm=npm
    [ -f pnpm-lock.yaml ] && pm=pnpm
    [ -f yarn.lock ] && pm=yarn
    { [ -f bun.lock ] || [ -f bun.lockb ]; } && pm=bun
    if ! command -v "$pm" >/dev/null 2>&1; then
      echo "UNAVAILABLE: package manager '$pm' is not installed; install it or set AI_CHECK_COMMANDS" >&2
      exit 2
    fi
    # Only the fixed list of script names above can be emitted by discovery.
    for s in $scripts; do
      run_check "$pm" run "$s"
    done
  fi
fi

if [ "$ran" -eq 0 ]; then
  echo 'SKIPPED: NOTHING WAS CHECKED (no package.json check scripts or AI_CHECK_COMMANDS)'
  if [ "$strict" -eq 1 ]; then
    echo 'FAILED: strict mode requires at least one check' >&2
    exit 3
  fi
else
  echo "PASSED: $ran check(s) passed"
fi
