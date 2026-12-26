# World simulation progress

[Design and constraints](world-simulation-design.md) · [Benchmark baseline](world-simulation-baseline.md) · [Raw Stage 0 measurements](../reports/world-simulation-baseline.jsonl)

**Current status · Stage 0 complete.** The original simulation remains the only runtime path. No later stage has begun.

## Stage 0 · Architectural audit and benchmarking

Completed 26 December 2026 against Godot project 0.2.4 at revision `8c10c582c84868d6178c5af02541d4bd6a3817f7`.

### Delivered

* Traced NPC creation, scheduling, decisions, movement, combat, death, reanimation, revival and save/load. Recorded dependencies on actor IDs, occupancy, clock order, global queries, managed mirrors, memory and UI access.
* Added an [Original Malton benchmark](../tests/world_simulation_baseline.gd) and [PowerShell runner](../tools/world_simulation_baseline.ps1). The [reproduction instructions](world-simulation-baseline.md#reproduction) cover the fixed seeds, populations, workload and measurement method.
* Captured 24 cases with natural dormancy. Seeds 4815 and 23 cover six full days across three population sizes. Seed 4815 also covers nine matched pairs of headless and rendered play, rest and sleep.
* Left gameplay, world generation, AI, saves, UI and artwork unchanged. No migration was required.

### Results

CPU ranges span the two day seeds. Recovery times are wall seconds for seed 4815. Sleep restores 0→50 AP. Rest restores 40→50 AP.

| NPCs | CPU seconds per game day | Uncapped sleep | Rendered sleep | Rendered rest |
| ---: | ---: | ---: | ---: | ---: |
| 1,000 | 7.33–7.56 | 8.58 | 46.99 | 37.58 |
| 3,000 | 21.64–21.72 | 23.84 | 46.97 | 37.63 |
| 4,000 | 29.17–29.66 | 32.82 | 46.96 | 37.65 |

The rendered waits closely followed the 32× sleep and 8× rest caps. CPU use increased with population. The [full measurements](world-simulation-baseline.md#measurements) include planner calls, NPC actions, routes, frame percentiles, memory, save size, load time and population and building counts.

### Verification and open risks

* All 24 benchmark cases passed their invariants. All nine matched pairs agreed on RNG state, census, steps, AP and work counts. A repeated 1,000-NPC day produced a byte-identical save.
* All [34 existing regression scripts](world-simulation-baseline.md#verification) exited successfully with no failed checks. The minimap movement test intermittently logged a resource cleanup error at shutdown after 85 passing checks. Later runs exited cleanly. The cause remains unresolved.
* The slowest rest frame occurred on entry and the slowest sleep frame on wake at every population. The largest interval was 106.63 ms. These transitions warrant separate profiling.
* Neither seed produced a revival or structural ruin on day one. These runs establish an opening baseline. Longer cohorts and targeted tests remain important for rare events and late-game balance.

## After every stage

Update all three documents together, even when a stage leaves an area unchanged.

1. **[Design](world-simulation-design.md)** — Update the review marker, describe the architecture now in use, record decisions and their evidence, and distinguish implemented changes from open proposals. Document any fallback or save migration.
2. **[Progress](world-simulation-progress.md)** — Update current status and append a dated stage entry covering scope, delivered files, tests, measurements, outstanding risks and deferred work. Retain earlier entries.
3. **[Baseline](world-simulation-baseline.md#stage-comparisons)** — Preserve the Stage 0 reference. Append the new stage's comparable measurements, differences, environment and raw result links. If benchmarking was inapplicable or blocked, state why and identify any missing evidence.
