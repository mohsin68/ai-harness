# Claude Code adapter: map shared content into ~/.claude/ paths.
# Docs: https://code.claude.com/docs/en/memory
#       https://code.claude.com/docs/en/skills
#       https://code.claude.com/docs/en/sub-agents
#
# Expects: SRC, HOME, put_managed, and adapters/common.sh already sourced.

claude_install_rules() {
  put_managed "$SRC/AGENTS.md" "$HOME/.claude/CLAUDE.md" 'AGENTS.md'
}

claude_install_skill() {
  local skill="$1" name
  validate_skill_meta "$skill" || return 1
  name="$(basename "$skill")"
  # Shared skills only use name + description today; Claude-only fields
  # (allowed-tools, hooks, …) would be reported here if introduced.
  put_managed "$skill" "$HOME/.claude/skills/$name" "skills/$name"
}

claude_install_agent() {
  local agent="$1" name key tools dest tmp val rewrite=0
  validate_agent_meta "$agent" || return 1
  name="$(frontmatter_field "$agent" name)"

  # Report keys we will not copy into the Claude agent file.
  for key in $(frontmatter_keys "$agent"); do
    case "$key" in
      name|description|tools|model|disallowedTools|permissionMode|skills|hooks|mcpServers|maxTurns|effort|isolation|background|omitClaudeMd|color|memory|initialPrompt|autoCompactWindow)
        ;;
      readonly)
        report_unsupported claude "agent frontmatter '$key'" \
          "Claude Code uses a tools allowlist, not readonly (see sub-agents docs). Dropped from installed file."
        rewrite=1
        ;;
      *)
        report_unsupported claude "agent frontmatter '$key'" \
          "not in Claude Code subagent frontmatter reference; dropped from installed file."
        rewrite=1
        ;;
    esac
  done

  dest="$HOME/.claude/agents/$name.md"
  if [ "$rewrite" -eq 0 ]; then
    put_managed "$agent" "$dest" "agents/$name.md"
    return 0
  fi

  tools="$(frontmatter_field "$agent" tools)"
  tmp="$(mktemp "${TMPDIR:-/tmp}/ai-harness-claude-agent.XXXXXX")"
  {
    printf '%s\n' '---'
    printf 'name: %s\n' "$name"
    printf 'description: %s\n' "$(frontmatter_field "$agent" description)"
    if [ -n "$tools" ]; then
      printf 'tools: %s\n' "$tools"
    fi
    for key in model disallowedTools permissionMode maxTurns effort isolation background omitClaudeMd color memory; do
      val="$(frontmatter_field "$agent" "$key")"
      if [ -n "$val" ]; then
        printf '%s: %s\n' "$key" "$val"
      fi
    done
    printf '%s\n' '---'
    markdown_body "$agent"
  } >"$tmp"

  put_managed "$tmp" "$dest" "agents/$name.md"
  rm -f "$tmp"
}

claude_install_all() {
  local skill agent
  claude_install_rules
  for skill in "$SRC"/skills/*; do
    [ -d "$skill" ] || continue
    case "$(basename "$skill")" in .* ) continue ;; esac
    claude_install_skill "$skill"
  done
  for agent in "$SRC"/agents/*.md; do
    [ -f "$agent" ] || continue
    claude_install_agent "$agent"
  done
}
