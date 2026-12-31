# Tool adapters: supported features and limits

Shared engineering content lives under `global/` (rules, skills, agents).
Each adapter in this directory maps that content into one tool’s formats and
paths. `install.sh` calls the adapters; `put_managed()` remains the only writer
into tool directories.

**Tests of generated files do not prove a tool loads them.** This harness has
not been verified inside Claude Code, Codex, or Cursor in this environment.
Smoke tests only check paths, packaging, validation, and unsupported-capability
reporting.

## Claude Code

Official docs:

- Rules / memory: https://code.claude.com/docs/en/memory
- Skills: https://code.claude.com/docs/en/skills
- Subagents: https://code.claude.com/docs/en/sub-agents

| Capability | Install path | Support |
|---|---|---|
| Global rules | `~/.claude/CLAUDE.md` | Supported (plain Markdown from `global/AGENTS.md`) |
| Skills | `~/.claude/skills/<name>/SKILL.md` | Supported (`name`, `description`; optional Claude-only frontmatter kept if present) |
| Subagents | `~/.claude/agents/<name>.md` | Supported (`name`, `description`, `tools`, plus other Claude frontmatter keys when set) |

Limits:

- `readonly` on shared agents is **not** a Claude field; the adapter drops it and reports `unsupported[claude]`. Use a `tools` allowlist instead.
- Unknown agent frontmatter keys are dropped and reported.
- Skill directory name must match frontmatter `name`.

## Codex

Official docs:

- AGENTS.md: https://learn.chatgpt.com/docs/agent-configuration/agents-md
- Skills: https://learn.chatgpt.com/docs/build-skills
- Subagents: https://learn.chatgpt.com/docs/agent-configuration/subagents

| Capability | Install path | Support |
|---|---|---|
| Global rules | `~/.codex/AGENTS.md` | Supported |
| Skills | `~/.agents/skills/<name>/SKILL.md` | Supported (user-scope skills path from Codex docs) |
| Custom agents | `~/.codex/agents/<name>.toml` | Supported via generated TOML |

Limits:

- Custom agent TOML **requires** `name`, `description`, and `developer_instructions`. Generation validates these and escapes quotes/backslashes in basic strings.
- Multiline `developer_instructions` uses `"""` or `'''` so the Markdown body can contain the other delimiter. Bodies that contain **both** delimiters fail validation.
- `sandbox_mode` in a custom agent file **does not** override the parent (Codex docs). The adapter never writes it; read-only intent stays in the Markdown instructions.
- Shared `tools` / `readonly` frontmatter is **not** mapped into TOML feature keys; it is reported as unsupported.
- A custom agent named `explorer` overrides Codex’s built-in explorer (documented precedence).

## Cursor

Official docs:

- Rules: https://cursor.com/docs/rules
- Skills: https://cursor.com/docs/skills
- Subagents: https://cursor.com/docs/subagents

| Capability | Install path | Support |
|---|---|---|
| Machine-local user rules | `~/.cursor/rules/ai-harness.mdc` (`alwaysApply: true`) | Supported |
| Account-synced User Rules | Customize → Rules (UI) | **Not installable from disk** — reported; paste `global/AGENTS.md` for cross-machine sync |
| Skills | `~/.cursor/skills/<name>/SKILL.md` | Supported |
| Subagents | `~/.cursor/agents/<name>.md` | Supported (`name`, `description`, `model`, `readonly`, `is_background`) |

Limits:

- Claude-style agent `tools:` lists are not Cursor frontmatter. The adapter reports them and, when the list is read-only (no Edit/Write/NotebookEdit), sets `readonly: true`.
- Cursor also discovers `~/.agents/skills/` (Codex’s path). Installing both Codex and Cursor adapters can surface the same skill twice in Cursor; that is a discovery overlap, not a second copy of harness logic.
- Cloud Agents skill sync (when enabled) covers `~/.cursor/skills/`, not `~/.agents/skills/`.
- User Rules in Customize → Rules do not apply to Inline Edit (Cmd/Ctrl+K), per Cursor docs.

## Pristine fingerprints

`install.sh` records a sha256 per managed path and ships known fingerprints in
`global/pristine.sha256`. When packaging changes (for example Codex TOML no
longer writing `sandbox_mode`, or Cursor agents gaining `readonly`), older
untouched copies must keep a listed fingerprint under the same key so they
**update** instead of being treated as user edits. `bash install.sh --write-pristine`
regenerates current hashes and **keeps** prior ones (legacy Codex TOML and raw
Markdown Cursor agents included).

## Adapter smoke tests

Run:

```bash
bash tests/adapter-test.sh
```

Each supported tool has packaging assertions (paths, Codex TOML validation,
unsupported reporting). They do **not** launch Claude Code, Codex, or Cursor.
