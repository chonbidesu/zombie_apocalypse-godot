# Statistical simulation progress

[Agent instructions](../../AGENTS.md) · [Fresh-chat prompts](statistical-simulation-prompts.md) · [Plan and decision gates](statistical-simulation-plan.md) · [Feasibility study](statistical-simulation-study.md)

**Next stage — S0.** The four-way reference and feasibility experiments are complete. The game still uses LEGACY with ORIGINAL by default. The statistical resolver has yet to be implemented.

| Stage | Status | Evidence to hand to the following chat |
| --- | --- | --- |
| [S0 · Reference and cost](statistical-simulation-prompts.md#s0) | Ready to start | Reproducible controls, cost and opportunity traces, evaluation protocol and seed allocation |
| [S1 · Ownership and time](statistical-simulation-prompts.md#s1) | Pending S0 | Shadow scheduler, ownership and save schema, exact handoff and continuation checks |
| [S2 · One district encounter](statistical-simulation-prompts.md#s2) | Pending S1 | Matched rescue and siege outcomes, distribution checks and integrated scaling costs |
| [S3 · Distant city](statistical-simulation-prompts.md#s3) | Pending S2 | Opt-in city implementation, coverage, performance and correctness by level |
| [S4 · Autonomy and player influence](statistical-simulation-prompts.md#s4) | Pending S3 | Frozen candidate, development comparisons, intervention replays and outstanding risks |
| [S5 · Independent comparison](statistical-simulation-prompts.md#s5) | Pending S4 | Six configurations, validation evidence, limitations and a recommendation |

## Starting evidence

1 January 2027 · [B11 at `3023dce`](npc-behaviour-comparison.md) supplies four controls, [matched campaign records](../reports/npc-behaviour-b11-campaigns.jsonl.gz) and [timing cases](world-simulation-baseline.md#b11-measurements). Keep the original benchmark files reproducible. [Eight profiles](../reports/npc-statistical-profile.jsonl) put 88.5% of HYBRID / REVISED opening elapsed time inside distant block resolution. The [36 isolated trials](../reports/npc-statistical-trials.jsonl) cover first finds and breaches. [District forecasts](../reports/npc-statistical-forecasts.csv) expose impossible changes from drawing unconstrained population deltas. Whole-city costs and balance under a statistical resolver remain unknown.

**Seeds.** B11 used 23, 307, 4815, 10973 and 84239. Use them for development or regression. S0 must check the other archived studies for previous use and reserve the new validation set. No S0 validation seeds have been selected yet. Link the protocol and record when each set is opened. If a validation result informs tuning, mark that set as observed and reserve a fresh one for the next independent claim.

**Known limitations.** Track the transient exhausted-rest scheduling difference on load, the v3 name changes and the absence of genuine v1/v2 saves in the [B11 continuity results](npc-behaviour-comparison.md#integrity-and-compatibility). The original local `b11_full` save directory is outside Git. Use the [B11 reproduction instructions](npc-behaviour-baseline.md#b11-measurements) when equivalent saves are needed on another checkout.

## Handoff after a stage

Update the current stage and status table above. Append one dated entry per stage or material retry. Retain earlier results. Record the following so another chat can resume without relying on chat history.

- Scope, implementation files, active settings, fallback, migration and changes to the proposed design.
- Exact commands, environment, code revision or working-tree changes, test totals and failed checks.
- Seeds by purpose, configuration, input saves, completed horizons, incomplete runs and links to raw results. Identify the last verified checkpoint for long runs.
- Paired measurements, uncertainty, outliers and integrity checks. Distinguish isolated timings, instrumented elapsed time and end-to-end process CPU.
- Decision on each relevant criterion, remaining risks and the next justified step. If a stage is incomplete, record how to resume it. Keep prerequisites visible when a result is inconclusive.
