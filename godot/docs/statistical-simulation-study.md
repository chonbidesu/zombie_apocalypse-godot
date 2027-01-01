# Statistical simulation feasibility study

1 January 2027 · [Proposed design and milestones](statistical-simulation-plan.md) · [B11 four-way comparison](npc-behaviour-comparison.md) · [Uninstrumented benchmarks](world-simulation-baseline.md#b11-measurements)

[Stage prompts](statistical-simulation-prompts.md) · [Implementation progress](statistical-simulation-progress.md)

**What we measured.** The current HYBRID implementation, three ways of forecasting B11 district changes and two isolated probability calculations. No new city simulator has run. The three experiments answer different questions. Timing the probability calculations cannot establish a city speedup, and better one-day forecasts cannot establish long-term balance.

## Where the time goes

[Profile harness](../tests/npc_statistical_profile.gd) · [Eight raw replays](../reports/npc-statistical-profile.jsonl)

On the B11 host (i5-13400F, Windows, Godot 4.7.2 .NET Debug), replay the two 4,000-NPC Malton openings for a day and the two day-30 saves for 120 minutes per HYBRID policy. Each replay matched the B11 start and end censuses, RNG state, total actions, planner calls, route queries and strategic rounds and actions. The harness also checked the late source save hashes. These are instrumented **elapsed seconds**, one serial pass in one process. Use B11 for process CPU. The observations below include timer and counting overhead.

| Window | Policy | Seed | Total s | All collective s | Far block resolution s | Invited subset s | Far execution s | Far / all routes |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Opening | ORIGINAL | 4815 | 8.42 | 8.04 | 7.17 | 0 | 1.68 | 24,496 / 25,022 |
| Opening | ORIGINAL | 23 | 8.35 | 7.93 | 7.15 | 0 | 1.71 | 25,317 / 25,810 |
| Opening | REVISED | 4815 | 27.31 | 26.70 | 24.15 | 10.50 | 4.56 | 86,353 / 89,711 |
| Opening | REVISED | 23 | 27.04 | 26.37 | 23.94 | 10.42 | 4.55 | 86,907 / 90,185 |
| Late | ORIGINAL | 4815 | 0.80 | 0.74 | 0.65 | 0 | 0.15 | 1,383 / 1,462 |
| Late | ORIGINAL | 10973 | 0.80 | 0.75 | 0.68 | 0 | 0.16 | 1,439 / 1,446 |
| Late | REVISED | 4815 | 2.33 | 2.26 | 2.01 | 0.51 | 0.29 | 1,611 / 1,700 |
| Late | REVISED | 10973 | 2.35 | 2.30 | 1.99 | 0.52 | 0.33 | 2,204 / 2,360 |

The times overlap. Collective includes the two offscreen levels, sessions and world event coordination. Far resolution includes all strategic calls to [resolve_block](../scripts/collective_actions.gd), even when no one acts. Invited time covers calls with a nonempty invitation set. Execution covers [Simulation.execute](../scripts/simulation.gd) while strategic resolution is active. The last two can overlap each other. Route counts measure requests, including cache hits.

**Opening REVISED** spent 88.5% of elapsed time in far resolution, 38.5% in its invited subset and 16.7% in execution, pooling timers. This leaves about 3.13 s per day outside far resolution. Even a zero-cost drop-in replacement would still have that work if everything else stayed identical. The difference between resolution and execution includes pools, routing, eligibility, retries, planning and observer overhead. No breakdown here isolates one of them. The two late runs spent 85.5% in far resolution and 13.4% in execution.

Across the two REVISED opening days there were 257,013 strategic resolution calls, 84,207 distinct site × two-hour windows touched and 35,738 actor × two-hour windows with commands. Windows are aligned to the benchmark start for counting. There were 279,153 strategic commands, including 98,298 human searches, 42,304 human moves, 50,117 human entries and exits and 54,895 attacks. Combining consecutive equal command names per actor leaves 116,173 runs, ignoring changing targets and conditions. This optimistic calculation alone would still leave extensive work. The two late samples shift toward zombie movement and pounding, 7,843 of 14,526 commands. Purchases count in the engine action total and are separate from commands.

## What a suburb forecast can tell us

[Study code](../tools/study_npc_statistics.py) · [Per-seed results](../reports/npc-statistical-forecasts.csv) · [Daily source](../reports/npc-behaviour-b11-campaigns.jsonl.gz)

Use only B11 stationary Private runs. Fit on seeds 4815 and 23 in Malton and 4815 and 307 on random maps. Evaluate on 10973 and 84239, never included in the frequency tables. B11 already exposed their results. This is a retrospective check. There are 32 test runs and 23,440 district-days across the four configurations. Neighbouring districts, successive days and different treatments of the same seed are correlated.

Estimate the joint distribution of next-day changes in standing humans, standing hunters and held safehouses. Always condition on mode, behaviour, map preset and forecast day group (1–3, 4–7, 8–14, 15–30 or 31–60). Compare this age baseline with adding either yesterday's suburb colour or the three counts separately binned as 0, 1–4, 5–12 or 13+. Give each finer table 12 observations' weight from its age baseline. No tuning on the test cases. These are offline predictors using actual yesterday states. None of this information is passed to NPCs.

Score decrease, steady and increase using the sum of squared probability errors over those three categories, averaged across outcomes and district-days. Lower is better, from zero to two. Also compute the exact probability mass of **impossible changes** if an entire joint change were applied to today's district. Count only negative stocks or more held safehouses than standing humans. This is a lower bound. It ignores unavailable staff, impossible trips and unbalanced migration.

| B11 configuration | Age score | Colour score | Local counts score | Impossible mass, age / colour / counts |
| --- | ---: | ---: | ---: | ---: |
| LEGACY / ORIGINAL | .59034 | .58365 | .56935 | 10.69% / 9.70% / 5.99% |
| HYBRID / ORIGINAL | .51683 | .50850 | .48952 | 17.80% / 15.75% / 10.09% |
| LEGACY / REVISED | .59694 | .59298 | .57703 | 10.31% / 9.53% / 5.25% |
| HYBRID / REVISED | .60079 | .59201 | .56416 | 18.52% / 15.44% / 8.92% |

Local counts improved the mean score against both simpler alternatives in all 32 runs. The pooled score improved from .56928 with colour to .55002 with counts. Hunter changes in HYBRID / REVISED Malton were a counterexample for one outcome, .55312 with colour and .55431 with counts. Local counts still put 7.56% of total probability on impossible changes, rising to 13.60% on HYBRID / REVISED random maps. **Use local context to estimate demand. Generate changes only from feasible work.** Better prediction of B11 would also reproduce some of its failures. A district losing humans could reflect emigration, death or both.

## Can a single draw replace many rolls?

[Godot experiment](../tests/npc_statistical_trials.gd) · [All 36 histograms and timings](../reports/npc-statistical-trials.jsonl)

For an uninterrupted sequence of at most n eligible attempts at fixed probability p, let r be the required successes. Sample one number from a precomputed distribution. A result below r is the number of successes when the budget ran out. A result of r or above is the attempt on which the target was reached. This distinction prevents spending unused AP after a breach. The Godot experiment builds the table by advancing probability mass. The independent Python check uses the closed forms below.

- With k < r successes at exhaustion, the probability is `choose(n,k) p^k (1-p)^(n-k)`.
- For first reaching r on attempt t, the probability is `choose(t-1,r-1) p^r (1-p)^(t-r)`.

Use the current lab search profile for the first **any-item** find in eight attempts, and the current unarmed outdoor attack profile for the first breach within 24 attempts. Each structural success removes one strength point. Base hit chance is 25% and trained is 50%, each followed by the 50% structural roll. The trials assume the budget and uninterrupted opportunity already exist. They produce no items, experience, damage or actor mutations in a game.

| Condition | Exact success | Explicit rolls | One draw | Median loop / table µs | Ratio |
| --- | ---: | ---: | ---: | ---: | ---: |
| Unlit lab | 83.223% | 83.152% | 83.137% | 11,739 / 3,253 | 3.61× |
| Powered lab | 92.778% | 92.759% | 92.789% | 9,930 / 3,279 | 3.03× |
| Base hunter, strength 4 | 35.244% | 35.184% | 35.078% | 51,529 / 3,246 | 15.87× |
| Base hunter, strength 7 | 2.388% | 2.361% | 2.400% | 55,762 / 3,154 | 17.68× |
| Trained hunter, strength 4 | 88.498% | 88.479% | 88.421% | 47,179 / 3,455 | 13.13× |
| Trained hunter, strength 7 | 39.259% | 39.096% | 39.099% | 68,107 / 3,770 | 18.07× |

Three repetitions per method, 50,000 draws each. Method order alternated. The rates pool repetitions. Times are medians per 50,000 trials, including histogram updates, excluding table construction and any world work. Maximum total variation from the reference over all individual histograms was .0101. Sequences are seeded, shared across scenarios and distinct across methods. Equivalent probabilities allow different individual histories. Most jobs have changing eligibility. Their speed depends on how often the table can be reused, how cheaply interruptions can be handled and how often a smaller job must restart.

## Reproduce

Use the [B11 environment and campaign instructions](npc-behaviour-baseline.md#b11-measurements) from repository root. The first command regenerates forecasts and checks the archived trial histograms and profile totals without Godot. The second reruns both Godot probes including late samples when the B11 saves exist. Omit `--batch $batch` for fresh openings and isolated trials only. This writes a separate opening file. Runs with Godot replace the corresponding measurement files.

```powershell
python -B godot/tools/study_npc_statistics.py
python -B godot/tools/study_npc_statistics.py --engine $engine --batch $batch
```

The original local batch was `b11_full`. Another checkout must regenerate the day-30 saves to repeat late timings. All analysis and new probes live outside production scripts.
