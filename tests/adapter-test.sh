#!/usr/bin/env bash
# Adapter smoke tests for Claude Code, Codex, and Cursor packaging.
# Uses a temporary HOME. Does not launch the real tools.
# Run with: bash tests/adapter-test.sh
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
work="$(mktemp -d "${TMPDIR:-/tmp}/ai-harness-adapter-test.XXXXXX")"
trap 'rm -rf "$work"' EXIT

export HOME="$work/home"
mkdir -p "$HOME"
unset AI_HARNESS_STATE_DIR AI_HARNESS_BACKUP_ROOT BACKUP_STAMP

install_sh="$root/install.sh"
fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }
pass() { printf 'ok: %s\n' "$*"; }

assert_file() { [ -f "$1" ] || fail "expected file $1"; }
assert_dir() { [ -d "$1" ] || fail "expected dir $1"; }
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

# --- fixtures: agent with quotes, backslashes, and a """ in the body ----------
fix="$work/fixtures"
mkdir -p "$fix/agents" "$fix/skills/quote-skill"
cat >"$fix/agents/quote-agent.md" <<'EOF'
---
name: quote-agent
description: Says "hello" and uses a \backslash in the blurb
tools: Read, Grep, Glob
readonly: true
---
Stay read-only.

Example TOML fence in the body:

```
name = "demo"
developer_instructions = """
nested triple double quotes appear here
"""
```

End of agent.
EOF

cat >"$fix/skills/quote-skill/SKILL.md" <<'EOF'
---
name: quote-skill
description: Skill with "quotes" and a \backslash
---
Do the thing carefully.
EOF

# Point SRC at a combined tree: real global + fixtures overlaid via copy.
src="$work/src"
mkdir -p "$src/skills" "$src/agents"
cp "$root/global/AGENTS.md" "$src/AGENTS.md"
# Copy one real skill + fixtures so install still finds ship-feature paths in other tests.
cp -R "$root/global/skills/ship-feature" "$src/skills/ship-feature"
cp -R "$fix/skills/quote-skill" "$src/skills/quote-skill"
cp "$fix/agents/quote-agent.md" "$src/agents/quote-agent.md"
cp "$root/global/agents/explorer.md" "$src/agents/explorer.md"
cp "$root/global/agents/reviewer.md" "$src/agents/reviewer.md"

# Run install against the fixture tree by temporarily swapping ROOT/global via
# a wrapper that sets SRC through a tiny shim install. Easiest: invoke adapters
# with the real install after replacing global — use a copy of the repo root.
harness="$work/harness"
mkdir -p "$harness"
# Minimal harness tree for this test.
cp "$root/install.sh" "$harness/install.sh"
cp -R "$root/adapters" "$harness/adapters"
cp -R "$src" "$harness/global"

out="$(bash "$harness/install.sh")"

# --- Claude smoke ------------------------------------------------------------
assert_file "$HOME/.claude/CLAUDE.md"
assert_dir "$HOME/.claude/skills/quote-skill"
assert_file "$HOME/.claude/agents/quote-agent.md"
assert_contains "$(cat "$HOME/.claude/agents/quote-agent.md")" "tools: Read, Grep, Glob"
assert_not_contains "$(cat "$HOME/.claude/agents/quote-agent.md")" "readonly:"
assert_contains "$out" "unsupported[claude] agent frontmatter 'readonly'"
pass 'claude adapter smoke'

# --- Codex smoke -------------------------------------------------------------
assert_file "$HOME/.codex/AGENTS.md"
assert_dir "$HOME/.agents/skills/quote-skill"
toml="$HOME/.codex/agents/quote-agent.toml"
assert_file "$toml"
assert_not_contains "$(cat "$toml")" "sandbox_mode"
assert_contains "$(cat "$toml")" 'name = "quote-agent"'
# Escaped quotes and backslash in description.
assert_contains "$(cat "$toml")" 'description = "Says \"hello\" and uses a \\backslash in the blurb"'
# Body used ''' because it contains """
assert_contains "$(cat "$toml")" "developer_instructions = '''"
assert_contains "$(cat "$toml")" "nested triple double quotes appear here"
assert_contains "$out" "unsupported[codex] agent frontmatter 'tools'"
assert_contains "$out" "unsupported[codex] agent frontmatter 'readonly'"
pass 'codex adapter smoke'

# --- Cursor smoke ------------------------------------------------------------
assert_file "$HOME/.cursor/rules/ai-harness.mdc"
assert_contains "$(cat "$HOME/.cursor/rules/ai-harness.mdc")" "alwaysApply: true"
assert_dir "$HOME/.cursor/skills/quote-skill"
cagent="$HOME/.cursor/agents/quote-agent.md"
assert_file "$cagent"
assert_contains "$(cat "$cagent")" "readonly: true"
assert_not_contains "$(cat "$cagent")" "tools:"
assert_contains "$out" "unsupported[cursor] agent frontmatter 'tools'"
assert_contains "$out" "unsupported[cursor] account-synced User Rules"
pass 'cursor adapter smoke'

# --- Codex validation: body with both ''' and """ must fail ------------------
bad="$work/bad-agent.md"
cat >"$bad" <<'EOF'
---
name: bad-agent
description: Cannot encode
---
Has both """ and ''' delimiters in one body: """ x ''' 
EOF
# shellcheck source=../adapters/common.sh
. "$root/adapters/common.sh"
# shellcheck source=../adapters/codex.sh
. "$root/adapters/codex.sh"
# put_managed is required by adapters but unused here; stub for sourcing.
put_managed() { :; }
SRC="$root/global"
if write_codex_agent_toml "$bad" "$work/bad.toml" 2>"$work/bad.err"; then
  fail 'expected write_codex_agent_toml to reject mixed delimiters'
fi
assert_contains "$(cat "$work/bad.err")" 'both'
pass 'codex rejects mixed multiline delimiters'

# --- Missing metadata fails --------------------------------------------------
missing="$work/missing.md"
printf '%s\n' '---' 'name: only-name' '---' 'body' >"$missing"
if validate_agent_meta "$missing" 2>/dev/null; then
  fail 'expected missing description to fail'
fi
pass 'agent metadata validation'

# --- Docs present ------------------------------------------------------------
assert_file "$root/adapters/TOOLS.md"
grep -q 'code.claude.com/docs' "$root/adapters/TOOLS.md" || fail 'TOOLS.md missing Claude docs link'
grep -q 'learn.chatgpt.com/docs' "$root/adapters/TOOLS.md" || fail 'TOOLS.md missing Codex docs link'
grep -q 'cursor.com/docs' "$root/adapters/TOOLS.md" || fail 'TOOLS.md missing Cursor docs link'
pass 'TOOLS.md links'

printf 'adapter tests passed\n'
printf 'note: generated-file checks only; Claude Code / Codex / Cursor were not launched\n'
