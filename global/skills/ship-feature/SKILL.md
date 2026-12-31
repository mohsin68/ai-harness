---
name: ship-feature
description: Implement a feature or ticket end to end, from understanding it to a verified, PR-ready diff. Use when asked to build or implement something.
---

1. Read `AGENTS.md`, `docs/ai/CONTEXT.md` if present, and the closest existing feature.
2. Restate the goal and acceptance criteria. Ask about anything that changes the design.
3. Propose a plan: files to touch, data flow, states, risks. Wait for approval.
4. Build in small vertical slices. Add a test for logic that can break.
5. Run `bash scripts/ai-check.sh` if it exists, otherwise the project's typecheck, lint and tests.
6. For UI, check it in the browser if you can. If you can't, list what I must check by hand.
7. Finish with: what changed, evidence it works, what is risky, what was left out.

For unfamiliar or multi-file work, the optional `feature-workflow` skill covers explorer →
implement → independent reviewer and the handoff format. Stay on this skill alone for small,
familiar changes.
