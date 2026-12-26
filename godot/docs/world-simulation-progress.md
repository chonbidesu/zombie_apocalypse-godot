# World simulation progress

[Design and constraints](world-simulation-design.md) · [Benchmark baseline](world-simulation-baseline.md) · [Raw Stage 0 measurements](../reports/world-simulation-baseline.jsonl)

**Current status · Stage 5 complete.** LEGACY remains the default and simulates the whole city. HYBRID uses utility AI on active blocks and collective actions in the neighbourhood. Strategic blocks still advance time without decisions. All actors remain indexed. Saves use v7 and load v1–v6.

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

## Stage 1 · Observational simulation levels

Completed 26 December 2026.

* [SimulationLevels](../scripts/simulation_levels.gd) tracks active, neighbourhood and strategic blocks using clipped Chebyshev radii of 3, 5 for active retention and 10 for the neighbourhood. Player movement reevaluates boundary strips. Exact complex footprints and timed combat or interaction requests can keep remote blocks active.
* [Runtime configuration](world-simulation-design.md#stage-1--observational-membership) selects LEGACY or HYBRID and the radii. New games and loaded saves rebuild observational membership from the geography and player position. The v1–v3 save format continues to apply.
* The [membership suite](../tests/simulation_levels_test.gd) passed 77 checks covering radius and hysteresis boundaries, custom radii, rectangular maps, map edges and corners, Original Malton, ordinary movement, fort corpse disposal, complex retention, combat expiry, idling and world replacement. Two seeded replays matched ordered actions through midnight and produced byte-identical saves. HYBRID loaded the saves produced by LEGACY.
* All 34 Stage 0 regression scripts passed. Threaded HYBRID sleep matched 26,947 ordered NPC actions and the final authoritative state from foreground LEGACY sleep. The minimap movement teardown was clean in this run.
* Three [matched Original Malton day runs](world-simulation-baseline.md#stage-1-measurements) produced byte-identical LEGACY, HYBRID and Stage 0 saves. Observed CPU differences between Stage 1 modes ranged from −1.9% to +1.5% with one sample per mode and workload. The benchmark held the player stationary. The movement test bounded one cardinal step to 60 block evaluations on a 1,040-block fixture.
* Revisit timed combat retention under sustained late-game sieges and activation history across save/load before membership controls NPC scheduling. Neighbourhood and strategic simulation intervals, representation and transitions remain future work.

## Stage 2 · Population registry and persistent significance

Completed 26 December 2026.

* [PopulationRegistry](../scripts/population_registry.gd) indexes the existing NPCs by ID, site, compartment and lifecycle. Block and city totals derive from ordered membership. Actors retain dense IDs, original records, items, relationships and individual simulation ownership. No group transfers, abstraction or AI scheduling changes were introduced.
* Movement, entry, exit, drag, disposal, jumps, death, injection, standing and midnight reanimation update affected IDs. Generation and load rebuild the indexes. The rest display copy only rebuilds its spatial and trail lookups. The live simulation owns the registry throughout worker recovery.
* [NPC significance](../scripts/npc_significance.gd) records player contact, trust, transfers, combat and relationships. [Save v4](world-simulation-design.md#significance-and-save-migration) retains these flags and checks roster length. Older versions infer flags from available evidence. The retained 4,000-NPC v3 save identified 606 significant actors versus 1,786 tracked live. Both cities matched after a further hour apart from those flags. Earlier history without identifiable records cannot be recovered.
* The [population suite](../tests/population_registry_test.gd) passed 4,106 checks, including lifecycle changes, two-actor moves, custom and empty worlds, 24 hourly audits, save round trips, v1–v3 migration, corrupted saves and deliberate index faults. All 35 previous regression scripts passed their checks. [Threaded recovery](../tests/threaded_sleep_test.gd) matched 26,947 ordered NPC actions and passed population audits after handoff. Minimap movement logged the Stage 0 resource cleanup error once after 85 successful checks. Two verbose repeats exited cleanly. The intermittent cause remains open.
* Six [Original Malton days](world-simulation-baseline.md#stage-2-measurements) matched Stage 1 work, RNG and save bytes after excluding v4 metadata. At 4,000 NPCs LEGACY and HYBRID used 30.13 and 29.95 CPU seconds respectively. End-of-advance static memory increased about 7.0 MiB and saves grew 68,911 bytes at that size. Warm loads took 900–905 ms after replacing the per-actor identity search with a direct position check. [Raw results](../reports/world-simulation-stage-2.jsonl)
* Keep checking conservation and significance coverage in longer campaigns. Future work must define group ownership, transfers and simulation intervals before replacing any individual turns. Revisit memory use, activation history and late-game workload then. No rendered performance run was repeated in Stage 2.

## Stage 3 · Active individual simulation

Completed 26 December 2026.

* [Block membership](../scripts/simulation_levels.gd) now controls [NPC scheduling](../scripts/simulation.gd) in HYBRID. Changes resolve stable IDs through the registry. `materialize_encounter(site)` returns the existing residents and restores eligible turns. No anonymous generation, replacement actors or ownership transfer was added. Identity, both skill trees, inventory, targeting, relationships, observations and valid routes stay on the same records.
* The [scheduler](../scripts/npc_utility/scheduler.gd) cancels and replaces individual tickets. Activation, HYBRID wakes and busy-time retries use the first available step with fewer than eight tickets. The original AP sweep, offline guards, action cooldowns, standing rules and midnight ordering remain in force. Dormancy is still a corpse mechanic.
* Recent player departures, combat, pursuit and valid contact trails retain blocks for ten game minutes. Call and radio response use existing hearing, role, frequency and range rules. The exact connected footprint follows each request. [Save v5](world-simulation-design.md#save-v5-and-fallback) persists radial retention and timed requests. Versions 1–4 start with fresh levels. LEGACY can resume a HYBRID world citywide.
* All 37 regression scripts passed without engine errors. The [new suite](../tests/active_npcs_test.gd) passed 140 checks including repeated crossings, inventory and memory continuity, stale tickets and routes, managed queries, a 96-survivor arrival, AP debt, rest, revival, call response, connected buildings, corrupt history and save continuation across midnight. A scheduled scent pursuit exposed mid-move route invalidation. [AI.go](../scripts/npc_ai.gd) now consumes the current hop before activation can validate the next one. The [level suite](../tests/simulation_levels_test.gd) used full coverage for two LEGACY comparisons. [Threaded recovery](../tests/threaded_sleep_test.gd) matched 102 ordered actions and final state against foreground HYBRID. Minimap teardown was clean in this run.
* [37 benchmark runs](world-simulation-baseline.md#stage-3-measurements) passed, including ten repeats after the route fix. All six LEGACY day fixtures matched Stage 0 work, RNG and census values. At 4,000 NPCs HYBRID used 0.219–0.297 CPU seconds per day across both seeds and repeats against 29.17–29.66 in Stage 0. Rendered sleep used 6.72 CPU seconds against 39.06, with the same roughly 47-second wait. The first rest interval still took 99.30 ms. [Raw results](../reports/world-simulation-stage-3.jsonl)
* **Temporary limitation.** Off-area NPCs accrue AP and can stir at midnight or receive signals, but do no individual travel, standing, combat or building work until active. Both 4,000-NPC HYBRID days ended with no deaths or barricades. These results cannot establish balance or forecast performance after neighbourhood and strategic simulation. Check long sieges, activation from overlapping calls, crowd spacing, distant arrivals and rest-entry cost in future work.

## Stage 4 · Deferred block time

Completed 26 December 2026.

* [Simulation](../scripts/simulation.gd) keeps `last_simulated_step` in each existing block dictionary. Both inactive levels use `advance_inactive_block(site, target_step)`. AP recovery, midnight DNA resets and dormant reanimation share one interval. [ActionGate](../scripts/npc_utility/action_gate.gd) counts half-hour boundaries for both normal and doubled sleep recovery. Generator power, ruin debt, temporary effects, busy time and recovery deadlines continue to use absolute time.
* Inactive reanimation uses independent world, block, midnight, purpose and actor seeds. A stirred NPC retains the true deadline and waits for active detail to stand. City checks keep observable state current. Fully capped blocks without daily work can fall behind. Promotion, demotion, occupancy changes and mode switches preserve event ownership. [Save v6](world-simulation-design.md#save-v6-and-fallback) retains independent clocks. Older saves start current at their saved step.
* The [new suite](../tests/deferred_blocks_test.gd) passed 82 checks covering immediate, split and single-pass evaluation across four midnights, reversed site order, RNG isolation, debt and sleep, quiet sites, cooldowns, expiry, moving residents, changing radii, partial save continuation, fallback and invalid clocks. All 37 earlier regression scripts passed their checks. Full-coverage HYBRID matched LEGACY through midnight. Threaded sleep matched 102 ordered actions. The known minimap resource cleanup error recurred after 85 passing checks on the first run. The final 38-script run was clean.
* A retained 4,000-NPC HYBRID v5 day save migrated without changing AP, tag deadlines, dormancy, ready times or RNG state. After a further day, the direct migration and a v6 reload produced byte-identical saves and passed both population audits.
* All [12 headless measurements](world-simulation-baseline.md#stage-4-measurements) passed. The 4,000-NPC HYBRID days used 0.156–0.219 CPU seconds and repeated saves matched byte for byte per seed. Both LEGACY day saves matched Stage 3 after removing v6 metadata. Each LEGACY save grew by 280,000 bytes. [Raw results](../reports/world-simulation-stage-4.jsonl)
* HYBRID seeded outcomes can change after midnight because distant rolls no longer draw from the detailed stream. Periodic roster checks remain. Timing on a quiet opening cannot predict late-game contention or a city with distant actions. No abstract combat, migration or building work was added. Future activity must settle intervals before changing occupancy or recovery state. Rendered pacing and long campaigns were not remeasured.

## Stage 5 · Collective neighbourhood simulation

Completed 26 December 2026.

* [Neighbourhood](../scripts/neighbourhood.gd) assesses occupied HYBRID neighbourhood sites every 15 game minutes, configurable from 10 to 30. Each compartment derives its workforce, targets and supplies from existing actors. [Simulation](../scripts/simulation.gd) settles time before collective work and prepares active turns afterwards. Busy blocks can continue on the clock at one- or three-minute spacing. Ordinary collective combat stays in the neighbourhood. Promotion, including a live Scent Trail, ends pending work.
* Shelter movement, doors, barricade attacks and maintenance, legal entry, combat, treatment, standing, repair, generator work, ransacking and ruin use the existing resolver. Training follows the shared NPC skill policy. Equipment, AP, injuries, infection, deaths, trust, XP and revival stay with the participating NPCs. No extra actors or supplies are generated.
* [Save v7](world-simulation-design.md#handoff-and-save-v7) stores sparse pending block deadlines. Older saves start without follow-ups. A retained v6 Original Malton day save with 4,000 NPCs migrated successfully. A mid-interval reload restored all 56 pending blocks and reproduced the uninterrupted save byte for byte one day later.
* The [new suite](../tests/neighbourhood_test.gd) passed 113 checks including locks, AP debt and cooldowns, legal breach order, generator and ruin prerequisites, syringe and ammunition use, Brain Rot, midnight deadlines, transitions, continuation and malformed saves. The [deferred time comparison](../tests/deferred_blocks_test.gd) keeps its immediate control strategic so it measures time alone. All 38 earlier scripts passed. Threaded sleep matched 1,133 ordered foreground actions.
* [Five scenarios](../tests/neighbourhood_comparison.gd) compared 24 seeds each against detailed AI. The [initial pilot](../reports/world-simulation-stage-5-initial.jsonl) averaged 27 attacks in a breached safehouse against 132.75 detailed. After tuning follow-ups, pack timing, treatment and targeting, the [final cohort](../reports/world-simulation-stage-5-final.jsonl) averaged 127.96. All 120 collective cases used zero utility turns. Both modes produced one revival per revive-point run and powered, repaired banks with strength 10. The hospital still averaged 20.3% more attacks and 0.50 more deaths in HYBRID.
* All [14 headless city runs](../reports/world-simulation-stage-5.jsonl) passed. At 4,000 NPCs HYBRID used 1.156–1.250 CPU seconds per day across two seeds and repeats. Each repeat reproduced its save. LEGACY saves matched Stage 4 after removing v7 metadata. LEGACY timing varied by nearly a factor of two across sessions. See the [measurements and comparison limits](world-simulation-baseline.md#stage-5-measurements).
* **Remaining risks.** Travel and AP spending after combat or treatment lag detailed AI. The hospital and mixed office still lose more defenders. Neither 4,000-NPC HYBRID opening day ended with barricades or power. Carried supplies, limited local travel and suspended strategic decisions constrain these results. Test independent seeds, dense sieges, resupply, overlapping signals and longer campaigns before drawing citywide balance conclusions. Rendered pacing and strategic decisions remain unmeasured.

## After every stage

Update all three documents together, even when a stage leaves an area unchanged.

1. **[Design](world-simulation-design.md)** — Update the review marker, describe the architecture now in use, record decisions and their evidence, and distinguish implemented changes from open proposals. Document any fallback or save migration.
2. **[Progress](world-simulation-progress.md)** — Update current status and append a dated stage entry covering scope, delivered files, tests, measurements, outstanding risks and deferred work. Retain earlier entries.
3. **[Baseline](world-simulation-baseline.md#stage-comparisons)** — Preserve the Stage 0 reference. Append the new stage's comparable measurements, differences, environment and raw result links. If benchmarking was inapplicable or blocked, state why and identify any missing evidence.
