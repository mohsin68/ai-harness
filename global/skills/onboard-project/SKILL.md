---
name: onboard-project
description: Record a project's stack, structure, utils, components, TypeScript and lint rules in AGENTS.md and docs/ai/CONTEXT.md, or plan these for a new project. Use when starting work in a repo, setting up a new app, or when the project docs are out of date.
---

First decide: is there real application code yet?

## Discover existing docs

Before writing anything, find what the repo already has and reuse it. Do not copy the same
fact into a second file.

Look for (read when present):

- `AGENTS.md`, `CLAUDE.md`, `.cursorrules`, `.cursor/rules/`, `CODEX.md`
- `docs/ai/CONTEXT.md`, `docs/ai/HANDOFF.md`, `docs/ai/decisions/`
- README, CONTRIBUTING, architecture or ADR folders (`docs/`, `adr/`, `decisions/`)
- package.json scripts and lint/tsconfig that already state conventions

If content already lives in one of those places, update it in place or link to it. Prefer
the harness locations (`AGENTS.md`, `docs/ai/CONTEXT.md`, `docs/ai/decisions/`) only when
the repo has no better home yet. Read `PROJECT-DOCS.md` in this skill folder for what
belongs where, freshness rules, and `--private` / git tracking.

## Existing project

Do not change code or config.

1. Read package.json, lockfile, tsconfig, lint and format config, CI files, README and the source tree.
2. Read a few representative features to see how code is actually written.
3. Record in `AGENTS.md` (instructions, short):
   - commands: install, dev, build, test one file
   - where new code goes (components, hooks or composables, utils, types, tests)
   - rules that tools don't enforce
4. Record in `docs/ai/CONTEXT.md` (facts):
   - what the product does
   - frameworks and key packages
   - shared components and utils to reuse, with paths
   - the TypeScript and lint settings that change how code is written
   - traps and legacy patterns not to copy
   - short pointers to durable decisions (or `docs/ai/decisions/`), not full ADRs
5. Only add a decision record when a durable choice is missing from the code and from
   existing docs. Copy `DECISION.md` from this skill folder to
   `docs/ai/decisions/YYYY-MM-DD-short-slug.md`. Skip if an ADR or README already covers it.
6. Mark guesses with (?). List what you could not work out and ask me.

## New project

1. Ask what the app does, React or Vue, and any constraints.
2. Propose packages, folder structure, strict TypeScript, ESLint, Prettier and tests.
3. Wait for my OK before creating anything.
4. Set up the tools with `typecheck`, `lint` and `test` scripts, and run them.
5. Record the decisions as above. Use a decision record only for hard-to-reverse choices.

## Always

- Keep each file under about one page. Don't list every file or repeat config.
- Update existing content instead of replacing it, and show me the diff.
- Never read `.env` files or copy secrets into the docs.
- Do not invent handoff fields; if `docs/ai/HANDOFF.md` exists, leave its format alone
  unless a dedicated handoff skill says otherwise.
