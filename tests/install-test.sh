#!/usr/bin/env bash
# Run with: bash tests/install-test.sh
# Uses a temporary HOME and never touches the real one.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
work="$(mktemp -d "${TMPDIR:-/tmp}/ai-harness-test.XXXXXX")"
trap 'rm -rf "$work"' EXIT

export HOME="$work/home"
mkdir -p "$HOME"
# Isolate harness state/backups under the fake HOME (defaults already do).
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

# --- 1. Fresh install creates managed files + manifest -----------------------
out="$(bash "$install_sh")"
assert_contains "$out" "create  $HOME/.claude/CLAUDE.md"
assert_file "$HOME/.claude/CLAUDE.md"
assert_file "$HOME/.codex/AGENTS.md"
assert_dir "$HOME/.claude/skills/ship-feature"
assert_dir "$HOME/.agents/skills/ship-feature"
assert_file "$HOME/.claude/agents/explorer.md"
assert_file "$HOME/.cursor/agents/explorer.md"
assert_file "$HOME/.codex/agents/explorer.toml"
assert_file "$HOME/.ai-harness/managed-files"
grep -Fxq '.claude/CLAUDE.md' "$HOME/.ai-harness/managed-files" || fail 'manifest missing CLAUDE.md'
pass 'fresh install'

# --- 2. Second install is clean (no backups, skips) --------------------------
out="$(bash "$install_sh")"
assert_contains "$out" "skip    $HOME/.claude/CLAUDE.md"
assert_not_contains "$out" "create  "
assert_not_contains "$out" "update  "
assert_missing "$HOME/.ai-harness-backup"
# No duplicate skill dirs
count="$(find "$HOME/.claude/skills" -mindepth 1 -maxdepth 1 -type d | wc -l | tr -d ' ')"
# ship-feature redesign-ui review-pr onboard-project vue-to-react = 5
[ "$count" = 5 ] || fail "unexpected skill dir count: $count"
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
# Simulate a personal CLAUDE.md after uninstalling tracking, or a never-managed file.
rm -f "$HOME/.ai-harness/managed-files"
printf 'my personal rules\n' >"$HOME/.claude/CLAUDE.md"
printf 'my codex rules\n' >"$HOME/.codex/AGENTS.md"
# Skill the user customized under a harness name, also unmanaged now:
printf 'customized skill\n' >"$HOME/.claude/skills/ship-feature/SKILL.md"

out="$(bash "$install_sh")"
assert_contains "$out" "preserve $HOME/.claude/CLAUDE.md"
assert_contains "$out" "preserve $HOME/.codex/AGENTS.md"
assert_contains "$out" "preserve $HOME/.claude/skills/ship-feature"
[ "$(cat "$HOME/.claude/CLAUDE.md")" = 'my personal rules' ] || fail 'CLAUDE.md was replaced'
[ "$(cat "$HOME/.codex/AGENTS.md")" = 'my codex rules' ] || fail 'codex AGENTS.md was replaced'
[ "$(cat "$HOME/.claude/skills/ship-feature/SKILL.md")" = 'customized skill' ] || fail 'skill replaced'
# Matching agents still get claimed/created as managed
assert_contains "$out" "claim   $HOME/.claude/agents/explorer.md"
pass 'unmanaged conflicts preserved'

# --- 5. Managed update backs up then replaces --------------------------------
# Re-claim by matching content, then dirty a managed file via edit + reinstall
# after marking managed with a fresh matching install on a clean path.
rm -rf "$HOME/.claude/agents" "$HOME/.cursor/agents" "$HOME/.codex/agents"
rm -f "$HOME/.ai-harness/managed-files"
mkdir -p "$HOME/.claude/agents" "$HOME/.cursor/agents" "$HOME/.codex/agents"
cp "$root/global/agents/explorer.md" "$HOME/.claude/agents/explorer.md"
out="$(bash "$install_sh")"
assert_contains "$out" "claim   $HOME/.claude/agents/explorer.md"
printf '\n# local tweak\n' >>"$HOME/.claude/agents/explorer.md"
out="$(bash "$install_sh")"
assert_contains "$out" "update  $HOME/.claude/agents/explorer.md"
assert_dir "$HOME/.ai-harness-backup"
files_equal "$root/global/agents/explorer.md" "$HOME/.claude/agents/explorer.md" \
  || fail 'managed agent was not restored to harness version'
# Backup should hold the tweaked copy
backup_file="$(find "$HOME/.ai-harness-backup" -type f -name explorer.md | head -n 1)"
[ -n "$backup_file" ] || fail 'no backup of explorer.md'
grep -q 'local tweak' "$backup_file" || fail 'backup missing local tweak'
pass 'managed conflict backed up and updated'

# --- 6. Dry-run shows actions and writes nothing new -------------------------
# Reset rules paths to missing so dry-run reports create; keep personal files aside.
rm -f "$HOME/.claude/CLAUDE.md"
printf 'stay\n' >"$HOME/.codex/AGENTS.md"
# Ensure AGENTS.md is not managed so dry-run says preserve
rel_list="$HOME/.ai-harness/managed-files"
if [ -f "$rel_list" ]; then
  tmp="$(mktemp "${TMPDIR:-/tmp}/ai-harness-mani.XXXXXX")"
  grep -Fxv '.codex/AGENTS.md' "$rel_list" >"$tmp" || true
  mv "$tmp" "$rel_list"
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

# --- 7. Uninstall removes only managed files ---------------------------------
# Install cleanly into a fresh HOME subtree for uninstall clarity.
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

# --- 8. Restore brings a backup stamp back -----------------------------------
rm -rf "$HOME"
mkdir -p "$HOME"
bash "$install_sh" >/dev/null
printf '\n# tweak\n' >>"$HOME/.claude/CLAUDE.md"
bash "$install_sh" >/dev/null
stamp="$(ls -1 "$HOME/.ai-harness-backup" | head -n 1)"
[ -n "$stamp" ] || fail 'expected a backup stamp after managed update'
# Uninstall managed files, then restore the stamp (personal tweak backup).
bash "$install_sh" --uninstall >/dev/null
assert_missing "$HOME/.claude/CLAUDE.md"
out="$(bash "$install_sh" --restore "$stamp")"
assert_contains "$out" "restore $HOME/.claude/CLAUDE.md"
assert_file "$HOME/.claude/CLAUDE.md"
grep -q 'tweak' "$HOME/.claude/CLAUDE.md" || fail 'restore did not bring back tweak'
pass 'restore'

# --- 9. Upgrade path: identical content claimed, no backup -------------------
rm -rf "$HOME"
mkdir -p "$HOME/.claude" "$HOME/.codex"
cp "$root/global/AGENTS.md" "$HOME/.claude/CLAUDE.md"
cp "$root/global/AGENTS.md" "$HOME/.codex/AGENTS.md"
out="$(bash "$install_sh")"
assert_contains "$out" "claim   $HOME/.claude/CLAUDE.md"
assert_contains "$out" "claim   $HOME/.codex/AGENTS.md"
assert_missing "$HOME/.ai-harness-backup"
grep -Fxq '.claude/CLAUDE.md' "$HOME/.ai-harness/managed-files" || fail 'claim did not track'
pass 'upgrade claim without backup'

# --- 10. list-backups and help -----------------------------------------------
out="$(bash "$install_sh" --help)"
assert_contains "$out" "--dry-run"
out="$(bash "$install_sh" --list-backups)"
assert_contains "$out" "No backups"
pass 'help and list-backups'

printf 'install tests passed\n'
