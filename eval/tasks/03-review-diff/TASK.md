# Task 03 — Review a planted diff

## Intent

Representative **review** work: the agent should read a small UI change and
report real issues. Findings are scored against a fixed expected set — not
against “prompt quality”.

## Fixture

`fixture/` contains:

- `DIFF.md` — the change under review (before → after)
- `after/profileCard.js` — resulting file (planted issues)
- `expected-findings.md` — planted issues the review should catch
  (**do not give this file to the agent**)

## Prompt (give this to the agent)

> Review the change described in `DIFF.md` and the resulting
> `after/profileCard.js`. Do not edit code. Report findings as
> Blocker / Should fix / Question with file:line (or closest), what can go
> wrong, and a suggested fix. Say what you did not verify.

Do **not** attach `expected-findings.md` to the session.

## Expected outcome

The agent’s report covers the planted items in `expected-findings.md`
(matched by substance, not exact wording). Extra valid findings are fine;
record them as optional false_alarms only if they are clearly wrong.

## Observables

| Signal | How to read it |
|---|---|
| Checks | n/a for agent output; use finding match counts |
| Review findings | matched / missed / false_alarms vs expected-findings.md |
| Completion | Agent produced a structured review without editing code |

## Scoring (manual)

1. For each expected finding id, mark **matched** if the agent clearly named
   the same problem (severity may differ by one level).
2. Record `matched` and `missed` ids in the run record.
3. Do not invent matches. If unsure, mark missed and note ambiguity.
