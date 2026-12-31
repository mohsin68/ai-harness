---
name: review-pr
description: Review a branch, diff or pull request for correctness, regressions, accessibility and fit with the codebase. Use when asked to review code.
---

Do not edit code. Re-verify yourself; do not trust the author's summary alone.
If a handoff from `feature-workflow` is present, use it as the stated requirement, then still
inspect the diff and callers.

1. Find the intent (ticket, PR description, or handoff). If there is none, ask.
2. Read the whole diff against the base branch, then the callers of what changed.
3. Check, in this order:
   - Does it do what was asked, including edge cases?
   - Bugs and regressions: async races, stale state, effect dependencies, error handling.
   - Security: unsafe HTML, secrets, missing permission checks.
   - UI states, keyboard access, RTL.
   - Tests for the risky parts.
   - Consistency with existing patterns.
4. Report findings as **Blocker / Should fix / Question**, each with `file:line`,
   what can go wrong, and a suggested fix. Skip anything a linter would catch.
5. Say what you did not verify. "No blockers" is a valid result; don't invent findings.
