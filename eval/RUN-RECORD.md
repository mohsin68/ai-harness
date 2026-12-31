# Run record

Copy this file for every evaluation attempt. One run = one task × one condition.

```markdown
# Run: <short label>

## Identity
- date_utc:
- evaluator:
- task_id:          # 01-filter-bug | 02-submit-guard | 03-review-diff
- condition:        # baseline | harness

## Tooling
- tool:             # e.g. cursor | claude-code | codex | other
- tool_version:
- model:
- harness_revision: # git sha of ai-harness used, or "n/a" for baseline
- notes_on_setup:   # how harness was (or was not) installed

## Budget
- wall_clock_minutes:
- correction_turns: # how many times you steered after the first prompt
- stopped_reason:   # agent done | budget | abandoned

## Checks (tasks 01–02)
- command:          # e.g. bash check.sh
- result:           # pass | fail | not_run
- summary:          # paste or paraphrase the check output; no fabrication

## Review findings (task 03)
- expected_total:
- matched:
- missed:           # ids from expected-findings.md
- false_alarms:     # agent findings that were not in the planted set (optional)
- notes:

## Task completion
- status:           # complete | partial | failed
- evidence:         # what you observed (diff summary, check result, finding list)
- remaining:        # what still fails acceptance in TASK.md

## Honesty
- fabricated: no
- significance_claim: none
```

Field meanings:

| Field | Captures (issue #6) |
|---|---|
| model / tool / tool_version / harness_revision | Recording of environment per run |
| checks.result / summary | Test / check completion |
| review findings | Review findings |
| task completion | Whether the task finished to its expected outcome |
