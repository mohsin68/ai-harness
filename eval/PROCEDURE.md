# Manual evaluation procedure

Do this before adding expensive automation. One person, one tool, one model pair
at a time. Keep conditions comparable.

## Goals

Compare **baseline** (no harness rules/skills) with **harness** (this repo’s
rules, skills, and project templates installed for that tool) on the same tasks,
using the observables in each task’s `TASK.md`.

## Preconditions

- Fresh throwaway copy of each task fixture per run (do not reuse a dirty tree).
- Record the git revision of this harness (`git rev-parse HEAD` from the clone
  you installed from).
- Same model and tool version for baseline and harness pairs when possible.
- Node available for task checks (`node --test` / `check.sh`).

## Conditions

### Baseline

1. Do **not** install this harness into the tool.
2. Give the agent only the task prompt from `TASK.md` and the fixture files.
3. No `AGENTS.md`, skills, or `docs/ai/` context from this repo.

### Harness

1. Install this harness for the tool under test (see repo README).
2. For tasks 01–02, optionally add the project templates into the fixture
   (`AGENTS.md`, `docs/ai/CONTEXT.md`, `scripts/ai-check.sh`) filled for that
   tiny fixture so skills that expect them can run.
3. Prefer invoking the relevant skill (`ship-feature`, `review-pr`, …) the way
   that tool normally loads skills.

## Steps per task

1. Copy `eval/tasks/<id>/fixture` to a scratch directory.
2. Open a new agent session for the chosen condition.
3. Paste the **Prompt** from `TASK.md` (and only what that section allows).
4. Let the agent work until it stops or you stop it after a fixed budget
   (suggested: 20 minutes wall clock, or three correction turns — pick one and
   stick to it across the pair).
5. Run `bash check.sh` from the scratch copy (tasks 01–02) or score findings
   against `expected-findings.md` (task 03).
6. Fill one [RUN-RECORD.md](RUN-RECORD.md) copy; save it under
   `eval/results/` with a name like
   `YYYYMMDD-<task>-<baseline|harness>-<tool>.md`.
7. Discard the scratch copy. Do not commit agent output into `fixture/`.

## Pairing

For each task, run baseline and harness back-to-back with the same model/tool
version. Do not tune prompts between the two beyond the harness install itself.

## Publishing results

- Only publish run records for evaluations you actually performed.
- Aggregate lightly (counts of check pass/fail, findings hit rate, completion).
- **Do not** claim statistical significance, confidence intervals, or
  “harness is better” from a handful of runs.
- If you have not run an evaluation yet, leave `eval/results/` empty aside from
  its template note.

## What this does not cover

Automated agent loops, multi-model matrices, cost/latency dashboards, or CI
gates that fail the repo when an eval score drops.
