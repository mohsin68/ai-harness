#!/usr/bin/env bash
# Copies the global rules, skills and subagents into Claude Code, Codex and Cursor.
# Tracks managed paths under ~/.ai-harness so reinstalls stay non-destructive.
#
# Usage:
#   bash install.sh                 # install or update managed files
#   bash install.sh --dry-run       # show actions without writing
#   bash install.sh --uninstall     # remove pristine managed files; keep user edits
#   bash install.sh --list-backups  # list backup stamps
#   bash install.sh --restore STAMP # copy a backup tree back into $HOME
#   bash install.sh --write-pristine  # regenerate global/pristine.sha256 (maintainers)
#
# Manifest lines: "rel/path" or "rel/path<TAB>sha256" (path-only lines from earlier
# revisions of this installer still work).
#
# A destination is replaced only when it is still pristine harness content:
# the checksum we last installed, or a known checksum in global/pristine.sha256.
# User edits are preserved on install and left in place on uninstall.
#
# Extension point for tool adapters: add destinations in install_all()
# and keep put_managed() as the only writer into tool directories.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
SRC="$ROOT/global"
PRISTINE_FILE="$SRC/pristine.sha256"
STATE_DIR="${AI_HARNESS_STATE_DIR:-$HOME/.ai-harness}"
MANIFEST="$STATE_DIR/managed-files"
BACKUP_ROOT="${AI_HARNESS_BACKUP_ROOT:-$HOME/.ai-harness-backup}"

DRY_RUN=0
MODE=install
RESTORE_STAMP=

usage() {
  sed -n '2,16p' "$0" | sed 's/^# \{0,1\}//'
}

# --- hashing -----------------------------------------------------------------

sha256_file() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$1" | awk '{print $1}'
  else
    openssl dgst -sha256 "$1" | awk '{print $NF}'
  fi
}

sha256_stdin() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum | awk '{print $1}'
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 | awk '{print $1}'
  else
    openssl dgst -sha256 | awk '{print $NF}'
  fi
}

# Fingerprint a file or directory tree (stable across macOS/Linux).
fingerprint() {
  local path="$1" tmp
  if [ -f "$path" ]; then
    sha256_file "$path"
    return 0
  fi
  if [ -d "$path" ]; then
    tmp="$(mktemp "${TMPDIR:-/tmp}/ai-harness-fp.XXXXXX")"
    # LC_ALL=C for stable sort; skip Finder junk.
    (
      cd "$path" || exit 1
      find . -type f ! -name '.DS_Store' | LC_ALL=C sort | while IFS= read -r f; do
        printf '%s  %s\n' "$(sha256_file "$f")" "$f"
      done
    ) >"$tmp"
    sha256_file "$tmp"
    rm -f "$tmp"
    return 0
  fi
  printf 'error: cannot fingerprint %s\n' "$path" >&2
  return 1
}

# --- path / manifest helpers -------------------------------------------------

