# React for a Vue developer

## The one big difference
Vue tracks dependencies and updates what changed. React **re-runs your whole component function**
on each update. Most Vue habits that break in React come from this.

| Vue | React | Watch out |
|---|---|---|
| `ref`, `reactive` | `useState`, `useReducer` | Never mutate. Create a new object or array. |
| `computed` | plain variable during render | No state, no effect. `useMemo` only if costly (React Compiler may handle it). |
| `watch`, `watchEffect` | usually an event handler; `useEffect` to sync with outside systems | The most common Vue-dev mistake. |
| `onMounted` / `onUnmounted` | `useEffect` + cleanup | Runs twice in dev under Strict Mode. |
| composables | custom hooks | Call at top level only, never in `if` or loops. |
| `v-if`, `v-for` | `&&`, ternary, `.map()` | Stable `key`; `0 && <X/>` renders "0". |
| `v-model` | `value` + `onChange` | |
| slots | `children`, element props | |
| `emit` | callback props | |
| `provide` / `inject` | Context | Every consumer re-renders when the value changes. |
| Pinia | depends on the team (Zustand, Redux...) | Server data often goes in TanStack Query. |

## First week
- **Before day 1:** build one small CRUD screen by hand (no AI writing code): list, form, filter, fetch.
- **Day 1:** find out: Next.js or Vite SPA? router, data fetching, state, styling, tests.
- **Days 1-2:** ask an agent to map the repo and fill `docs/ai/CONTEXT.md`. Verify it yourself.
- **Days 2-3:** ship one small ticket. Predict each re-render before you run it.
- **Days 4-5:** review teammates' PRs with `review-pr`; ask "why" about patterns you don't know.

Tell your lead you are strong in Vue and newer to production React. It buys you good review.

Read: react.dev, especially "You Might Not Need an Effect" and "Thinking in React".
