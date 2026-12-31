# Evaluation suite

Small, tool-independent, **manual-first** comparison of baseline agent runs vs
harness-enabled runs on a few representative frontend tasks.

Observable outcomes only: check results, review findings matched, and whether the
task completed. No claim of statistical significance from these samples.

## Contents

| Path | Purpose |
|---|---|
| [PROCEDURE.md](PROCEDURE.md) | Repeatable manual process (baseline vs harness) |
| [RUN-RECORD.md](RUN-RECORD.md) | Per-run record format (model, tool, version, harness revision, …) |
| [tasks/](tasks/) | Reproducible tasks with synthetic fixtures and expected outcomes |
| [results/](results/) | Where filled run records go (empty until someone runs an eval) |
| [verify-fixtures.sh](verify-fixtures.sh) | Proves each seeded bug fails its check and each reference fix passes |

## Tasks

1. **01-filter-bug** — fix a case-insensitive search filter (ship / diagnose)
2. **02-submit-guard** — fix form submit validation edge cases (ship-feature)
3. **03-review-diff** — review a planted diff and report findings (review-pr)

Fixtures are synthetic only. No private or company code.

## Quick verify (no agent run)

From the repo root:

```bash
bash eval/verify-fixtures.sh
```

Requires bash and Node. Does not run any model; it only checks fixture integrity.
