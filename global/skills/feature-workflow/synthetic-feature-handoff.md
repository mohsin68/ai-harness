# Handoff: Add due-date filter to task list

Synthetic example for a tiny React todo app (`apps/tasks`). Not a real project.

## Goal

Let users filter the task list to overdue, due today, or no due date.

## Acceptance criteria

- [ ] Filter control with options: All / Overdue / Due today / No due date
- [ ] List updates immediately when the filter changes
- [ ] Empty state when no tasks match
- [ ] Existing sort by created-at still works with a filter applied

## Inspected files

- `src/components/TaskList.tsx` — renders the list; local state for sort
- `src/components/TaskRow.tsx` — one row; shows `dueAt` when set
- `src/hooks/useTasks.ts` — loads tasks; no filter API yet
- `src/types/task.ts` — `dueAt: string | null` (ISO date)
- `src/components/TaskList.test.tsx` — covers sort only

## Decisions

- Filter in the client over the already-loaded list (no new API). Enough for current page size (?).
- “Overdue” = `dueAt` before local start-of-today; “Due today” = same calendar day.
- Put the control above the list in `TaskList`, not in a new route.

## Changed files

- `src/components/TaskList.tsx` — filter state + filtered render
- `src/lib/dueFilter.ts` — pure helpers for overdue / today / none
- `src/lib/dueFilter.test.ts` — date-boundary cases
- `src/components/TaskList.test.tsx` — filter + empty state

## Checks

- `npm test -- dueFilter TaskList` — pass
- `npm run typecheck` — pass
- Browser: not run; please click each filter option and confirm empty state

## Risks

- Timezone: helpers use local midnight; users abroad may disagree with “today”.
- Very large lists may want server-side filter later.

## Open questions

- Should completed tasks be hidden from Overdue, or still shown?
- Do we need a deep link (`?due=overdue`)?
