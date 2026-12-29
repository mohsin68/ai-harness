#!/usr/bin/env bash
# Run with bash tests/ai-check-test.sh. No package installs or network needed.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export HOME="$work/home" GIT_CONFIG_NOSYSTEM=1
mkdir -p "$HOME" "$work/repo" "$work/bin"
unset AI_CHECK_STRICT AI_CHECK_COMMANDS
node_path=$(command -v node) || { echo 'Node required for fixture tests' >&2; exit 1; }
for tool in bash git env; do ln -s "$(command -v "$tool")" "$work/bin/$tool"; done
ln -s "$node_path" "$work/bin/node"
git -C "$work/repo" init -q
bash "$root/init-project.sh" "$work/repo" >/dev/null
cd "$work/repo"

# Invoke the generated hook, not just the template. The isolated PATH lets us
# control which package managers are available independent of the host.
check() {
  local expected=$1 marker=$2 actual=0 output
  shift 2
  output=$(PATH="$work/bin" "$@" .git/hooks/pre-push 2>&1) || actual=$?
  if [ "$actual" -ne "$expected" ] || [[ "$output" != *"$marker"* ]]; then
    printf 'expected %s / %s, got %s / %s\n' "$expected" "$marker" "$actual" "$output" >&2
    exit 1
  fi
}
check 0 'SKIPPED:' env
check 3 'FAILED: strict mode' env AI_CHECK_STRICT=1
printf '{"scripts":{}}\n' > package.json
check 0 'SKIPPED:' env
check 3 'FAILED: strict mode' env AI_CHECK_STRICT=1
printf '{"scripts":{"lint":"anything","test":"anything"}}\n' > package.json
check 2 "package manager 'npm' is not installed" env
for pm in npm pnpm yarn bun; do
  cat > "$work/bin/$pm" <<'SH'
#!/bin/bash
printf '%s:%s\n' "${0##*/}" "$*" >> "$CHECK_LOG"
[ "$CI" = true ] && { [ "$*" != 'run test' ] || [ "${CHECK_FAIL:-0}" = 0 ]; }
SH
  chmod +x "$work/bin/$pm"
done
export CHECK_LOG="$work/commands"
check 0 'PASSED: 2 check(s) passed' env
[ "$(cat "$CHECK_LOG")" = $'npm:run lint\nnpm:run test' ]
: > pnpm-lock.yaml; : > yarn.lock; : > bun.lockb; : > "$CHECK_LOG"
check 0 'PASSED: 2 check(s) passed' env
[ "$(cat "$CHECK_LOG")" = $'bun:run lint\nbun:run test' ]
rm bun.lockb; : > "$CHECK_LOG"
check 0 'PASSED: 2 check(s) passed' env
[ "$(cat "$CHECK_LOG")" = $'yarn:run lint\nyarn:run test' ]
rm yarn.lock; : > "$CHECK_LOG"
check 1 'FAILED: pnpm run test' env CHECK_FAIL=1
[ "$(cat "$CHECK_LOG")" = $'pnpm:run lint\npnpm:run test' ]
# A bad package file is unavailable, not a no-check success.
printf '{broken\n' > package.json
check 2 'UNAVAILABLE: cannot read package.json' env
rm package.json "$work/bin/node"
check 0 'PASSED: 2 check(s) passed' env AI_CHECK_COMMANDS=$'true\n\n[ "$CI" = true ]'
check 1 'FAILED: bash -c false' env AI_CHECK_COMMANDS=false
check 2 'AI_CHECK_STRICT must be 0 or 1' env AI_CHECK_STRICT=oops
printf '{"scripts":{"lint":"anything"}}\n' > package.json
check 2 'install Node' env
printf 'ai-check tests passed\n'
