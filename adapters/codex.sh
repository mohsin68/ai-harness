# Codex adapter: map shared content into ~/.codex/ and ~/.agents/skills/.
# Docs: https://learn.chatgpt.com/docs/agent-configuration/agents-md
#       https://learn.chatgpt.com/docs/build-skills
#       https://learn.chatgpt.com/docs/agent-configuration/subagents
#
# Expects: SRC, HOME, put_managed, and adapters/common.sh already sourced.

# write_codex_agent_toml <markdown-agent> <output-toml>
# Validates metadata and escapes TOML string values. Fails on unsafe bodies.
write_codex_agent_toml() {
  local agent="$1" out="$2" name desc body_file delim
  validate_agent_meta "$agent" || return 1
  name="$(frontmatter_field "$agent" name)"
  desc="$(frontmatter_field "$agent" description)"

  body_file="$(mktemp "${TMPDIR:-/tmp}/ai-harness-codex-body.XXXXXX")"
  markdown_body "$agent" >"$body_file"
  if [ ! -s "$body_file" ]; then
    printf 'error: agent %s has empty body (developer_instructions required)\n' "$agent" >&2
    rm -f "$body_file"
    return 1
  fi

  delim="$(pick_toml_multiline_delim "$body_file")" || {
    rm -f "$body_file"
    return 1
  }

  {
    printf 'name = "%s"\n' "$(toml_escape_basic "$name")"
    printf 'description = "%s"\n' "$(toml_escape_basic "$desc")"
    printf 'developer_instructions = %s\n' "$delim"
    cat "$body_file"
    # Ensure the closing delimiter is on its own line.
    printf '%s\n' "$delim"
  } >"$out"
  rm -f "$body_file"
}

codex_report_agent_unsupported() {
  local agent="$1" key tools readonly_val
  for key in $(frontmatter_keys "$agent"); do
    case "$key" in
      name|description)
        ;;
      tools)
        report_unsupported codex "agent frontmatter 'tools'" \
          "Codex custom agents have no tools allowlist; instructions carry the intent. See subagents docs."
        ;;
      readonly)
        report_unsupported codex "agent frontmatter 'readonly'" \
          "Codex custom agent files inherit the parent sandbox; sandbox_mode in the file is ignored. See subagents docs."
        ;;
      model|model_reasoning_effort|model_reasoning_summary|model_verbosity)
        ;;
      *)
        report_unsupported codex "agent frontmatter '$key'" \
          "not mapped into Codex custom agent TOML; dropped."
        ;;
    esac
  done
  tools="$(frontmatter_field "$agent" tools)"
  readonly_val="$(frontmatter_field "$agent" readonly)"
  if [ -n "$tools" ] && tools_look_readonly "$tools"; then
    : # intent is read-only via tools list; already reported above
  fi
  if [ "$readonly_val" = "true" ]; then
    : # already reported
  fi
}

codex_install_rules() {
  put_managed "$SRC/AGENTS.md" "$HOME/.codex/AGENTS.md" 'AGENTS.md'
}

codex_install_skill() {
  local skill="$1" name
  validate_skill_meta "$skill" || return 1
  name="$(basename "$skill")"
  put_managed "$skill" "$HOME/.agents/skills/$name" "skills/$name"
}

codex_install_agent() {
  local agent="$1" name tmp
  codex_report_agent_unsupported "$agent"
  name="$(frontmatter_field "$agent" name)"
  tmp="$(mktemp "${TMPDIR:-/tmp}/ai-harness-codex.XXXXXX")"
  if ! write_codex_agent_toml "$agent" "$tmp"; then
    rm -f "$tmp"
    return 1
  fi
  # Never emit sandbox_mode: Codex docs say it does not override the parent.
  if grep -q '^sandbox_mode' "$tmp"; then
    printf 'error: refusing to install Codex agent with sandbox_mode\n' >&2
    rm -f "$tmp"
    return 1
  fi
  put_managed "$tmp" "$HOME/.codex/agents/$name.toml" "agents/$name.codex.toml"
  rm -f "$tmp"
}

codex_install_all() {
  local skill agent
  codex_install_rules
  for skill in "$SRC"/skills/*; do
    [ -d "$skill" ] || continue
    case "$(basename "$skill")" in .* ) continue ;; esac
    codex_install_skill "$skill"
  done
  for agent in "$SRC"/agents/*.md; do
    [ -f "$agent" ] || continue
    codex_install_agent "$agent"
  done
}
