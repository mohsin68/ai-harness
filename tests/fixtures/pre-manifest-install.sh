#!/usr/bin/env bash
# Fixture: pre-manifest installer as shipped on main (0b93953).
# Used by tests/install-test.sh for upgrade coverage without needing git or a
# local main branch. Keep this file identical to that historical install.sh
# aside from this comment block.
# Copies the global rules, skills and subagents into Claude Code, Codex and Cursor.
set -euo pipefail
src="$(cd "$(dirname "$0")" && pwd)/global"
backup="$HOME/.ai-harness-backup/$(date +%Y%m%d-%H%M%S)-$$"

put() { # put <source> <destination>: back up what differs, then copy
  if [ -e "$2" ]; then
    diff -rq "$1" "$2" >/dev/null 2>&1 && return 0
    mkdir -p "$backup$(dirname "$2")"
    mv "$2" "$backup$2"
  fi
  mkdir -p "$(dirname "$2")"
  cp -R "$1" "$2"
  echo "installed $2"
}

put "$src/AGENTS.md" "$HOME/.claude/CLAUDE.md"
put "$src/AGENTS.md" "$HOME/.codex/AGENTS.md"

for skill in "$src"/skills/*; do
  name="$(basename "$skill")"
  put "$skill" "$HOME/.claude/skills/$name"   # Claude Code
  put "$skill" "$HOME/.agents/skills/$name"   # Codex, Cursor
done

for agent in "$src"/agents/*.md; do
  name="$(basename "$agent" .md)"
  put "$agent" "$HOME/.claude/agents/$name.md"
  put "$agent" "$HOME/.cursor/agents/$name.md"
  # Codex wants TOML: build it from the same Markdown file
  tmp="$(mktemp)"
  {
    echo "name = \"$name\""
    echo "description = \"$(sed -n 's/^description: //p' "$agent")\""
    echo 'sandbox_mode = "read-only"'
    echo "developer_instructions = '''"
    awk '/^---$/ { n++; next } n >= 2' "$agent"
    echo "'''"
  } > "$tmp"
  put "$tmp" "$HOME/.codex/agents/$name.toml"
  rm -f "$tmp"
done

if [ -d "$backup" ]; then echo "Old files saved in $backup"; fi
echo "Done. Last step: paste global/AGENTS.md into Cursor's User Rules."
