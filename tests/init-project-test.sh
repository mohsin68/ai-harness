#!/usr/bin/env bash
# Run with: bash tests/init-project-test.sh
# Uses a temporary directory and never touches real repos or HOME.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
work="$(mktemp -d "${TMPDIR:-/tmp}/ai-harness-init-test.XXXXXX")"
trap 'rm -rf "$work"' EXIT

init_sh="$root/init-project.sh"
fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }
pass() { printf 'ok: %s\n' "$*"; }

assert_file() { [ -f "$1" ] || fail "expected file $1"; }
assert_missing() { [ ! -e "$1" ] || fail "expected absent $1"; }
assert_contains() {
  local haystack="$1" needle="$2"
  case "$haystack" in
    *"$needle"*) ;;
    *) fail "expected output to contain: $needle (got: $haystack)" ;;
  esac
}
assert_not_contains() {
  local haystack="$1" needle="$2"
  case "$haystack" in
    *"$needle"*) fail "did not expect: $needle (got: $haystack)" ;;
  esac
}
files_equal() { diff -q "$1" "$2" >/dev/null 2>&1; }

make_repo() {
  local dir="$1"
  mkdir -p "$dir"
  (
    cd "$dir"
    git init -q
    git config user.email "test@example.com"
    git config user.name "ai-harness test"
    # Detach from any global template hooksPath for isolation.
    git config --unset-all core.hooksPath 2>/dev/null || true
  )
}

# --- 1. Fresh init creates project files + pre-push hook ---------------------
repo="$work/fresh"
make_repo "$repo"
out="$(bash "$init_sh" "$repo")"
assert_contains "$out" "created AGENTS.md"
assert_contains "$out" "created docs/ai/CONTEXT.md"
assert_contains "$out" "created scripts/ai-check.sh"
assert_contains "$out" "created CLAUDE.md"
assert_contains "$out" "added pre-push hook"
assert_file "$repo/AGENTS.md"
assert_file "$repo/docs/ai/CONTEXT.md"
assert_file "$repo/scripts/ai-check.sh"
assert_file "$repo/CLAUDE.md"
files_equal "$root/templates/AGENTS.md" "$repo/AGENTS.md" || fail 'AGENTS.md != template'
files_equal "$root/templates/CONTEXT.md" "$repo/docs/ai/CONTEXT.md" || fail 'CONTEXT.md != template'
files_equal "$root/templates/ai-check.sh" "$repo/scripts/ai-check.sh" || fail 'ai-check.sh != template'
[ "$(cat "$repo/CLAUDE.md")" = '@AGENTS.md' ] || fail 'CLAUDE.md content wrong'
hook="$(cd "$repo" && git rev-parse --git-path hooks/pre-push)"
case "$hook" in
  /*) ;;
  *) hook="$repo/$hook" ;;
esac
assert_file "$hook"
[ -x "$hook" ] || fail 'pre-push not executable'
grep -q 'scripts/ai-check.sh' "$hook" || fail 'pre-push missing ai-check'
# Default init should not touch info/exclude with private paths
exclude="$(cd "$repo" && git rev-parse --git-path info/exclude)"
case "$exclude" in
  /*) ;;
  *) exclude="$repo/$exclude" ;;
esac
if [ -f "$exclude" ]; then
  assert_not_contains "$(cat "$exclude")" '/AGENTS.md'
fi
pass 'fresh init + generated config + pre-push'

# --- 2. --private excludes newly created files from git ----------------------
repo="$work/private"
make_repo "$repo"
out="$(bash "$init_sh" "$repo" --private)"
assert_contains "$out" "created AGENTS.md"
exclude="$(cd "$repo" && git rev-parse --git-path info/exclude)"
case "$exclude" in
  /*) ;;
  *) exclude="$repo/$exclude" ;;
esac
assert_file "$exclude"
excl="$(cat "$exclude")"
assert_contains "$excl" '/AGENTS.md'
assert_contains "$excl" '/docs/ai/CONTEXT.md'
assert_contains "$excl" '/scripts/ai-check.sh'
assert_contains "$excl" '/CLAUDE.md'
assert_contains "$excl" '/docs/ai/HANDOFF.md'
pass '--private exclude entries'

# --- 3. Existing project files are kept --------------------------------------
repo="$work/existing"
make_repo "$repo"
mkdir -p "$repo/docs/ai" "$repo/scripts"
printf 'keep-agents\n' >"$repo/AGENTS.md"
printf 'keep-context\n' >"$repo/docs/ai/CONTEXT.md"
printf 'keep-check\n' >"$repo/scripts/ai-check.sh"
printf 'keep-claude\n' >"$repo/CLAUDE.md"
out="$(bash "$init_sh" "$repo")"
assert_contains "$out" "kept existing AGENTS.md"
assert_contains "$out" "kept existing docs/ai/CONTEXT.md"
assert_contains "$out" "kept existing scripts/ai-check.sh"
assert_contains "$out" "kept existing CLAUDE.md"
[ "$(cat "$repo/AGENTS.md")" = 'keep-agents' ] || fail 'AGENTS.md overwritten'
[ "$(cat "$repo/docs/ai/CONTEXT.md")" = 'keep-context' ] || fail 'CONTEXT.md overwritten'
[ "$(cat "$repo/scripts/ai-check.sh")" = 'keep-check' ] || fail 'ai-check overwritten'
[ "$(cat "$repo/CLAUDE.md")" = 'keep-claude' ] || fail 'CLAUDE.md overwritten'
pass 'existing files kept'

# --- 4. Existing pre-push hook: none added -----------------------------------
repo="$work/existing-hook"
make_repo "$repo"
hook="$(cd "$repo" && git rev-parse --git-path hooks/pre-push)"
case "$hook" in
  /*) ;;
  *) hook="$repo/$hook" ;;
esac
mkdir -p "$(dirname "$hook")"
printf '#!/bin/sh\necho custom-hook\n' >"$hook"
chmod +x "$hook"
out="$(bash "$init_sh" "$repo")"
assert_contains "$out" "already manages git hooks"
assert_not_contains "$out" "added pre-push hook"
grep -qx 'echo custom-hook' "$hook" || fail 'existing hook replaced'
pass 'existing pre-push left alone'

# --- 5. core.hooksPath set: none added ---------------------------------------
repo="$work/hooks-path"
make_repo "$repo"
custom_hooks="$work/custom-hooks"
mkdir -p "$custom_hooks"
(
  cd "$repo"
  git config core.hooksPath "$custom_hooks"
)
out="$(bash "$init_sh" "$repo")"
assert_contains "$out" "already manages git hooks"
assert_not_contains "$out" "added pre-push hook"
assert_missing "$custom_hooks/pre-push"
# Default .git/hooks/pre-push must not be created either.
assert_missing "$repo/.git/hooks/pre-push"
pass 'core.hooksPath skips hook install'

# --- 6. Unknown option fails -------------------------------------------------
repo="$work/bad-opt"
make_repo "$repo"
if out="$(bash "$init_sh" "$repo" --nope 2>&1)"; then
  fail 'expected non-zero exit for unknown option'
fi
assert_contains "$out" "Unknown option"
pass 'unknown option rejected'

printf 'init-project tests passed\n'
