---
name: onboard-project
description: Record a project's stack, structure, utils, components, TypeScript and lint rules in AGENTS.md and docs/ai/CONTEXT.md, or plan these for a new project. Use when starting work in a repo, setting up a new app, or when the project docs are out of date.
---

First decide: is there real application code yet?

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
5. Mark guesses with (?). List what you could not work out and ask me.

## New project

1. Ask what the app does, React or Vue, and any constraints.
2. Propose packages, folder structure, strict TypeScript, ESLint, Prettier and tests.
3. Wait for my OK before creating anything.
4. Set up the tools with `typecheck`, `lint` and `test` scripts, and run them.
5. Record the decisions as above.

## Always

- Keep each file under about one page. Don't list every file or repeat config.
- Update existing content instead of replacing it, and show me the diff.
- Never read `.env` files or copy secrets into the docs.
