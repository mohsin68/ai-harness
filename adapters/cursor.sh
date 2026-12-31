# Cursor adapter: map shared content into ~/.cursor/ paths.
# Docs: https://cursor.com/docs/rules
#       https://cursor.com/docs/skills
#       https://cursor.com/docs/subagents
#
# Expects: SRC, HOME, put_managed, and adapters/common.sh already sourced.

cursor_install_rules() {
  local tmp
  # Account-synced User Rules (Customize → Rules) cannot be written from disk.
  report_unsupported cursor "account-synced User Rules" \
    "Customize → Rules is account-synced and has no install path. Paste global/AGENTS.md there for sync across machines, or rely on the machine-local rule file below."

  # Machine-local user rules: ~/.cursor/rules/*.mdc (alwaysApply).
  tmp="$(mktemp "${TMPDIR:-/tmp}/ai-harness-cursor-rule.XXXXXX")"
  {
    printf '%s\n' '---'
    printf '%s\n' 'description: ai-harness global working agreements'
    printf '%s\n' 'alwaysApply: true'
    printf '%s\n' '---'
    printf '\n'
    cat "$SRC/AGENTS.md"
  } >"$tmp"
  put_managed "$tmp" "$HOME/.cursor/rules/ai-harness.mdc" 'rules/ai-harness.mdc'
  rm -f "$tmp"
}

cursor_install_skill() {
  local skill="$1" name key
  validate_skill_meta "$skill" || return 1
  name="$(basename "$skill")"
  for key in $(frontmatter_keys "$skill/SKILL.md"); do
    case "$key" in
      name|description|paths|disable-model-invocation|icon|color|metadata)
        ;;
      allowed-tools|disallowed-tools|hooks|model|effort|context|agent|background|shell|compatibility|license)
        report_unsupported cursor "skill frontmatter '$key'" \
          "Claude/Codex-oriented field; Cursor skill frontmatter does not document it. Left in SKILL.md as plain ignored metadata risk — prefer shared name/description only."
        ;;
      *)
        ;;
    esac
  done
  # Cursor discovers user skills at ~/.cursor/skills/ and also ~/.agents/skills/.
  # Install the Cursor-native path here; Codex owns ~/.agents/skills/.
  put_managed "$skill" "$HOME/.cursor/skills/$name" "skills/$name"
}

cursor_install_agent() {
  local agent="$1" name key tools readonly_val dest tmp val
  validate_agent_meta "$agent" || return 1
  name="$(frontmatter_field "$agent" name)"
  tools="$(frontmatter_field "$agent" tools)"
  readonly_val="$(frontmatter_field "$agent" readonly)"

  for key in $(frontmatter_keys "$agent"); do
    case "$key" in
      name|description|model|readonly|is_background)
        ;;
      tools)
        report_unsupported cursor "agent frontmatter 'tools'" \
          "Cursor subagents use readonly / model, not a Claude-style tools list. Mapped to readonly when the list is read-only."
        ;;
      *)
        report_unsupported cursor "agent frontmatter '$key'" \
          "not in Cursor subagent frontmatter reference; dropped from installed file."
        ;;
    esac
  done

  if [ -z "$readonly_val" ] && [ -n "$tools" ] && tools_look_readonly "$tools"; then
    readonly_val="true"
  fi

  dest="$HOME/.cursor/agents/$name.md"
  tmp="$(mktemp "${TMPDIR:-/tmp}/ai-harness-cursor-agent.XXXXXX")"
  {
    printf '%s\n' '---'
    printf 'name: %s\n' "$name"
    printf 'description: %s\n' "$(frontmatter_field "$agent" description)"
    val="$(frontmatter_field "$agent" model)"
    if [ -n "$val" ]; then
      printf 'model: %s\n' "$val"
    fi
    if [ -n "$readonly_val" ]; then
      printf 'readonly: %s\n' "$readonly_val"
    fi
    val="$(frontmatter_field "$agent" is_background)"
    if [ -n "$val" ]; then
      printf 'is_background: %s\n' "$val"
    fi
    printf '%s\n' '---'
    markdown_body "$agent"
  } >"$tmp"

  put_managed "$tmp" "$dest" "agents/$name.cursor.md"
  rm -f "$tmp"
}

cursor_install_all() {
  local skill agent
  cursor_install_rules
  for skill in "$SRC"/skills/*; do
    [ -d "$skill" ] || continue
    case "$(basename "$skill")" in .* ) continue ;; esac
    cursor_install_skill "$skill"
  done
  for agent in "$SRC"/agents/*.md; do
    [ -f "$agent" ] || continue
    cursor_install_agent "$agent"
  done
}
