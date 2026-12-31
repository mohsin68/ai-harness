# Project docs

Opt-in structure for durable project knowledge. Keep each file short. Prefer updating
over appending. Do not dump session notes into long-lived files.

## What goes where

| File | Holds | Does not hold |
|---|---|---|
| `AGENTS.md` | Instructions: commands, where code goes, rules tools don't enforce | Product facts, long decision history, session state |
| `docs/ai/CONTEXT.md` | Facts: product, stack, reuse paths, domain words, traps | Standing orders, full ADRs, ephemeral handoffs |
| `docs/ai/decisions/*.md` | Durable choices: why we picked something that isn't obvious from the code | Day-to-day task notes, reversible experiments |
| `docs/ai/HANDOFF.md` (optional) | Short-lived notes for the next agent or tool switch | Standing project rules; see the handoff workflow for fields |

One idea lives in one place. Link if another file needs it.

## Decision records

Create one only when a choice is hard to reverse or easy to rediscover wrongly. Copy
`templates/DECISION.md` from this harness to
`docs/ai/decisions/YYYY-MM-DD-short-slug.md`. Skip trivial or already-obvious choices.

## Keep knowledge fresh

- Update `AGENTS.md` / `CONTEXT.md` when the project changes; show a diff, don't rewrite blindly.
- Mark guesses with `(?)`. Drop or fix them once confirmed.
- When a decision is superseded, keep the file, set **Status** to `superseded`, and point at the replacement. Do not delete history.
- Retire traps and conventions that no longer apply; delete the line rather than commenting it out forever.
- If `HANDOFF.md` is finished or stale, clear or remove it so the next session does not trust it.

## Git tracking and `--private`

`init-project.sh` never overwrites an existing file. Without `--private`, created files
are normal repo files: commit them if you want shared context.

With `--private` (company or private data):

- New files from init are listed in `.git/info/exclude` (local only, not committed).
- That includes `AGENTS.md`, `docs/ai/CONTEXT.md`, `scripts/ai-check.sh`, `CLAUDE.md` when
  created, plus paths for later local notes: `docs/ai/HANDOFF.md` and `docs/ai/decisions/`.
- Decision records you add later under `docs/ai/decisions/` stay untracked for that clone.
- Exclude is local. It does not remove files already committed, and it does not apply to
  other clones unless they also init with `--private`.
