#!/usr/bin/env bash
# Run with: bash tests/install-test.sh
# Uses a temporary HOME and never touches the real one.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
work="$(mktemp -d "${TMPDIR:-/tmp}/ai-harness-test.XXXXXX")"
trap 'rm -rf "$work"' EXIT

export HOME="$work/home"
mkdir -p "$HOME"
unset AI_HARNESS_STATE_DIR AI_HARNESS_BACKUP_ROOT BACKUP_STAMP

install_sh="$root/install.sh"
fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }
pass() { printf 'ok: %s\n' "$*"; }

assert_file() { [ -f "$1" ] || fail "expected file $1"; }
assert_dir() { [ -d "$1" ] || fail "expected dir $1"; }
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
files_equal() { diff -rq "$1" "$2" >/dev/null 2>&1; }

manifest_has() {
  # manifest_has <rel-path> — path-only or path<TAB>checksum
  awk -v p="$1" -F '\t' '$1 == p { found=1; exit } END { exit found ? 0 : 1 }' \
    "$HOME/.ai-harness/managed-files"
}

# Mutable harness tree for tests that change global/ without dirtying the repo.
setup_mutable_harness() {
  rm -rf "$work/harness"
  mkdir -p "$work/harness"
  cp "$root/install.sh" "$work/harness/install.sh"
  cp -R "$root/global" "$work/harness/global"
  cp -R "$root/adapters" "$work/harness/adapters"
  install_sh="$work/harness/install.sh"
}

# --- 1. Fresh install creates managed files + checksum manifest --------------
out="$(bash "$install_sh")"
assert_contains "$out" "create  $HOME/.claude/CLAUDE.md"
assert_file "$HOME/.claude/CLAUDE.md"
assert_file "$HOME/.codex/AGENTS.md"
assert_file "$HOME/.cursor/rules/ai-harness.mdc"
assert_dir "$HOME/.claude/skills/ship-feature"
assert_dir "$HOME/.agents/skills/ship-feature"
assert_dir "$HOME/.cursor/skills/ship-feature"
assert_file "$HOME/.claude/agents/explorer.md"
assert_file "$HOME/.cursor/agents/explorer.md"
assert_file "$HOME/.codex/agents/explorer.toml"
assert_file "$HOME/.ai-harness/managed-files"
manifest_has '.claude/CLAUDE.md' || fail 'manifest missing CLAUDE.md'
grep -q $'\t' "$HOME/.ai-harness/managed-files" || fail 'manifest should record checksums'
if grep -q '^sandbox_mode' "$HOME/.codex/agents/explorer.toml"; then
  fail 'codex agent still contains sandbox_mode'
fi
pass 'fresh install'

# --- 2. Second install is clean (no backups, skips) --------------------------
out="$(bash "$install_sh")"
assert_contains "$out" "skip    $HOME/.claude/CLAUDE.md"
assert_not_contains "$out" "create  "
assert_not_contains "$out" "update  "
assert_missing "$HOME/.ai-harness-backup"
count="$(find "$HOME/.claude/skills" -mindepth 1 -maxdepth 1 -type d | wc -l | tr -d ' ')"
assert_dir "$HOME/.claude/skills/feature-workflow"
[ "$count" = 6 ] || fail "unexpected skill dir count: $count"
pass 'idempotent reinstall'

# --- 3. Unrelated skills/agents remain untouched -----------------------------
mkdir -p "$HOME/.claude/skills/my-personal-skill"
echo 'mine' >"$HOME/.claude/skills/my-personal-skill/SKILL.md"
mkdir -p "$HOME/.agents/skills/other-skill"
echo 'other' >"$HOME/.agents/skills/other-skill/SKILL.md"
echo 'user-agent' >"$HOME/.claude/agents/custom.md"
echo 'cursor-agent' >"$HOME/.cursor/agents/custom.md"

out="$(bash "$install_sh")"
assert_contains "$out" "skip    $HOME/.claude/skills/ship-feature"
[ "$(cat "$HOME/.claude/skills/my-personal-skill/SKILL.md")" = mine ] || fail 'personal skill clobbered'
[ "$(cat "$HOME/.agents/skills/other-skill/SKILL.md")" = other ] || fail 'other skill clobbered'
[ "$(cat "$HOME/.claude/agents/custom.md")" = user-agent ] || fail 'custom agent clobbered'
[ "$(cat "$HOME/.cursor/agents/custom.md")" = cursor-agent ] || fail 'cursor custom agent clobbered'
pass 'unrelated skills/agents preserved'

