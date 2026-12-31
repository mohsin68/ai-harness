# Shared helpers for tool adapters. Sourced by adapters/*.sh and install.sh.
# Compatible with macOS bash 3.2 (no mapfile, no associative arrays required).

# report_unsupported <tool> <capability> <detail>
report_unsupported() {
  printf 'unsupported[%s] %s — %s\n' "$1" "$2" "$3"
}

# frontmatter_field <file> <key>
# Prints the first YAML frontmatter value for key (plain "key: value" lines).
# Strips a single layer of matching quotes. Empty if missing.
frontmatter_field() {
  local file="$1" key="$2" line val
  line="$(awk -v key="$key" '
    BEGIN { in_fm = 0 }
    /^---[[:space:]]*$/ {
      if (in_fm == 0) { in_fm = 1; next }
      exit
    }
    in_fm == 1 && $0 ~ ("^" key ":[[:space:]]*") {
      sub("^[^:]+:[[:space:]]*", "")
      print
      exit
    }
  ' "$file")"
  val="$line"
  case "$val" in
    \"*\") val="${val#\"}"; val="${val%\"}" ;;
    \'*\') val="${val#\'}"; val="${val%\'}" ;;
  esac
  printf '%s\n' "$val"
}

# frontmatter_keys <file>
# Prints frontmatter keys (one per line), excluding the --- markers.
frontmatter_keys() {
  awk '
    BEGIN { in_fm = 0 }
    /^---[[:space:]]*$/ {
      if (in_fm == 0) { in_fm = 1; next }
      exit
    }
    in_fm == 1 && /^[A-Za-z0-9_-]+:/ {
      sub(/:.*/, "")
      print
    }
  ' "$1"
}

# markdown_body <file>
# Prints content after the closing frontmatter --- (or the whole file if none).
markdown_body() {
  awk '
    BEGIN { n = 0 }
    /^---[[:space:]]*$/ {
      n++
      if (n == 2) { want = 1; next }
      next
    }
    n >= 2 { print }
    n == 0 { print }
  ' "$1"
}

# validate_agent_meta <file>
# Ensures name + description exist and name looks like a tool id.
# Prints errors to stderr; returns non-zero on failure.
validate_agent_meta() {
  local file="$1" name desc
  name="$(frontmatter_field "$file" name)"
  desc="$(frontmatter_field "$file" description)"
  if [ -z "$name" ]; then
    printf 'error: agent %s missing frontmatter name\n' "$file" >&2
    return 1
  fi
  if [ -z "$desc" ]; then
    printf 'error: agent %s missing frontmatter description\n' "$file" >&2
    return 1
  fi
  case "$name" in
    *[!a-z0-9-]* | "" | -* | *- )
      printf 'error: agent name %s must be lowercase letters, digits, hyphens\n' "$name" >&2
      return 1
      ;;
  esac
  return 0
}

# validate_skill_meta <skill-dir>
validate_skill_meta() {
  local dir="$1" file name desc base
  file="$dir/SKILL.md"
  base="$(basename "$dir")"
  if [ ! -f "$file" ]; then
    printf 'error: missing %s\n' "$file" >&2
    return 1
  fi
  name="$(frontmatter_field "$file" name)"
  desc="$(frontmatter_field "$file" description)"
  if [ -z "$name" ]; then
    printf 'error: skill %s missing frontmatter name\n' "$file" >&2
    return 1
  fi
  if [ -z "$desc" ]; then
    printf 'error: skill %s missing frontmatter description\n' "$file" >&2
    return 1
  fi
  if [ "$name" != "$base" ]; then
    printf 'error: skill name %s must match directory %s\n' "$name" "$base" >&2
    return 1
  fi
  return 0
}

# tools_look_readonly <tools-value>
# True when the tools list has no write/edit/notebook tools (Claude-style list).
tools_look_readonly() {
  local tools="$1" t
  tools="$(printf '%s' "$tools" | tr '[:upper:]' '[:lower:]' | tr ',' ' ')"
  for t in $tools; do
    case "$t" in
      edit|write|notebookedit|notebook) return 1 ;;
    esac
  done
  return 0
}

# toml_escape_basic <string>
# Escape a value for a TOML basic string ("...").
toml_escape_basic() {
  # bash 3.2: escape backslash first, then double quotes.
  local s="$1"
  s="$(printf '%s' "$s" | sed 's/\\/\\\\/g; s/"/\\"/g')"
  printf '%s' "$s"
}

# pick_toml_multiline_delim <body-file>
# Chooses """ or ''' for a TOML multiline string that can hold the body.
# Fails if the body contains both delimiters.
pick_toml_multiline_delim() {
  local body_file="$1" has_dq=0 has_sq=0
  if grep -F '"""' "$body_file" >/dev/null 2>&1; then
    has_dq=1
  fi
  if grep -F "'''" "$body_file" >/dev/null 2>&1; then
    has_sq=1
  fi
  if [ "$has_dq" -eq 1 ] && [ "$has_sq" -eq 1 ]; then
    printf 'error: agent body contains both """ and '"'''"' — cannot embed in TOML multiline string\n' >&2
    return 1
  fi
  if [ "$has_dq" -eq 1 ]; then
    printf "%s\n" "'''"
  else
    printf '%s\n' '"""'
  fi
}
