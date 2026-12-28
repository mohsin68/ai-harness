#!/usr/bin/env bash
# Runs the project's own typecheck, lint and test scripts. Any tool or git can call it.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"

if [ ! -f package.json ]; then echo "No package.json: NOTHING WAS CHECKED"; exit 0; fi

pm=npm
[ -f pnpm-lock.yaml ] && pm=pnpm
[ -f yarn.lock ] && pm=yarn
{ [ -f bun.lock ] || [ -f bun.lockb ]; } && pm=bun

export CI=true   # makes test runners such as Vitest run once instead of watching
ran=0
for s in typecheck type-check lint test; do
  if node -e 'process.exit(require("./package.json").scripts?.[process.argv[1]] ? 0 : 1)' "$s"; then
    echo "== $pm run $s"
    "$pm" run "$s"
    ran=$((ran + 1))
  fi
done

if [ "$ran" -eq 0 ]; then echo "No typecheck/lint/test scripts: NOTHING WAS CHECKED"; else echo "OK: $ran check(s) passed"; fi