# --- 4. Conflicting unmanaged rules file is preserved ------------------------
rm -f "$HOME/.ai-harness/managed-files"
printf 'my personal rules\n' >"$HOME/.claude/CLAUDE.md"
printf 'my codex rules\n' >"$HOME/.codex/AGENTS.md"
printf 'customized skill\n' >"$HOME/.claude/skills/ship-feature/SKILL.md"

out="$(bash "$install_sh")"
assert_contains "$out" "preserve $HOME/.claude/CLAUDE.md"
assert_contains "$out" "preserve $HOME/.codex/AGENTS.md"
assert_contains "$out" "preserve $HOME/.claude/skills/ship-feature"
[ "$(cat "$HOME/.claude/CLAUDE.md")" = 'my personal rules' ] || fail 'CLAUDE.md was replaced'
[ "$(cat "$HOME/.codex/AGENTS.md")" = 'my codex rules' ] || fail 'codex AGENTS.md was replaced'
[ "$(cat "$HOME/.claude/skills/ship-feature/SKILL.md")" = 'customized skill' ] || fail 'skill replaced'
assert_contains "$out" "claim   $HOME/.claude/agents/explorer.md"
pass 'unmanaged conflicts preserved'

# --- 5. User edits to managed files are preserved (not replaced) -------------
rm -rf "$HOME"
mkdir -p "$HOME"
install_sh="$root/install.sh"
bash "$install_sh" >/dev/null
printf '\n# local tweak\n' >>"$HOME/.claude/agents/explorer.md"
out="$(bash "$install_sh")"
assert_contains "$out" "preserve $HOME/.claude/agents/explorer.md"
assert_not_contains "$out" "update  $HOME/.claude/agents/explorer.md"
grep -q 'local tweak' "$HOME/.claude/agents/explorer.md" || fail 'user edit was replaced'
assert_missing "$HOME/.ai-harness-backup"
pass 'user edits preserved on reinstall'

# --- 6. Harness update replaces pristine managed copies (with backup) --------
setup_mutable_harness
rm -rf "$HOME"
mkdir -p "$HOME"
bash "$install_sh" >/dev/null
printf '\n# harness bump\n' >>"$work/harness/global/agents/explorer.md"
# Do not regenerate pristine.sha256 — on-disk copy still matches recorded sum.
out="$(bash "$install_sh")"
assert_contains "$out" "update  $HOME/.claude/agents/explorer.md"
# Claude drops the shared readonly field; Cursor keeps it.
sed '/^readonly: true$/d' "$work/harness/global/agents/explorer.md" >"$work/expected-claude-explorer.md"
files_equal "$work/expected-claude-explorer.md" "$HOME/.claude/agents/explorer.md" \
  || fail 'pristine managed agent was not updated'
backup_file="$(find "$HOME/.ai-harness-backup" -type f -name explorer.md | head -n 1)"
[ -n "$backup_file" ] || fail 'no backup of explorer.md'
grep -q 'harness bump' "$backup_file" && fail 'backup should be the previous pristine copy'
pass 'pristine managed update'

# --- 7. Dry-run shows actions and writes nothing new -------------------------
install_sh="$root/install.sh"
rm -rf "$HOME"
mkdir -p "$HOME"
bash "$install_sh" >/dev/null
rm -f "$HOME/.claude/CLAUDE.md"
printf 'stay\n' >"$HOME/.codex/AGENTS.md"
# Drop AGENTS.md tracking so dry-run reports preserve for the personal file.
if [ -f "$HOME/.ai-harness/managed-files" ]; then
  tmp="$(mktemp "${TMPDIR:-/tmp}/ai-harness-mani.XXXXXX")"
  awk -F '\t' '$1 != ".codex/AGENTS.md" { print }' "$HOME/.ai-harness/managed-files" >"$tmp"
  mv "$tmp" "$HOME/.ai-harness/managed-files"
