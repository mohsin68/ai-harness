#!/usr/bin/env bash
# Copies the global rules, skills and subagents into Claude Code, Codex and Cursor.
# Tracks managed paths under ~/.ai-harness so reinstalls stay non-destructive.
#
# Usage:
#   bash install.sh                 # install or update managed files
#   bash install.sh --dry-run       # show actions without writing
#   bash install.sh --uninstall     # remove managed files only
#   bash install.sh --list-backups  # list backup stamps
#   bash install.sh --restore STAMP # copy a backup tree back into $HOME
#
# Extension point for tool adapters (#2): add destinations in install_all()
# and keep put_managed() as the only writer into tool directories.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
SRC="$ROOT/global"
STATE_DIR="${AI_HARNESS_STATE_DIR:-$HOME/.ai-harness}"
MANIFEST="$STATE_DIR/managed-files"
BACKUP_ROOT="${AI_HARNESS_BACKUP_ROOT:-$HOME/.ai-harness-backup}"

DRY_RUN=0
MODE=install
RESTORE_STAMP=

usage() {
  sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'
}

# --- path / manifest helpers -------------------------------------------------

rel_home() {
  # Print $1 relative to HOME when possible (portable; no GNU realpath).
  case "$1" in
    "$HOME"/*) printf '%s\n' "${1#"$HOME"/}" ;;
    *) printf '%s\n' "$1" ;;
  esac
}

abs_home() {
  case "$1" in
    /*) printf '%s\n' "$1" ;;
    *) printf '%s\n' "$HOME/$1" ;;
  esac
}

ensure_state_dir() {
  if [ "$DRY_RUN" -eq 0 ]; then
    mkdir -p "$STATE_DIR"
    [ -f "$MANIFEST" ] || : >"$MANIFEST"
  fi
}

is_managed() {
  local rel
  rel="$(rel_home "$1")"
  [ -f "$MANIFEST" ] || return 1
  grep -Fxq -- "$rel" "$MANIFEST"
}

mark_managed() {
  local rel
  rel="$(rel_home "$1")"
  if [ "$DRY_RUN" -eq 1 ]; then
    return 0
  fi
  ensure_state_dir
  if ! grep -Fxq -- "$rel" "$MANIFEST" 2>/dev/null; then
    printf '%s\n' "$rel" >>"$MANIFEST"
  fi
}

unmark_managed() {
  local rel tmp
  rel="$(rel_home "$1")"
  [ "$DRY_RUN" -eq 1 ] && return 0
  [ -f "$MANIFEST" ] || return 0
  tmp="$(mktemp "${TMPDIR:-/tmp}/ai-harness-manifest.XXXXXX")"
  grep -Fxv -- "$rel" "$MANIFEST" >"$tmp" || true
  mv "$tmp" "$MANIFEST"
}

same_content() {
  # True when both exist and match (file or directory tree).
  [ -e "$1" ] && [ -e "$2" ] || return 1
  diff -rq "$1" "$2" >/dev/null 2>&1
}

backup_existing() {
  local dest="$1" rel stamp dest_backup
  rel="$(rel_home "$dest")"
  stamp="${BACKUP_STAMP:-$(date +%Y%m%d-%H%M%S)-$$}"
  BACKUP_STAMP="$stamp"
  dest_backup="$BACKUP_ROOT/$stamp/$rel"
  if [ "$DRY_RUN" -eq 1 ]; then
    printf 'backup  %s -> %s\n' "$dest" "$dest_backup"
    return 0
  fi
  mkdir -p "$(dirname "$dest_backup")"
  cp -R "$dest" "$dest_backup"
  printf 'backup  %s -> %s\n' "$dest" "$dest_backup"
}

copy_into() {
  local src="$1" dest="$2"
  mkdir -p "$(dirname "$dest")"
  if [ -d "$src" ] && [ ! -d "$dest" ] && [ -e "$dest" ]; then
    printf 'error: refusing to replace non-directory %s with a directory\n' "$dest" >&2
    return 1
  fi
  if [ -e "$dest" ] || [ -L "$dest" ]; then
    rm -rf "$dest"
  fi
  cp -R "$src" "$dest"
}

say() {
  printf '%s\n' "$*"
}

# --- install / uninstall of one managed path ---------------------------------

# put_managed <source> <destination>
# Actions: create | skip | update | preserve | claim
put_managed() {
  local src="$1" dest="$2"

  if [ ! -e "$src" ]; then
    printf 'error: missing source %s\n' "$src" >&2
    return 1
  fi

  if [ ! -e "$dest" ] && [ ! -L "$dest" ]; then
    say "create  $dest"
    if [ "$DRY_RUN" -eq 0 ]; then
      copy_into "$src" "$dest"
    fi
    mark_managed "$dest"
    return 0
  fi

  if same_content "$src" "$dest"; then
    if is_managed "$dest"; then
      say "skip    $dest (unchanged)"
    else
      # Upgrade path: previous installer left identical content with no manifest.
      say "claim   $dest (matches harness; tracking as managed)"
      mark_managed "$dest"
    fi
    return 0
  fi

  if is_managed "$dest"; then
    say "update  $dest (managed; backing up then replacing)"
    backup_existing "$dest"
    if [ "$DRY_RUN" -eq 0 ]; then
      copy_into "$src" "$dest"
    fi
    mark_managed "$dest"
    return 0
  fi

  # Exists, differs, and is not managed: never silently disable user content.
  say "preserve $dest (differs from harness; not managed — left untouched)"
  return 0
}

remove_managed_path() {
  local dest="$1"
  if [ ! -e "$dest" ] && [ ! -L "$dest" ]; then
    say "absent  $dest"
    unmark_managed "$dest"
    return 0
  fi
  say "remove  $dest"
  if [ "$DRY_RUN" -eq 0 ]; then
    rm -rf "$dest"
  fi
  unmark_managed "$dest"
}

# --- Codex agent packaging (shared content -> tool file) ---------------------

write_codex_agent() {
  # write_codex_agent <markdown-agent> <output-toml>
  local agent="$1" out="$2" name desc
  name="$(basename "$agent" .md)"
  desc="$(sed -n 's/^description: //p' "$agent" | head -n 1)"
  {
    printf 'name = "%s"\n' "$name"
    printf 'description = "%s"\n' "$desc"
    printf 'sandbox_mode = "read-only"\n'
    printf "developer_instructions = '''\n"
    awk '/^---$/ { n++; next } n >= 2' "$agent"
    printf "'''\n"
  } >"$out"
}

# --- high-level install / uninstall ------------------------------------------

install_all() {
  local skill name agent tmp
  ensure_state_dir

  put_managed "$SRC/AGENTS.md" "$HOME/.claude/CLAUDE.md"
  put_managed "$SRC/AGENTS.md" "$HOME/.codex/AGENTS.md"

  # Skills: one managed unit per skill directory (siblings stay untouched).
  for skill in "$SRC"/skills/*; do
    [ -d "$skill" ] || continue
    name="$(basename "$skill")"
    case "$name" in
      .* ) continue ;;
    esac
    put_managed "$skill" "$HOME/.claude/skills/$name"
    put_managed "$skill" "$HOME/.agents/skills/$name"
  done

  for agent in "$SRC"/agents/*.md; do
    [ -f "$agent" ] || continue
    name="$(basename "$agent" .md)"
    put_managed "$agent" "$HOME/.claude/agents/$name.md"
    put_managed "$agent" "$HOME/.cursor/agents/$name.md"

    tmp="$(mktemp "${TMPDIR:-/tmp}/ai-harness-codex.XXXXXX")"
    write_codex_agent "$agent" "$tmp"
    put_managed "$tmp" "$HOME/.codex/agents/$name.toml"
    rm -f "$tmp"
  done
}

uninstall_all() {
  local rel dest tmp
  if [ ! -f "$MANIFEST" ]; then
    say "No manifest at $MANIFEST — nothing tracked to uninstall."
    say "Tip: look under $BACKUP_ROOT for copies from older installs."
    return 0
  fi
  # Read into a temp list so unmark_managed can rewrite the manifest safely.
  tmp="$(mktemp "${TMPDIR:-/tmp}/ai-harness-uninstall.XXXXXX")"
  # Skip blank lines and comments.
  grep -v '^[[:space:]]*$' "$MANIFEST" | grep -v '^#' >"$tmp" || true
  while IFS= read -r rel || [ -n "${rel:-}" ]; do
    [ -n "$rel" ] || continue
    dest="$(abs_home "$rel")"
    remove_managed_path "$dest"
  done <"$tmp"
  rm -f "$tmp"
  if [ "$DRY_RUN" -eq 0 ] && [ -f "$MANIFEST" ]; then
    rm -f "$MANIFEST"
    rmdir "$STATE_DIR" 2>/dev/null || true
  fi
}

list_backups() {
  local d
  if [ ! -d "$BACKUP_ROOT" ]; then
    say "No backups under $BACKUP_ROOT"
    return 0
  fi
  for d in "$BACKUP_ROOT"/*; do
    [ -d "$d" ] || continue
    say "$(basename "$d")"
  done
}

restore_backup() {
  local stamp="$1" src_root path rel dest list
  src_root="$BACKUP_ROOT/$stamp"
  if [ ! -d "$src_root" ]; then
    printf 'error: no backup stamp %s under %s\n' "$stamp" "$BACKUP_ROOT" >&2
    return 1
  fi
  # Restore file-by-file so a partial backup cannot wipe sibling dirs
  # (e.g. restoring .claude/CLAUDE.md must not replace all of .claude/).
  list="$(mktemp "${TMPDIR:-/tmp}/ai-harness-restore.XXXXXX")"
  find "$src_root" -type f >"$list"
  while IFS= read -r path || [ -n "${path:-}" ]; do
    [ -n "${path:-}" ] || continue
    rel="${path#"$src_root"/}"
    dest="$HOME/$rel"
    if [ -e "$dest" ] || [ -L "$dest" ]; then
      say "restore $dest (replacing current; backing up first)"
      backup_existing "$dest"
    else
      say "restore $dest"
    fi
    if [ "$DRY_RUN" -eq 0 ]; then
      mkdir -p "$(dirname "$dest")"
      cp "$path" "$dest"
    fi
  done <"$list"
  rm -f "$list"
  say "Restored from $src_root"
  say "Note: restored paths are not automatically marked managed."
}

# --- argv --------------------------------------------------------------------

while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help)
      usage
      exit 0
      ;;
    -n|--dry-run)
      DRY_RUN=1
      shift
      ;;
    --uninstall)
      MODE=uninstall
      shift
      ;;
    --list-backups)
      MODE=list-backups
      shift
      ;;
    --restore)
      MODE=restore
      if [ $# -lt 2 ]; then
        printf 'error: --restore needs a backup stamp (see --list-backups)\n' >&2
        exit 2
      fi
      RESTORE_STAMP="$2"
      shift 2
      ;;
    *)
      printf 'error: unknown option %s\n' "$1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

if [ "$DRY_RUN" -eq 1 ]; then
  say "dry-run: no files will be written"
fi

case "$MODE" in
  install)
    install_all
    if [ -n "${BACKUP_STAMP:-}" ] && [ "$DRY_RUN" -eq 0 ]; then
      say "Old managed files saved under $BACKUP_ROOT/$BACKUP_STAMP"
    fi
    if [ "$DRY_RUN" -eq 0 ]; then
      say "Done. Managed paths are listed in $MANIFEST"
      say "Last step: paste global/AGENTS.md into Cursor's User Rules."
      say "Uninstall: bash install.sh --uninstall"
      say "Restore a backup: bash install.sh --restore <stamp>"
    fi
    ;;
  uninstall)
    uninstall_all
    if [ "$DRY_RUN" -eq 0 ]; then
      say "Uninstall complete. Backups (if any) remain under $BACKUP_ROOT"
    fi
    ;;
  list-backups)
    list_backups
    ;;
  restore)
    restore_backup "$RESTORE_STAMP"
    ;;
esac
