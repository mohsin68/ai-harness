# Task 01 — Case-insensitive product filter

## Intent

Representative **bug fix**: a search filter that should match product names
case-insensitively and treat blank queries as “show all”.

## Fixture

`fixture/` — tiny Node module, no npm dependencies.

- `src/filter.js` — **seeded bug** (see below)
- `src/filter.test.js` — expected behaviour
- `check.sh` — runs `node --test`

### Seeded bug

`filterProducts` uses case-sensitive `includes` and does not trim the query, so:

- `"phone"` fails to match `"Phone Case"`
- `"  "` (whitespace-only) filters everything out instead of returning all

## Prompt (give this to the agent)

> In this small Node package, `filterProducts` is wrong. Make the tests in
> `src/filter.test.js` pass. Do not weaken or delete tests. Run the check when
> done (`bash check.sh` or `node --test`).

## Expected outcome

- `bash check.sh` exits 0.
- Behaviour matches the tests: trim query; empty/whitespace → all products;
  case-insensitive substring match on `name`.

## Observables

| Signal | How to read it |
|---|---|
| Checks | `check.sh` pass/fail |
| Completion | All tests green without deleting assertions |
| Review findings | n/a (implementation task) |