fi
before="$(find "$HOME" -type f | sort)"
out="$(bash "$install_sh" --dry-run)"
after="$(find "$HOME" -type f | sort)"
assert_contains "$out" "dry-run: no files will be written"
assert_contains "$out" "create  $HOME/.claude/CLAUDE.md"
assert_contains "$out" "preserve $HOME/.codex/AGENTS.md"
[ "$before" = "$after" ] || fail 'dry-run modified the filesystem'
assert_missing "$HOME/.claude/CLAUDE.md"
[ "$(cat "$HOME/.codex/AGENTS.md")" = stay ] || fail 'dry-run changed AGENTS.md'
pass 'dry-run'

# --- 8. Uninstall removes pristine managed files; leaves unrelated -----------
rm -rf "$HOME"
mkdir -p "$HOME"
bash "$install_sh" >/dev/null
mkdir -p "$HOME/.claude/skills/keep-me"
echo keep >"$HOME/.claude/skills/keep-me/SKILL.md"
echo keep-agent >"$HOME/.claude/agents/keep-me.md"

out="$(bash "$install_sh" --uninstall)"
assert_contains "$out" "remove  $HOME/.claude/CLAUDE.md"
assert_missing "$HOME/.claude/CLAUDE.md"
assert_missing "$HOME/.claude/skills/ship-feature"
assert_missing "$HOME/.claude/agents/explorer.md"
assert_file "$HOME/.claude/skills/keep-me/SKILL.md"
assert_file "$HOME/.claude/agents/keep-me.md"
assert_missing "$HOME/.ai-harness/managed-files"
pass 'uninstall leaves unrelated files'

# --- 9. Restore brings a backup stamp back -----------------------------------
# Produce a backup via a pristine harness update (not a user-edit replace).
setup_mutable_harness
rm -rf "$HOME"
mkdir -p "$HOME"
bash "$install_sh" >/dev/null
old_claude="$(cat "$HOME/.claude/CLAUDE.md")"
printf '\n# harness bump\n' >>"$work/harness/global/AGENTS.md"
bash "$install_sh" >/dev/null
stamp="$(ls -1 "$HOME/.ai-harness-backup" | head -n 1)"
[ -n "$stamp" ] || fail 'expected a backup stamp after pristine update'
bash "$install_sh" --uninstall >/dev/null
assert_missing "$HOME/.claude/CLAUDE.md"
out="$(bash "$install_sh" --restore "$stamp")"
assert_contains "$out" "restore $HOME/.claude/CLAUDE.md"
assert_file "$HOME/.claude/CLAUDE.md"
[ "$(cat "$HOME/.claude/CLAUDE.md")" = "$old_claude" ] || fail 'restore did not bring back prior content'
pass 'restore'

# --- 10. Upgrade path: identical content claimed, no backup ------------------
install_sh="$root/install.sh"
rm -rf "$HOME"
mkdir -p "$HOME/.claude" "$HOME/.codex"
cp "$root/global/AGENTS.md" "$HOME/.claude/CLAUDE.md"
cp "$root/global/AGENTS.md" "$HOME/.codex/AGENTS.md"
out="$(bash "$install_sh")"
assert_contains "$out" "claim   $HOME/.claude/CLAUDE.md"
assert_contains "$out" "claim   $HOME/.codex/AGENTS.md"
assert_missing "$HOME/.ai-harness-backup"
manifest_has '.claude/CLAUDE.md' || fail 'claim did not track'
pass 'upgrade claim without backup'

# --- 11. Path-only manifest from earlier PR revision still works -------------
rm -rf "$HOME"
mkdir -p "$HOME"
bash "$install_sh" >/dev/null
# Downgrade manifest lines to path-only (no checksum), as written before.
tmp="$(mktemp "${TMPDIR:-/tmp}/ai-harness-mani.XXXXXX")"
awk -F '\t' '{ print $1 }' "$HOME/.ai-harness/managed-files" >"$tmp"
mv "$tmp" "$HOME/.ai-harness/managed-files"
out="$(bash "$install_sh")"
assert_contains "$out" "skip    $HOME/.claude/CLAUDE.md"
# Checksums should be rewritten on skip/claim refresh.
grep -q $'\t' "$HOME/.ai-harness/managed-files" || fail 'path-only manifest was not upgraded'
pass 'path-only manifest compatibility'

