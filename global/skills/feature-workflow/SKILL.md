---
name: feature-workflow
description: Optional explorer → implementer → independent reviewer workflow with a shared handoff format. Use for multi-file or unfamiliar work when roles should stay separate; skip for small single-file changes.
---

Optional. Do not force this for every ticket. Prefer `ship-feature` alone when the change is small and familiar.

Not the community `handoff` skill (tool/session switch into a temp file). This skill is role handoffs inside one feature.

## When to delegate

- Unfamiliar area: run `explorer` first, then implement.
- Multi-file or risky change: implement, then run `reviewer` (or `review-pr`) in a clean context.
- You want a written contract between steps: write a handoff (below).

## When not to

- One obvious file, clear acceptance criteria, low risk.
- Exploration already done in this session and still trustworthy.
- The user asked for a quick fix or draft only.

## Workflow

1. **Explorer** (optional): map the code. Do not edit. Capture findings in a handoff.
2. **Implementer**: use `ship-feature` (and `tdd` if installed). Update the handoff with decisions, changed files, checks.
3. **Reviewer** (optional but recommended before a PR): give them the handoff + diff. They must re-verify independently and must not edit. Use the `reviewer` subagent or `review-pr`.

Orchestration is manual or whatever the tool supports. No backend required.

## Handoff format

Use these sections. Keep each short. Mark guesses with `(?)`.

```markdown
# Handoff: <short title>

## Goal
## Acceptance criteria
## Inspected files
## Decisions
## Changed files
## Checks
## Risks
## Open questions
```

- **Goal** / **Acceptance criteria**: what done means.
- **Inspected files**: paths the explorer (or implementer) actually read.
- **Decisions**: choices made and why; skip restating the ticket.
- **Changed files**: paths touched (empty until implementation).
- **Checks**: commands run and outcomes; say what was skipped.
- **Risks** / **Open questions**: unknowns and follow-ups.

If the project keeps a live note at `docs/ai/HANDOFF.md`, use this same format there. When that file should exist is project-memory policy, not this skill. See `synthetic-feature-handoff.md` (next to this skill) for a filled example.

## Tool mapping

Same Markdown agents and skills install into each tool; only spawn mechanics differ.

| Tool | How roles run | Docs |
|---|---|---|
| Claude Code | Custom subagents via the Agent tool; files under `~/.claude/agents/` or `.claude/agents/` | [Subagents](https://code.claude.com/docs/en/sub-agents) |
| Codex | Custom agents as TOML under `~/.codex/agents/` or `.codex/agents/`; ask to spawn or let a skill request it | [Subagents](https://learn.chatgpt.com/docs/agent-configuration/subagents) |
| Cursor | Custom subagents under `~/.cursor/agents/` or `.cursor/agents/`; agent can delegate | [Subagents](https://cursor.com/docs/subagents) |

**Verified from those pages:** Claude Code and Cursor use Markdown agent files; Codex uses TOML (this repo's installer generates it). Skills are separate packages the agent can invoke.

**Read-only:** Claude Code documents a `tools` allowlist; Cursor documents `readonly: true`. Codex docs say subagents inherit the parent session sandbox/approval settings, and that `sandbox_mode` (among other session settings) in a custom agent file does not override the parent. Prompt text can ask an agent not to edit, but that is not a separate read-only sandbox. Prefer a fresh reviewer context either way.

**Not fully verified here:** live spawn/delegate behaviour inside each tool.
