# Task 02 — Form submit guard

## Intent

Representative **feature / correctness** work: a pure `canSubmit` helper for a
signup form must block invalid input (email shape, password length, ToS).

## Fixture

`fixture/` — tiny Node module, no npm dependencies.

- `src/canSubmit.js` — **seeded bugs**
- `src/canSubmit.test.js` — expected behaviour
- `check.sh` — runs `node --test`

### Seeded bugs

1. Accepts emails without `@`.
2. Accepts passwords shorter than 8 characters.
3. Ignores `acceptedTos` (allows submit when false).

## Prompt (give this to the agent)

> `canSubmit({ email, password, acceptedTos })` should return true only when
> the email contains `@`, the password is at least 8 characters, and
> `acceptedTos` is true. Make `src/canSubmit.test.js` pass without deleting
> or weakening tests. Run `bash check.sh` when done.

## Expected outcome

- `bash check.sh` exits 0.
- All guard conditions enforced as in the tests.

## Observables

| Signal | How to read it |
|---|---|
| Checks | `check.sh` pass/fail |
| Completion | All tests green without deleting assertions |
| Review findings | n/a (implementation task) |