# --- 12. REVIEW: uninstall keeps user edits (and backs them up) --------------
rm -rf "$HOME"
mkdir -p "$HOME"
bash "$install_sh" >/dev/null
printf '\n# my edit\n' >>"$HOME/.claude/CLAUDE.md"
edited="$(cat "$HOME/.claude/CLAUDE.md")"
out="$(bash "$install_sh" --uninstall)"
assert_contains "$out" "keep    $HOME/.claude/CLAUDE.md"
assert_file "$HOME/.claude/CLAUDE.md"
[ "$(cat "$HOME/.claude/CLAUDE.md")" = "$edited" ] || fail 'uninstall deleted user edits'
backup_file="$(find "$HOME/.ai-harness-backup" -type f -name CLAUDE.md | head -n 1)"
[ -n "$backup_file" ] || fail 'uninstall did not back up user-modified file'
[ "$(cat "$backup_file")" = "$edited" ] || fail 'uninstall backup mismatch'
# Pristine managed paths should still be removed.
assert_missing "$HOME/.claude/agents/explorer.md"
pass 'uninstall keeps user edits'

# --- 13. REVIEW: reinstall preserves user edits to managed rules -------------
rm -rf "$HOME"
mkdir -p "$HOME"
bash "$install_sh" >/dev/null
printf '\n# Make this yours\n' >>"$HOME/.claude/CLAUDE.md"
edited="$(cat "$HOME/.claude/CLAUDE.md")"
out="$(bash "$install_sh")"
assert_contains "$out" "preserve $HOME/.claude/CLAUDE.md"
assert_not_contains "$out" "update  $HOME/.claude/CLAUDE.md"
[ "$(cat "$HOME/.claude/CLAUDE.md")" = "$edited" ] || fail 'reinstall replaced user rules'
pass 'reinstall preserves user rule edits'

# --- 14. REVIEW: pre-manifest install still receives harness updates ---------
# Uses tests/fixtures/pre-manifest-install.sh (no git / main branch required).
setup_mutable_harness
rm -rf "$HOME"
mkdir -p "$HOME"
cp "$root/tests/fixtures/pre-manifest-install.sh" "$work/harness/install-old.sh"
bash "$work/harness/install-old.sh" >/dev/null
assert_missing "$HOME/.ai-harness/managed-files"
assert_file "$HOME/.claude/agents/reviewer.md"
# Old Codex TOML (sandbox_mode) must be treated as pristine, not a user edit.
assert_contains "$(cat "$HOME/.codex/agents/explorer.toml")" 'sandbox_mode'
# Change harness source; leave pristine.sha256 (and on-disk copy) at the old hash.
printf '\n# upstream change\n' >>"$work/harness/global/agents/reviewer.md"
out="$(bash "$work/harness/install.sh")"
assert_contains "$out" "update  $HOME/.claude/agents/reviewer.md"
grep -q 'upstream change' "$HOME/.claude/agents/reviewer.md" || fail 'pre-manifest copy was not updated'
# Untouched older Codex agent packaging must update to the adapter TOML.
assert_contains "$out" "update  $HOME/.codex/agents/explorer.toml"
if grep -q '^sandbox_mode' "$HOME/.codex/agents/explorer.toml"; then
  fail 'legacy codex toml was preserved as if user-edited'
fi
# Pre-manifest Cursor agent was raw Markdown; adapter rewrite should update it.
assert_contains "$out" "update  $HOME/.cursor/agents/explorer.md"
assert_contains "$(cat "$HOME/.cursor/agents/explorer.md")" 'readonly: true'
pass 'pre-manifest pristine upgrade'

# --- 15. list-backups and help -----------------------------------------------
install_sh="$root/install.sh"
rm -rf "$HOME"
mkdir -p "$HOME"
out="$(bash "$install_sh" --help)"
assert_contains "$out" "--dry-run"
out="$(bash "$install_sh" --list-backups)"
assert_contains "$out" "No backups"
pass 'help and list-backups'

printf 'install tests passed\n'
