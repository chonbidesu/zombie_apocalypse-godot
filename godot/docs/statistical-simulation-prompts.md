# Statistical simulation prompts for fresh chats

Open the repository in a new chat and paste the block under the stage you want. Start with [S0](#s0). Each prompt points back to its full instructions here. Check [progress](statistical-simulation-progress.md) before moving on. If work was interrupted, use the same stage prompt to resume from the last verified result.

[S0 · Reference](#s0) · [S1 · Ownership](#s1) · [S2 · Encounter](#s2) · [S3 · City](#s3) · [S4 · Balance](#s4) · [S5 · Validation](#s5)

## Instructions shared by all six stages

Follow [AGENTS.md](../../AGENTS.md), the [plan](statistical-simulation-plan.md), the [feasibility study](statistical-simulation-study.md) and the latest [handoff](statistical-simulation-progress.md). Check what exists in the current tree. Carry out the selected stage, run its tests and matched measurements, preserve raw results and update the handoff and six project documents. Report unmet criteria and any remaining uncertainty. Stop after the requested stage. These prompts give no authority to change defaults, remove fallbacks, commit, push, merge or release.

The four [B11 controls](npc-behaviour-comparison.md) are LEGACY and existing HYBRID, each with ORIGINAL and REVISED. The two candidates are HYBRID with the statistical resolver, each with one of those same policies. A control must never silently select a candidate. Keep all measurements outside player knowledge and game decisions.

## S0

### Reference and cost

```text
Implement S0 only. Follow AGENTS.md and godot/docs/statistical-simulation-prompts.md#s0. Reproduce B11, measure distant work and register the evaluation protocol and unseen seeds. Keep gameplay unchanged.
```

- Start from the [B11 reproduction procedure](npc-behaviour-baseline.md#b11-measurements). Verify the archived evidence and rerun matched controls with and without new observers. Compare actions, RNG, census, routes, planner work, ownership and applicable save fingerprints. Use separate result paths. Keep the original evidence intact.
- Extend the [existing profile](../tests/npc_statistical_profile.gd), [campaign observer](../tests/npc_behaviour_comparison.gd) and [Stage 10 benchmark](../tools/world_simulation_baseline.ps1) where useful. Attribute costs to scheduling, sessions, eligibility, routing, movement and resolution without summing nested timers. Record eligible opportunities, rejections, trips, idle time, contacts, service gaps and outcomes by compartment and level. Separate quiet and busy mature cities. Keep timed runs isolated from diagnostic workloads.
- Record natural player-absent runs using [B9 isolation](../tests/npc_strategic_study.gd) with ordinary release rules and no collapse cutoff. Include matched stationary and moving survivor and zombie profiles. Preserve the generated map, load settings and actual level coverage for each comparison.
- Write a reproducible protocol covering supported configurations, development cases, at least 12 unused validation seeds per primary setting, any matched control subset, primary outcomes, horizons, intervention comparisons, cost budgets, uncertainty and stopping criteria. Define an operating service chain, a held recovery and complete conversion before observing candidate outcomes. Leave the validation seeds unused for S5.

**Finish with** comparable controls, a cost breakdown, a documented protocol and raw evidence. Explain any observer-induced divergence. Defer resolver implementation to S1.

## S1

### Ownership, time and continuity

```text
Implement S1 only. Follow AGENTS.md and godot/docs/statistical-simulation-prompts.md#s1. Build the opt-in shadow scheduler and prove deterministic ownership, interruptions, handoffs, save/load and fallback.
```

- Use S0's controls. Inspect [simulation levels](../scripts/simulation_levels.gd), [the population registry](../scripts/population_registry.gd), [sessions](../scripts/npc_utility/ap_session.gd), [events](../scripts/world_event_manager.gd) and [the clock and persistence code](../scripts/simulation.gd). Exercise the new path on an isolated copy first. Keep one writer per city.
- Add independent resolver selection, sparse deadlines, one job claim per real participant, quiet time and a paid boundary crossing. Preserve readiness, AP anchors, midnight ordering, event membership and random stream positions. Settle only elapsed work before observation or interruption. Avoid double dispatch from overlapping levels, sessions or events.
- Prove equivalent continuation across time chunking, repeated boundary crossings, same-step changes, complex activation, sleep/wake and mid-job saves. Validate pending work before loading, migrate older saves explicitly if needed and test switching back to current HYBRID or LEGACY. Reuse [B11 replay checks](../tests/npc_comparison_replay.gd) and [historical validation](../tests/world_simulation_validation_test.gd).

**Finish with** reconciled IDs, positions, ownership, items, AP, effects and deadlines, including invalid-save tests. Document known historical discrepancies separately. Leave probabilistic encounter mechanics to S2.

## S2

### One district encounter

```text
Implement S2 only. Follow AGENTS.md and godot/docs/statistical-simulation-prompts.md#s2. Build one coupled rescue and siege scenario. Compare detailed, collective and statistical outcomes, interruptions and costs at 1, 10 and 100 actors.
```

- Use the S1 scheduler and a reproducible fixture with a real lab, refuge, revive marker and neighbouring hunters. Compare identical initial opportunities under detailed AI, current collective resolution and the statistical path. Use the same costs, legal knowledge, skill restrictions, loot tables and ordinary AP recovery.
- Connect searches, inventory, travel, treatment, standing, withdrawal, construction, pounding and entry. Allocate compatible participants without replacement. Stop at the first consequential change. Commit costs and rewards to the right IDs. Test an arrival or player intervention partway through a job and a reload at the same point.
- Use the [isolated trials](../tests/npc_statistical_trials.gd) as distribution references. Check success rates, completion times, progress at exhaustion, breach XP and unused AP. Compare distributions across methods and deterministic replays within a method. Include settlement, movement, interruptions and exact exceptions in the cost measurements.

**Finish with** evidence of successful and failed rescues, held defences and breaches, analytical checks and scaling measurements. Report impossible states, bias and bottlenecks. Keep the experiment local.

## S3

### Distant city

```text
Implement S3 only. Follow AGENTS.md and godot/docs/statistical-simulation-prompts.md#s3. Scale the statistical resolver across distant Malton and then the neighbourhood. Measure the 4,000-NPC opening day, late workloads and remaining exact work.
```

- Begin beyond the existing neighbourhood radius of 10. Use current neighbourhood behaviour as a control, then apply statistical jobs there with shorter horizons. Preserve detailed active AI, retention, complex activation and player interactions. Verify which sites actually use each path.
- Implement the remaining [block processes and interruption rules](statistical-simulation-plan.md#3-couple-block-outcomes-through-real-causes). Include shared legal routes, cross-district movement, competing tasks, combat and care, service chains, power, repair, ruin, progression, reanimation and events. Track exceptions to the exact resolver by reason, frequency and cost.
- Compare the candidate against S0 and B11 on development seeds. Test 1,000, 3,000 and 4,000 NPC Malton, controlled random presets, boundary movement, sleep, active sieges and mature saves. Check cost per changed site, group, route and interruption, including solitary workers and long runs of failed attempts. Audit AP, ownership and continuation as in S1.

**Finish with** a coverage and performance report. Screen for 6 CPU seconds per opening day at 4,000 NPCs on the reference host, then assess the 4-second goal. If the screen fails, profile and address the expensive paths within scope. Preserve work for both sides and report any remaining gap. Defer balance calibration to S4.

## S4

### Autonomous recovery and player influence

```text
Implement S4 only. Follow AGENTS.md and godot/docs/statistical-simulation-prompts.md#s4. Calibrate feasible task choices on development seeds, test natural recovery and paid interventions for both sides, then freeze the candidate for independent validation.
```

- Fit conditional task choices from S0 opportunities and failures. Change one decision process at a time. Keep action mechanics, inventories, release, skill prices and probabilities authoritative. Keep S5 seeds untouched. Record the exact version, settings and calibration data for the frozen candidate.
- Use the [autonomy and agency tests](statistical-simulation-plan.md#proposed-tests-of-agency). Compare natural player-absent runs with stationary, travelling and route-matched controls. Fork identical saves before survivor repairs, medical support or entry maintenance and zombie sabotage, breaches or calls. Include failed attempts, player deaths and changes of form. Trace consequences through actual movement, observations or communication across a district boundary.
- Follow outcomes through days 1, 3, 7, 14, 30, 60, 90 and 180. Extend selected runs where practical. Distinguish living service networks from inactivity, repeated recovery from temporary fluctuations and durable human recovery from complete human restoration. Test all-human and complete zombie outcomes from reachable near-terminal states and full campaigns. Include the player and pending revivals in the endpoint checks.

**Finish with** paired effects, uncertainty, adverse cases, CPU regressions and frozen settings. Document what can and cannot be achieved under existing rules. Keep population targets, automatic rescues and victory mechanics out of the simulation.

## S5

### Independent comparison and recommendation

```text
Implement S5 only. Follow AGENTS.md and godot/docs/statistical-simulation-prompts.md#s5. Validate the frozen candidate against all four B11 controls using the reserved seeds, headless and rendered runs. Recommend keeping, revising or rejecting it without changing defaults.
```

- Verify S0's protocol and S4's frozen candidate before opening the independent seed set. Run the six configurations using the registered matrix and [decision gates](statistical-simulation-plan.md#proposed-decision-gates). Record any deviations, observed seeds, incomplete runs and matched subsets. Keep validation separate from tuning.
- Repeat opening days, the 120 game minutes after day 30, rendered play and sleep, wake, travel and hot boundary crossings. Use at least five balanced serial repetitions per timing case. Report process CPU, wall time, simulation time, memory, planner calls, routes, strategic work, sampled outcomes, interruptions, exact exceptions, frame percentiles and worst stalls. Evaluate the 4 s opening and 0.50 s late CPU targets, 90% distant route reduction and 3.75 s late wall budget at 32×.
- Run the long campaigns and paired interventions. Report all [B11 outcomes](npc-behaviour-comparison.md), the S0 additions, per-seed differences, censored runs and early versus sustained trends. Test the proposed day-90 service and territorial recovery criteria and evidence for each side's endgame. Check the regressions, historical saves, population, ownership and deterministic replay. Preserve raw measurements and reproducible analysis.

**Finish with** a six-way comparison and explicit decisions on correctness, performance, autonomy and player influence. State whether a configuration is ready for consideration, what failed and which risks remain. Leave defaults, fallbacks and release decisions to the user.
