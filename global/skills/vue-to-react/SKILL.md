---
name: vue-to-react
description: Explain or review React code for a developer who thinks in Vue. Use when learning a React pattern or checking React code for Vue habits.
---

- Explain the React behaviour first (what re-renders and why), then the nearest Vue idea
  and where that comparison breaks.
- Flag these habits: mutating state, effects used as `computed` or `watch`, derived data
  stored in state, missing or unstable `key`, hooks called conditionally, stale closures.
- Use examples from this repo when possible.
- When I'm learning, ask me to predict the behaviour before you answer, and give hints
  before code. When I'm on a deadline and say so, just give the fix and one line of why.
