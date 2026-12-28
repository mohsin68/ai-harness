#!/usr/bin/env bash
# Usage: bash init-project.sh <repo-path> [--private]
# Never overwrites a file. --private keeps the new files out of git (for company repos).
set -euo pipefail
tpl="$(cd "$(dirname "$0")" && pwd)/templates"
repo="${1:?Usage: bash init-project.sh <repo-path> [--private]}"
private="${2:-}"
if [ -n "$private" ] && [ "$private" != "--private" ]; then echo "Unknown option: $private"; exit 1; fi
cd "$repo"
git rev-parse --git-dir >/dev/null
cd "$(git rev-parse --show-toplevel)"
exclude="$(git rev-parse --git-path info/exclude)"
mkdir -p "$(dirname "$exclude")"

add() { # add <template> <destination>
  if [ -e "$2" ]; then echo "kept existing $2"; return 0; fi
  mkdir -p "$(dirname "$2")"
  cp "$tpl/$1" "$2"
  echo "created $2"
  if [ "$private" = "--private" ]; then echo "/$2" >> "$exclude"; fi
}

had_claude=no
[ -e CLAUDE.md ] && had_claude=yes
add AGENTS.md AGENTS.md
add CONTEXT.md docs/ai/CONTEXT.md
add ai-check.sh scripts/ai-check.sh
if [ "$had_claude" = no ]; then
  printf '@AGENTS.md\n' > CLAUDE.md
  echo "created CLAUDE.md"
  if [ "$private" = "--private" ]; then echo "/CLAUDE.md" >> "$exclude"; fi
else
  grep -q "@AGENTS.md" CLAUDE.md || echo "kept existing CLAUDE.md: add a line with @AGENTS.md to it if you want both"
fi
if [ "$private" = "--private" ]; then echo "/docs/ai/HANDOFF.md" >> "$exclude"; fi

hook="$(git rev-parse --git-path hooks/pre-push)"
if [ -n "$(git config core.hooksPath || true)" ] || [ -e "$hook" ]; then
  echo "This repo already manages git hooks: none added. Run scripts/ai-check.sh yourself."
else
  mkdir -p "$(dirname "$hook")"
  printf '#!/bin/sh\nexec bash scripts/ai-check.sh\n' > "$hook"
  chmod +x "$hook"
  echo "added pre-push hook (skip once with: git push --no-verify)"
fi