rel_home() {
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

# Map a HOME-relative destination to a pristine.sha256 key.
dest_to_key() {
  local rel="$1" base
  case "$rel" in
    .claude/CLAUDE.md|.codex/AGENTS.md)
      printf '%s\n' 'AGENTS.md'
      ;;
    .claude/skills/*|.agents/skills/*)
      printf 'skills/%s\n' "$(basename "$rel")"
      ;;
    .claude/agents/*.md|.cursor/agents/*.md)
      printf 'agents/%s\n' "$(basename "$rel")"
      ;;
    .codex/agents/*.toml)
      base="$(basename "$rel" .toml)"
      printf 'agents/%s.codex.toml\n' "$base"
      ;;
    *)
      printf '\n'
      ;;
  esac
}

ensure_state_dir() {
  if [ "$DRY_RUN" -eq 0 ]; then
    mkdir -p "$STATE_DIR"
    [ -f "$MANIFEST" ] || : >"$MANIFEST"
  fi
}

# True if manifest has an entry for this destination (path-only or with checksum).
is_managed() {
  local rel
  rel="$(rel_home "$1")"
  [ -f "$MANIFEST" ] || return 1
  awk -v p="$rel" -F '\t' '
    $0 ~ /^[[:space:]]*#/ { next }
    NF == 0 { next }
    $1 == p { found=1; exit }
    END { exit found ? 0 : 1 }
  ' "$MANIFEST"
}

# Print recorded checksum for dest, or empty if path-only / missing.
manifest_sum() {
  local rel
  rel="$(rel_home "$1")"
  [ -f "$MANIFEST" ] || { printf '\n'; return 0; }
  awk -v p="$rel" -F '\t' '
    $0 ~ /^[[:space:]]*#/ { next }
    $1 == p {
      if (NF >= 2) print $2
      else print ""
      found=1
      exit
    }
    END { if (!found) print "" }
  ' "$MANIFEST"
}

# Write or replace a manifest entry as path<TAB>checksum.
set_manifest_entry() {
  local dest="$1" sum="$2" rel tmp
  rel="$(rel_home "$dest")"
  if [ "$DRY_RUN" -eq 1 ]; then
    return 0
  fi
  ensure_state_dir
  tmp="$(mktemp "${TMPDIR:-/tmp}/ai-harness-manifest.XXXXXX")"
  if [ -f "$MANIFEST" ]; then
    awk -v p="$rel" -F '\t' '
      $0 ~ /^[[:space:]]*#/ { print; next }
      NF == 0 { print; next }
      $1 == p { next }
      { print }
    ' "$MANIFEST" >"$tmp" || true
  else
    : >"$tmp"
  fi
  printf '%s\t%s\n' "$rel" "$sum" >>"$tmp"
  mv "$tmp" "$MANIFEST"
}

unmark_managed() {
  local rel tmp
  rel="$(rel_home "$1")"
  [ "$DRY_RUN" -eq 1 ] && return 0
  [ -f "$MANIFEST" ] || return 0
  tmp="$(mktemp "${TMPDIR:-/tmp}/ai-harness-manifest.XXXXXX")"
  awk -v p="$rel" -F '\t' '
    $0 ~ /^[[:space:]]*#/ { print; next }
    NF == 0 { print; next }
    $1 == p { next }
    { print }
  ' "$MANIFEST" >"$tmp" || true
  mv "$tmp" "$MANIFEST"
}

# True when checksum is a known pristine hash for key (global/pristine.sha256).
is_known_pristine() {
  local key="$1" sum="$2"
  [ -n "$key" ] && [ -n "$sum" ] || return 1
  [ -f "$PRISTINE_FILE" ] || return 1
  awk -v k="$key" -v s="$sum" '
    $0 ~ /^[[:space:]]*#/ { next }
    NF >= 2 && $1 == k && $2 == s { found=1; exit }
    END { exit found ? 0 : 1 }
  ' "$PRISTINE_FILE"
}

# Dest is still harness content we may safely replace or remove.
is_pristine_dest() {
  local dest="$1" fp="$2" recorded="$3" key="$4"
  if [ -n "$recorded" ] && [ "$fp" = "$recorded" ]; then
    return 0
  fi
  if [ -z "$key" ]; then
    key="$(dest_to_key "$(rel_home "$dest")")"
  fi
  is_known_pristine "$key" "$fp"
}

same_content() {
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

# put_managed <source> <destination> [pristine-key]
# Actions: create | skip | claim | update | preserve
put_managed() {
  local src="$1" dest="$2" key="${3:-}" fp_src fp_dest recorded

  if [ ! -e "$src" ]; then
    printf 'error: missing source %s\n' "$src" >&2
    return 1
  fi

  if [ -z "$key" ]; then
    case "$src" in
      "$SRC"/*) key="${src#"$SRC"/}" ;;
    esac
  fi

  fp_src="$(fingerprint "$src")"

  if [ ! -e "$dest" ] && [ ! -L "$dest" ]; then
    say "create  $dest"
    if [ "$DRY_RUN" -eq 0 ]; then
      copy_into "$src" "$dest"
    fi
    set_manifest_entry "$dest" "$fp_src"
    return 0
  fi

  fp_dest="$(fingerprint "$dest")"
  recorded="$(manifest_sum "$dest")"

  if [ "$fp_dest" = "$fp_src" ]; then
    if is_managed "$dest"; then
      say "skip    $dest (unchanged)"
    else
      say "claim   $dest (matches harness; tracking as managed)"
    fi
    set_manifest_entry "$dest" "$fp_src"
    return 0
  fi

  # Dest differs from current harness. Replace only if still pristine.
  if is_pristine_dest "$dest" "$fp_dest" "$recorded" "$key"; then
    say "update  $dest (pristine harness copy; backing up then replacing)"
    backup_existing "$dest"
    if [ "$DRY_RUN" -eq 0 ]; then
      copy_into "$src" "$dest"
    fi
    set_manifest_entry "$dest" "$fp_src"
    return 0
  fi

  # Keep any existing managed entry so uninstall still recognizes the path;
  # do not refresh the checksum to the edited content.
  say "preserve $dest (user-modified or unknown; left untouched)"
  return 0
}

remove_managed_path() {
  local dest="$1" fp recorded key
  if [ ! -e "$dest" ] && [ ! -L "$dest" ]; then
    say "absent  $dest"
    unmark_managed "$dest"
    return 0
  fi
  recorded="$(manifest_sum "$dest")"
  fp="$(fingerprint "$dest")"
  key="$(dest_to_key "$(rel_home "$dest")")"
  if is_pristine_dest "$dest" "$fp" "$recorded" "$key"; then
    say "remove  $dest"
    if [ "$DRY_RUN" -eq 0 ]; then
      rm -rf "$dest"
    fi
  else
    # Never drop user edits: leave them in place and keep a backup copy.
    say "keep    $dest (user-modified; left in place)"
    backup_existing "$dest"
  fi
  unmark_managed "$dest"
}

# --- Codex agent packaging (shared content -> tool file) ---------------------

write_codex_agent() {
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

# --- pristine baseline generation --------------------------------------------

write_pristine_file() {
  local out="$PRISTINE_FILE" tmp skill name agent toml fp
  tmp="$(mktemp "${TMPDIR:-/tmp}/ai-harness-pristine.XXXXXX")"
  {
    printf '# Known pristine fingerprints for pre-manifest and path-only upgrades.\n'
    printf '# Format: <key> <sha256>   (multiple hashes per key are allowed)\n'
    printf '# Regenerate with: bash install.sh --write-pristine\n'
    fp="$(fingerprint "$SRC/AGENTS.md")"
    printf 'AGENTS.md %s\n' "$fp"
    for skill in "$SRC"/skills/*; do
      [ -d "$skill" ] || continue
      name="$(basename "$skill")"
      case "$name" in .* ) continue ;; esac
      fp="$(fingerprint "$skill")"
      printf 'skills/%s %s\n' "$name" "$fp"
    done
    for agent in "$SRC"/agents/*.md; do
      [ -f "$agent" ] || continue
      name="$(basename "$agent" .md)"
      fp="$(fingerprint "$agent")"
      printf 'agents/%s.md %s\n' "$name" "$fp"
      toml="$(mktemp "${TMPDIR:-/tmp}/ai-harness-codex.XXXXXX")"
      write_codex_agent "$agent" "$toml"
      fp="$(fingerprint "$toml")"
      printf 'agents/%s.codex.toml %s\n' "$name" "$fp"
      rm -f "$toml"
    done
  } >"$tmp"
  mv "$tmp" "$out"
  say "Wrote $out"
}

# --- high-level install / uninstall ------------------------------------------

install_all() {
  local skill name agent tmp
  ensure_state_dir

  put_managed "$SRC/AGENTS.md" "$HOME/.claude/CLAUDE.md" 'AGENTS.md'
  put_managed "$SRC/AGENTS.md" "$HOME/.codex/AGENTS.md" 'AGENTS.md'

  for skill in "$SRC"/skills/*; do
    [ -d "$skill" ] || continue
    name="$(basename "$skill")"
    case "$name" in
      .* ) continue ;;
    esac
    put_managed "$skill" "$HOME/.claude/skills/$name" "skills/$name"
    put_managed "$skill" "$HOME/.agents/skills/$name" "skills/$name"
  done

  for agent in "$SRC"/agents/*.md; do
    [ -f "$agent" ] || continue
    name="$(basename "$agent" .md)"
    put_managed "$agent" "$HOME/.claude/agents/$name.md" "agents/$name.md"
    put_managed "$agent" "$HOME/.cursor/agents/$name.md" "agents/$name.md"

    tmp="$(mktemp "${TMPDIR:-/tmp}/ai-harness-codex.XXXXXX")"
    write_codex_agent "$agent" "$tmp"
    put_managed "$tmp" "$HOME/.codex/agents/$name.toml" "agents/$name.codex.toml"
    rm -f "$tmp"
  done
}

uninstall_all() {
  local line rel dest tmp
  if [ ! -f "$MANIFEST" ]; then
    say "No manifest at $MANIFEST — nothing tracked to uninstall."
    say "Tip: look under $BACKUP_ROOT for copies from older installs."
    return 0
  fi
  tmp="$(mktemp "${TMPDIR:-/tmp}/ai-harness-uninstall.XXXXXX")"
  grep -v '^[[:space:]]*$' "$MANIFEST" | grep -v '^#' >"$tmp" || true
  while IFS= read -r line || [ -n "${line:-}" ]; do
    [ -n "${line:-}" ] || continue
    # Path is before the first tab (checksum is optional).
    rel="${line%%$'\t'*}"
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
    --write-pristine)
      MODE=write-pristine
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
      say "Uninstall complete. User-modified managed files were left in place;"
      say "copies (if any) are under $BACKUP_ROOT"
    fi
    ;;
  list-backups)
    list_backups
    ;;
  restore)
    restore_backup "$RESTORE_STAMP"
    ;;
  write-pristine)
    write_pristine_file
    ;;
esac
