#!/usr/bin/env bash
# A short list of community skills. It asks before installing: read each skill first.
# Update later with: npx skills update
set -euo pipefail
agents=(-a claude-code -a codex -a cursor)

add() { # add <repo> <skill>...
  local repo="$1"; shift
  local args=()
  for s in "$@"; do args+=(--skill "$s"); done
  npx skills@latest add "$repo" "${args[@]}" "${agents[@]}" -g
}

add mattpocock/skills setup-matt-pocock-skills grill-with-docs grilling domain-modeling tdd diagnosing-bugs handoff
add vercel-labs/agent-skills vercel-react-best-practices vercel-composition-patterns web-design-guidelines
add vuejs-ai/skills vue-best-practices
