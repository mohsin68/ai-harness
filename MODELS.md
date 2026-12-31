# Which model (last verified 2026-12-31)

Advisory only. Choose by task characteristics, not brand. Examples are snapshots
across providers; use whatever your tool offers at that tier.

## Tiers

| Tier | Task characteristics | Examples |
|---|---|---|
| Fast | Latency-sensitive, high-volume, well-scoped work: search, renames, boilerplate, small edits | Composer 2.5, Claude Haiku 5.5 |
| Standard | Everyday feature work: implement, tests, normal bugs, learning a codebase | Claude Sonnet 5.6, GPT-6.2 Sol |
| Deep | Hard reasoning: architecture, stubborn bugs, risky reviews, multi-step design | Claude Opus 5.6, GPT-6.3 Astra |

## Escalate or switch

- Start one tier lower than you expect; move up when quality stalls.
- Escalate after repeated wrong fixes, shallow root-cause analysis, or the same failed approach looping.
- Switch to a different model (same or higher tier) when the writer keeps missing conventions, inventing APIs, or failing the same review twice.
- After two failed corrections, start a fresh session with a clearer prompt and a higher tier.
- For important reviews, use a different model from the one that wrote the code.

## Cost and latency

Faster tiers usually respond sooner and cost less; deeper tiers trade latency and
spend for harder reasoning. Prefer the cheapest tier that gets a correct answer.
Rates change — check your tool’s current pricing; this file does not hardcode prices.

## Keeping examples fresh

Last verified: **2026-12-31** (every example above checked against the provider’s
current official docs). Sources:

- Composer 2.5 — [cursor.com/composer](https://cursor.com/composer)
- Claude Haiku 5.5, Sonnet 5.6, Opus 5.6 — [platform.claude.com/docs/en/models/overview](https://platform.claude.com/docs/en/models/overview)
- GPT-6.2 Sol, GPT-6.3 Astra — [developers.openai.com/api/docs/models](https://developers.openai.com/api/docs/models)

When an example vanishes from the provider’s current model list, or a change cannot
verify it against official docs, remove or replace it in the same PR. Re-check names
whenever you touch this file. Update the last-verified date only for names you
actually checked; mark any unverified name explicitly.

- One paid tool is enough to use this harness.
- Put company code only into tools your company approved.
