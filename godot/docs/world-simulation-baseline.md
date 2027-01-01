# World simulation baseline · Stage 0

[Simulation design](world-simulation-design.md) · [Stage progress](world-simulation-progress.md) · [Stage comparisons](#stage-comparisons)

**The main CPU cost is inside NPC turns.** Across six Original Malton days, 91.7–92.3% of measured advance time fell inside the decision scope, including actions it calls. At 4,000 NPCs, the idle city used 29.17–29.66 process CPU seconds per simulated day. Full sleep took 32.82 seconds uncapped and 46.96 seconds in the gameplay scene. The existing clock rate explains most of the rendered wait. Rest entry and sleep exit also had isolated long frames.

This is an audit of revision `8c10c582c84868d6178c5af02541d4bd6a3817f7`. Only benchmark and documentation files were added. Gameplay, simulation configuration, storage and interface remain unchanged.

[Measurements](#measurements) · [Reproduction](#reproduction) · [Lifecycle](#what-the-current-engine-owns) · [Dependencies](#dependency-inventory) · [Integration risks](#recommended-integration-points-and-risks) · [Verification](#verification)

## Stage comparisons

Keep the Stage 0 measurements and source audit below as the original reference. Append a row after each stage and link its detailed results. Compare like workloads by seed, population, opening state, clock rate and presentation. Identify changes in hardware, build or fixture that limit direct comparison. Record the reason when no new performance run applies.

| Stage | Date | Evidence | Interpretation |
| --- | --- | --- | --- |
| 0 · Audit | 26 December 2026 | [24 cases](../reports/world-simulation-baseline.jsonl) and [regression results](#verification) | Reference for the original fixed-step simulation. No gameplay change or performance improvement claimed. |
| 1 · Observational membership | 26 December 2026 | [Matched day results](#stage-1-measurements) and [six raw runs](../reports/world-simulation-stage-1.jsonl) | All matched saves are byte-identical. Single-run CPU differences in either direction were under 2%. |
| 2 · Population registry | 26 December 2026 | [Matched days and migration](#stage-2-measurements) and [six raw runs](../reports/world-simulation-stage-2.jsonl) | v4 saves matched between modes. Removing only the new metadata reproduced all Stage 1 save hashes. |
| 3 · Active NPCs | 26 December 2026 | [Days, play and recovery](#stage-3-measurements) and [37 raw runs](../reports/world-simulation-stage-3.jsonl) | LEGACY matched Stage 0 outcomes. HYBRID temporarily freezes distant turns. CPU dropped sharply while rendered recovery remained paced. |
| 4 · Deferred block time | 26 December 2026 | [Days and sleep](#stage-4-measurements) and [12 raw runs](../reports/world-simulation-stage-4.jsonl) | LEGACY reproduced both matched Stage 3 saves after removing v6 metadata. Inactive midnight draws now use independent streams. |
| 5 · Neighbourhood actions | 26 December 2026 | [Results and tuning](#stage-5-measurements), [14 city runs](../reports/world-simulation-stage-5.jsonl) and [240 scenario runs](../reports/world-simulation-stage-5-final.jsonl) | HYBRID adds collective work within the ring. Strategic decisions remain suspended. Both LEGACY save hashes match Stage 4 after removing v7 metadata. |
| 6 · Strategic suburbs | 26 December 2026 | [Matched days and sleep](#stage-6-measurements) and [raw runs](../reports/world-simulation-stage-6.jsonl) | All three HYBRID levels act. The two 4,000-NPC opening days used 53–55% less process CPU than Stage 0. Same-session LEGACY controls quantify the difference in host timing. |
| 7 · Changing suburb conditions | 26 December 2026 | [Measurements](#stage-7-measurements), [city runs](../reports/world-simulation-stage-7.jsonl) and [controlled scenarios](../reports/world-simulation-stage-7-scenarios.jsonl) | HYBRID uses local shelter and hunting decisions. Colours are derived on demand. Both 4,000-NPC first days used about half of Stage 0 CPU time. |
| 8 · Coordinated world events | 27 December 2026 | [Measurements](#stage-8-measurements) and [11 raw cases](../reports/world-simulation-stage-8.jsonl) | Both 4,000-NPC HYBRID repeats reproduced each seed's full save. The LEGACY control reproduced Stage 7 after removing v10 metadata. Host timings varied considerably. |
| 9 · Deadline-aware advancement | 27 December 2026 | [Matched clocks and recovery](#stage-9-measurements), [raw runs](../reports/world-simulation-stage-9.jsonl) and [polling trials](../reports/world-simulation-stage-9-polling.jsonl) | HYBRID skipped 82–84% of uncapped sleep steps at 4,000 NPCs. Standard rendered sleep still took about 47 seconds. The optional 64× target took 23.52 seconds with the same final save. |
| 10 · Validation | 27 December 2026 | [Stage 10 measurements](#stage-10-measurements) · [Final comparison](world-simulation-comparison.md) | HYBRID cut first-day process CPU by 52–68% against paired LEGACY runs. Rendered sleeps took 47.00–47.06 seconds except for a 66.56-second LEGACY repeat. Balance and stall results do not support a default change. |
| B0 · NPC behaviour | 28 December 2026 | [B0 measurements](#b0-measurements) · [Behaviour reference](npc-behaviour-baseline.md) | Both policies reproduce Stage 10 actions and day saves. New counters run only in headless diagnostics. |
| B1 · Equipment and field work | 28 December 2026 | [B1 measurements](#b1-measurements) | REVISED retained scanners and returned workers to cover. HYBRID DNA income fell. |
| B2 · AP sessions | 28 December 2026 | [B2 measurements](#b2-measurements) | Bounded arrival work accelerated the adjacent treatment control. HYBRID survivor AP use and XP per living day fell. |
| B3 · Survivor combat | 28 December 2026 | [B3 measurements](#b3-measurements) | More combat XP and first purchases in both modes. HYBRID mortality rose relative to B2. |
| B4 · Proactive first aid | 28 December 2026 | [B4 measurements](#b4-measurements) | Better observed coverage than B3. The intentional attack and heal sequence reduced other-survivor treatments relative to care alone. |
| B5 · NecroTech | 28 December 2026 | [B5 measurements](#b5-measurements) | More qualifications and stock. Human deaths increased in both modes. |
| B6 · Revival expeditions | 29 December 2026 | [B6 measurements](#b6-measurements) | 35 LEGACY and two HYBRID injections. Mortality rose against B5. |
| B7 · Adaptive progression | 30 December 2026 | [B7 measurements](#b7-measurements) | Broader openings and more builders. Fewer builders had Free Running and LEGACY returned fewer patients. |
| B8 · Shelter and cooperation | 30 December 2026 | [Shelter](#b8-measurements) and [balance](#b8-balance-measurements) | Fewer deaths after cooperation, but distant walls remained fragile. |
| B9 · Zombie sessions | 30 December 2026 | [B9 measurements](#b9-measurements) | Improved hunter XP per AP in Malton. Both small LEGACY maps lost all standing human NPCs. |
| B10 · Preferences | 31 December 2026 | [B10 measurements](#b10-measurements) | Similar fixed-processor CPU time, more sharing and mixed survival results. |
| B11 · Comparison | 31 December 2026 | [B11 measurements](#b11-measurements) | On two Malton openings HYBRID reduced CPU by about 75% under ORIGINAL and 37–39% under REVISED. The 32× sleep clock still dominated elapsed recovery. |
| S0 · Statistical reference | 1 January 2027 | [Reproduced windows and exclusive profiles](#s0-measurements) | B11 outcomes reproduced. Instrumented work attribution establishes the distant reference for later stages. |

## Stage 1 measurements

Six uncapped Original Malton day runs used the Stage 0 fixture without modification. Each run advanced 14,400 steps from 08:00 with natural dormancy and a stationary player. Runs used Windows NT 10.0.26300, Intel Core i5-13400F (16 logical CPUs), Godot 4.7.2 stable .NET official ed1daf0bf and the project 0.2.4 Debug assembly. There was one observation per mode, seed and population. [Raw JSONL](../reports/world-simulation-stage-1.jsonl)

| Seed | NPCs | Stage 0 CPU s | LEGACY CPU s | HYBRID CPU s | LEGACY wall s | HYBRID wall s | HYBRID block evaluations during advance |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 23 | 1,000 | 7.33 | 7.38 | 7.23 | 7.515 | 7.439 | 224 |
| 4815 | 1,000 | 7.56 | 7.45 | 7.56 | 7.648 | 7.648 | 266 |
| 4815 | 4,000 | 29.66 | 30.03 | 30.02 | 30.497 | 30.372 | 2,270 |

Both modes matched the retained Stage 0 save bytes for each fixture. Steps, end AP, RNG, planner calls, NPC actions, routes, A* searches, AP visits and censuses also matched. The block evaluation column subtracts the initial 420–441 neighbourhood and active site evaluations. The player stayed stationary, so activity during advance came from timed activation and expiry. The [movement regression](../tests/simulation_levels_test.gd) bounded one cardinal movement update to 60 site evaluations on a 40 × 26 grid and verified zero membership work during 300 quiet ticks.

Simulation still performed the full workload in both modes. These samples give the observed cost range and cannot establish a systematic speed difference. Stage 1 measured headless days. The [threaded recovery regression](../tests/threaded_sleep_test.gd) separately checked ordered actions and authoritative state with HYBRID on the worker.

To reproduce, set `$engine` as in the [Stage 0 instructions](#reproduction) and run the following.

```powershell
foreach ($mode in @('LEGACY', 'HYBRID')) {
    ./godot/tools/world_simulation_baseline.ps1 -GodotPath $engine -Seeds 4815 -Populations 1000,4000 -Cases day -SimulationMode $mode
}
foreach ($mode in @('LEGACY', 'HYBRID')) {
    ./godot/tools/world_simulation_baseline.ps1 -GodotPath $engine -Seeds 23 -Populations 1000 -Cases day -SimulationMode $mode
}
```

Compare corresponding `save_sha256` and simulation work counters in the printed JSONL paths.

## Measurements

Captured 26 December 2026 on Windows, Intel Core i5-13400F (16 logical CPUs), NVIDIA GeForce RTX 4060, driver 610.88, OpenGL Compatibility, Godot 4.7.2 stable .NET official ed1daf0bf, project 0.2.4, Debug assembly. Rendered at 1536×864 with VSync disabled and a 60 FPS limit. One observation per seed, size and case. Keep the same software, build, driver and power settings for comparisons.

### Uncapped 24 hours

| Seed | NPCs | CPU s | Wall s | Planner calls | Actions | Routes | A* | Private MiB | Save bytes | Load ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 4815 | 1,000 | 7.56 | 7.752 | 72,719 | 21,948 | 15,543 | 1,693 | 140.1 | 6,373,836 | 601.74 |
| 4815 | 3,000 | 21.72 | 22.036 | 219,659 | 59,800 | 41,096 | 4,744 | 163.2 | 9,201,781 | 880.51 |
| 4815 | 4,000 | 29.66 | 30.249 | 291,119 | 93,295 | 61,581 | 7,695 | 175.3 | 10,665,797 | 1111.37 |
| 23 | 1,000 | 7.33 | 7.408 | 72,393 | 20,710 | 15,877 | 1,794 | 139.5 | 6,365,525 | 572.76 |
| 23 | 3,000 | 21.64 | 21.955 | 219,985 | 60,132 | 38,340 | 4,594 | 162.9 | 9,192,822 | 880.84 |
| 23 | 4,000 | 29.17 | 29.463 | 292,487 | 87,013 | 59,804 | 7,163 | 175.9 | 10,647,064 | 1083.59 |

The measured decision scope, including nested actions, used 91.7–92.3% of advance wall time. AP sweeps consumed 0.45–0.51%. At 4,000 NPCs the seed 4815 day visited 192,048 AP records. Eliminating just that loop would save about 148 ms out of 30.25 s at most. Time each planner branch and its nested transactions before attributing that cost to scoring or A* alone.

### Matched gameplay and recovery, seed 4815

Each row compares the same scenario uncapped and rendered. All nine pairs matched on steps, end AP, planner calls, actions, AP visits, route requests, A* searches, initial/final counts and final RNG state. Managed spatial queries initialized in both recovery modes and stayed off for play and the idle day. Recovery threading was enabled in all rendered recovery cases.

| NPCs | Case | Uncapped wall s | CPU s | UI wall s | UI CPU s | UI sim s | Private MiB, headless / UI |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1,000 | play | 0.271 | 0.28 | 12.016 | 2.81 | 0.353 | 139.4 / 497.9 |
| 1,000 | rest | 2.183 | 2.22 | 37.581 | 9.05 | 3.532 | 154.6 / 556.2 |
| 1,000 | sleep | 8.582 | 8.50 | 46.988 | 14.20 | 11.009 | 157.1 / 549.2 |
| 3,000 | play | 0.802 | 0.81 | 12.005 | 3.27 | 0.903 | 161.0 / 515.9 |
| 3,000 | rest | 6.370 | 6.36 | 37.635 | 18.13 | 8.202 | 178.1 / 605.1 |
| 3,000 | sleep | 23.837 | 23.66 | 46.971 | 31.34 | 26.566 | 184.5 / 532.7 |
| 4,000 | play | 1.152 | 1.19 | 12.004 | 3.63 | 1.236 | 172.9 / 524.5 |
| 4,000 | rest | 9.353 | 9.25 | 37.652 | 20.38 | 11.053 | 191.5 / 615.2 |
| 4,000 | sleep | 32.821 | 32.19 | 46.957 | 39.06 | 34.097 | 199.2 / 539.4 |

| NPCs | Case | Planner calls | Actions | Routes | A* | Frames | p50 ms | p95 ms | p99 ms | Worst ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1,000 | play | 1,648 | 1,271 | 83 | 65 | 717 | 16.67 | 16.69 | 21.54 | 60.20 |
| 1,000 | rest | 18,878 | 6,781 | 2,905 | 475 | 2,252 | 16.67 | 16.68 | 16.70 | 64.44 |
| 1,000 | sleep | 76,521 | 24,085 | 16,616 | 1,805 | 2,814 | 16.67 | 16.68 | 16.70 | 106.63 |
| 3,000 | play | 5,351 | 4,270 | 530 | 429 | 718 | 16.67 | 17.27 | 21.05 | 58.05 |
| 3,000 | rest | 57,106 | 24,431 | 10,679 | 2,179 | 2,253 | 16.67 | 16.90 | 17.07 | 89.76 |
| 3,000 | sleep | 231,630 | 65,739 | 43,868 | 5,141 | 2,815 | 16.67 | 16.68 | 16.69 | 73.42 |
| 4,000 | play | 7,692 | 6,303 | 872 | 681 | 718 | 16.67 | 20.91 | 24.50 | 46.49 |
| 4,000 | rest | 78,992 | 39,345 | 15,887 | 3,270 | 2,253 | 16.67 | 16.68 | 16.71 | 99.12 |
| 4,000 | sleep | 305,978 | 100,420 | 65,900 | 8,265 | 2,816 | 16.67 | 16.68 | 16.71 | 41.96 |

* Recovery tracks the 8× and 32× schedules on this machine. Uncapped sleep at 4,000 NPCs achieved about 45.7 game minutes per second. A faster simulation can free CPU while leaving the 46.875 s nominal wait unchanged. This opening says little about later, more awake populations or slower CPUs.
* Rest's worst interval was the **first** in all three runs. Sleep's worst was the **last**. Three rest frames and one sleep frame per run reached 20 ms. The prior gameplay fixture's p99 <18 ms target would pass for recovery and its worst <20 ms target would fail. These captures include transitions and use a different fixture. Profile copy/reindex and dashboard rebuild before assigning causes.
* Normal play had 9, 14 and 48 frames ≥20 ms respectively. Worst intervals occurred at frames 316, 318 and 317 (one-based). The short search sequence exercises real action refreshes and the opening turn wave. It cannot characterize a late-game siege or an entire session.

### Population and buildings

NPC counts exclude the player. The five exclusive categories below sum to the requested size. Seekers are a subset of standing zombies. Deaths and revivals are cumulative world events, including any player involvement, so they are not net changes. “Down” in this table means other down undead only. `Sim.population()` would include the player and combine all down states.

| Seed | NPCs | Standing humans | Standing zombies | Dormant | Down | Revivifying | Seekers | Deaths | Revivals |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Initial, both | 1,000 | 500 | 80 | 420 | 0 | 0 | 0 | 0 | 0 |
| Initial, both | 3,000 | 1,500 | 240 | 1,260 | 0 | 0 | 0 | 0 | 0 |
| Initial, both | 4,000 | 2,000 | 320 | 1,680 | 0 | 0 | 0 | 0 | 0 |
| 4815 | 1,000 | 500 | 173 | 325 | 2 | 0 | 0 | 4 | 0 |
| 4815 | 3,000 | 1,499 | 470 | 1,024 | 7 | 0 | 1 | 25 | 0 |
| 4815 | 4,000 | 1,994 | 659 | 1,316 | 31 | 0 | 5 | 56 | 0 |
| 23 | 1,000 | 500 | 163 | 335 | 2 | 0 | 0 | 3 | 0 |
| 23 | 3,000 | 1,498 | 462 | 1,015 | 25 | 0 | 1 | 42 | 0 |
| 23 | 4,000 | 1,995 | 623 | 1,355 | 27 | 0 | 2 | 45 | 0 |

Each city starts with 5,469 building blocks. All begin intact with zero closed doors, barricades, installed generators, powered sites, ransacks or ruins. The following counts at +24 hours can overlap. Closed means `doors_closed`, barricaded means positive structural strength, ransacked means positive hits below ruin, and powered uses the live generator predicate.

| Seed | NPCs | Closed | Barricaded | Generators | Powered | Ransacked | Ruined |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 4815 | 1,000 | 392 | 49 | 45 | 32 | 0 | 0 |
| 4815 | 3,000 | 1,251 | 84 | 81 | 62 | 0 | 0 |
| 4815 | 4,000 | 1,746 | 91 | 98 | 74 | 0 | 0 |
| 23 | 1,000 | 383 | 41 | 31 | 27 | 0 | 0 |
| 23 | 3,000 | 1,264 | 73 | 59 | 39 | 0 | 0 |
| 23 | 4,000 | 1,675 | 97 | 99 | 85 | 0 | 0 |

Neither seed produced a revival or structural ruin in the first day. These are weak controls for rare or late events. Retain targeted rule tests and longer paired cohorts, especially for revival, Brain Rot, reanimation and ruin debt.

## Reproduction

Use the imported Godot project with the .NET Debug solution built. On Windows PowerShell 7 from repository root, use the **engine** executable so the sampled PID belongs to Godot. The console wrapper starts a second process.

```powershell
$engine = 'C:\Program Files (x86)\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64.exe'
# For a fresh checkout with .NET 11 on PATH
dotnet build 'godot/Malton • Neighbourhood Prototype.csproj' -c Debug
& ($engine.Replace('.exe','_console.exe')) --headless --path godot --editor --import --quit

# Full matched matrix, then a second independent seed for each 24-hour run
./godot/tools/world_simulation_baseline.ps1 -GodotPath $engine -Seeds 4815
./godot/tools/world_simulation_baseline.ps1 -GodotPath $engine -Seeds 23 -Cases day
# Short headless check
./godot/tools/world_simulation_baseline.ps1 -GodotPath $engine -Populations 1000 -Cases play
```

[Runner](../tools/world_simulation_baseline.ps1) launches one fresh process per case with isolated APPDATA and LOCALAPPDATA under ignored `godot/.runtime/baseline_<batch>_<seed>_<count>_<case>`. The summary path is printed at startup. Each JSONL row includes raw times, counts, RNG state as a string, pre/post census, platform and memory. Case folders retain engine logs, result JSON, day saves and rendered frame intervals in `frames.csv`. The [recorded results](../reports/world-simulation-baseline.jsonl) combine the 24 measurements sorted by seed, population, mode and presentation. Run sequentially on an idle desktop, allow several minutes and avoid interacting with the scene. Repeat whole batches to assess variance. Use `-Cases day,play,rest,sleep` on a displayless Windows host.

[Benchmark scene script](../tests/world_simulation_baseline.gd) uses a Private at the generated start, natural dormancy, equal survivor/zombie counts and no NPC edits. At 3,000 these are Medium counts. Other sizes are custom. The player stays present and targetable. Seed 4815 starts on site 4879. Only starting player AP varies. Every case starts from a fresh world at 08:00 on an AP boundary.

| Case | Workload | Pace target |
| --- | --- | --- |
| day | Idle player, 14,400 steps to next 08:00, then save and load into a fresh simulation | Uncapped, no recovery flag |
| play / ui-play | 12 game minutes, six searches at minutes 0, 2, 4, 6, 8, 10 through `act` or UI `dispatch`, 50→44 AP | 12 s at 1× |
| rest / ui-rest | Standard R command, 40→50 AP, 3,000 steps | 37.5 s at 8× |
| sleep / ui-sleep | 0→50 AP, 15,000 steps including midnight | 46.875 s at 32× |

The headless controls call the same rest/sleep entry points and advance exact steps without wall pacing. The UI cases instantiate `main.tscn`, pause scene processing for a 30-frame warmup, then measure through the final presentation interval. They use the real display driver, default graphical interface and threaded recovery. The runner requests a hidden launch and dummy audio. Frames are engine process-frame intervals including pacing, dispatch, handoff and draw work. Each UI capture must draw frames. Percentiles are nearest rank. A stalled frame or different seed can interrupt or overshoot the intended workload. Such a capture fails validation.

* **CPU** is Windows process user + kernel time over the measured phase across threads. Ready/go/done markers bracket it after setup and before census and save/load. Polling every ~25 ms and OS CPU accounting introduce boundary noise, particularly for short cases. **Wall** is Godot monotonic elapsed time. **Sim** is accumulated elapsed time inside instrumented advance calls, including callees. UI simulation time includes discovery and worker slices but excludes much presentation work. These clocks overlap. Never add them.
* **Memory** is sampled peak process private bytes inside the interval, converted to MiB. It includes engine and managed allocations and can miss short peaks. End-of-interval Godot static bytes are separate in JSONL. Neither is a VRAM reading or a peak during load. Save bytes are file length. Load is a single immediate warm-filesystem `load_from` call including validation and index rebuild, excluding object construction, slot previews and UI.
* [Counters](../scripts/performance_counters.gd) count `_npc_turn` calls, including no-action decisions. `metrics.npc_actions` includes successful command commits and purchases, including any training before standing outside `_npc_turn`. Route requests include hits and obstacle bypasses. A* searches are actual cache misses or bypasses. AP updates count actors visited, including capped actors. The probe validates steps, AP, route totals, roster size, dense IDs, exactly one correct spatial membership per actor and day load census/clock/RNG. Matched cases compare RNG, census and work totals. This is weaker than comparing every command and dictionary.
* The existing [F9 monitor](../scripts/PerformanceMonitor.gd) samples per-frame counters and histograms. The new probe accumulates counters across the run, including worker publications. [PerformanceFixture](../tests/performance_fixture.gd) starts a generated city. [Stress](../tests/performance_stress.gd) includes paced and forced bursts, [tick profile](../tests/performance_tick_profile.gd) times nested calls, [gameplay](../tests/performance_gameplay.gd) stages shelter residents and 12 AP recovery, and [soak](../tests/performance_soak.gd) checks longer-run memory. Keep those for their own comparisons. [Balance runs](../tests/balance_runs.gd) and [cohort runs](../tests/balance_cohort_runs.gd) track longer-term outcomes. The latter removes the player from targeting. Their starting conditions differ from this benchmark.

## What the current engine owns

This audit follows [simulation.gd](../scripts/simulation.gd) in the Godot project. Line numbers refer to the baseline revision. The field and function names below are search anchors. The [utility design](npc-utility-ai.md), [prior benchmarks](performance-benchmark.md), [optimization notes](performance-optimization.md), [balance history](ai-balance-results.md), [cohort study](balance-2026-11-14.md) and [medical follow-up](dna-medical-2026-11-15.md) describe several different builds. Three differences matter for comparisons.

* The live scheduler parks unsafe exhausted NPCs until 20 AP. The older description of all recovery going to 50 would change action density. The recovery regression explicitly checks both thresholds.
* Current technicians with starting NecroTech Employment reserve Lab Experience first. A zombie standing after death clears DNA samples even within a day. Historical balance results predate one or both changes. `die` sets a dead survivor NPC's revival preference from `original_human`. The modulo-three preference applies to original undead.
* Normal turns use local GDScript utility planning. Default recovery adds managed spatial queries when available. Historical high-warp or speculative worker captures have different workloads.

### Identity and creation

1. [World.build](../scripts/world_builder.gd) loads the offline 10,000-block Malton map with provenance, or validates a seeded 10–100 per axis generated city with configured building counts and complex footprints. `Sim.start` (98–198) also has a separate 10×10 sandbox with 14 human NPCs and 18 zombies, 15 dormant. Site ID is always `y * width + x`. Geography indexes hold block references by type, mast sites, complex bounds and the directed navigation graph. Real and generated cities share `_start_geography` (227–278).
2. Easy, Medium and Hard use 720/900, 1,500/1,500 and 540/2,400 survivors/zombies at full area, rounded proportionally for smaller maps. Explicit counts override them, clamped separately to 0–2,000 and 0–4,000. A player is additional. The player starts at an occupation-appropriate location with a Dulston preference where available. NPCs draw random sites in survivor then Corpse order. Indoor draws require a building (65% and 50% respectively). The first `max(1, int(0.16 * zombies))` zombies, limited to those present, stand. The rest start down, dormant, at zero HP.
3. `_actor` (286) appends a dictionary whose ID is the old array size. Player ID 0 is special throughout. Starting AP is 50, time 08:00, initial think time 1–8 minutes later. `_setup_player` and `_setup_starting_skills` (2631) supply occupation gear and skills, including Vigour Mortis for corpses. Identity includes job, original form, sex balanced per job, unique names and undead adjective, and `prefers_undead` for original undead NPC IDs not divisible by three. Names use a separate seed (+71391). Initial home is the spawn block. Malton seeds public revive markers once, aiming for two per 10×10 district, and gives original survivors local marker knowledge.
4. `reindex`, `discover` and `_reset_npc_runtime` establish occupancy, player discovery, observation storage, revive indexes and due tickets. A dormant NPC keeps its dictionary and occupancy with no ticket. Ordinary play neither creates encounter actors nor deletes dead ones. Population is conserved across all transitions below.

### Time and dispatch

* [Catalog](../scripts/catalog.gd) sets ten steps per game minute. `now()` uses the integer step. `_elapse` (1536) integrates fractional real time, re-evaluating speed after each step. Play is 1 minute/s, rest 8, sleep 32 and qualifying downed-player recovery 32. Foreground advance takes up to 0.25 seconds of backlog per frame. Foreground recovery has soft 4/8 ms rest/sleep budgets. Budgeted wake discards deferred accelerated time. Test helpers `advance_steps` and `advance_budgeted` still call every tick.
* `_clock_step` (1587–1667) increments step and derives minute. Midnight clears DNA tags and sampled skills in actor order, resets managed state and rolls dormant bodies. At multiples of 300 steps every actor, including dormant and downed, receives one AP up to 50, or two for NPC sleep. The optional actor mirror is dirtied. At midnight these operations happen **before** dispatch, in that order.
* [Scheduler.take](../scripts/npc_utility/scheduler.gd) removes and sorts only the exact step's bucket. `_schedule_npc` clamps to at least the next tick and stores `next_think` in minutes. Earlier wakes leave stale tickets. `_ready_npcs` filters stale, dormant and recovering actors before managed or batch setup. Dispatch starts at the lower bound of `npc_cursor`, wraps and rechecks the due time because earlier actors can change later ones. The cursor advances once on a tick with a valid due NPC, even if a cooldown defers it. Then batch bookkeeping finishes and the player wake condition runs.
* Busy actors reschedule to the rounded-up recovery step. Downed actors can buy a return skill before standing, then wait for both `ready_at` and stand affordability. `_npc_turn` calls [Planner.turn](../scripts/npc_utility/planner.gd). Committed NPC commands and purchases set a ten-step cooldown. Normal post-action scheduling adds a further 10 plus `(id + step) % 17` steps after that cooldown. Idle scheduling uses 70 plus `(id + step) % 61` steps. Wakes respect busy time, dormancy and offline guards. Player-zombie contact has extra survivor reaction, travel and repeat delays (32, 30 and 120 steps).
* `_begin_npc_recovery` (515) parks safe indoor standing humans in sleep (2 AP per boundary to 50), other exhausted actors in `exhausted_rest` (1 to 20), and other voluntary resters in rest (1 to 50). Deadlines use global refill boundaries and busy time. Recovery can span injury or death. Offline actors remain observable and attackable. Player sleep always recovers one per boundary, including AP debt. Ordinary injuries do not wake a sleeper. Rest checks immediate threats and can end on damage, revival, audible critical activity or threats. Both have a deadline, explicit cancellation and a completion signal.

### Planning and action resolution

[Planner](../scripts/npc_utility/planner.gd) checks downed/hostile cases, landmarks, local speech, skill goals and same-compartment occupants. [Desire](../scripts/npc_utility/desire.gd) provides curves. The policy also has ordered branches for emergencies, low AP retreat, treatment, weapons, shelter work, support calls, grouping, supplies, revival and hunting. [Progression](../scripts/npc_utility/progression.gd) reserves an eligible skill before checking affordability. Purchases go through `learn`, debit XP, update the appropriate tree and count as NPC actions. Both trees survive form changes. Skill applicability, prerequisites and cross-form exceptions live in `has_skill`, `skill_reason`, `skill_cost` and the catalog.

`_offer` checks score, AP and legality. The winning command still goes through `_try`, [ActionGate](../scripts/npc_utility/action_gate.gd), `cost` and `reason`. Player `act` resolves stack/DNA targets first and permits positive-AP spending into debt where NPC gates require affordability. Both paths use `execute` (968–1374) and [Extended.command_reason / perform](../scripts/extended_rules.gd). AP and busy time precede effects. Rejections cost nothing, though a blocked Brain Rot injection can establish a trail. Misses and unsuccessful searches spend AP. Player cooldowns vary by command. Maintaining this distinction also preserves discounted Scout actions, zero-cost equipment changes and expensive repairs.

* **Movement.** [AI.go](../scripts/npc_ai.gd) uses eight-neighbour directed unit-cost A* with a Chebyshev estimate, gatehouse entry and one-way fort exits. It stores a route and goal per actor, retries around street threats, checks adjacency and commits enter, leave or move. The resolver decides compartment, shared complex interiors, gatehouse/armoury exceptions, barricades, Memories of Life, ground exits, Free Running and ruined-roof falls. Movement clears grasp and `_relocate` updates trails and sorted buckets. Enter/leave/drag can change only the compartment. A fort dump moves both carrier and body to different compartments at the gatehouse and clears both routes. See [traversal rules](fort-and-free-running.md).
* **Combat.** AI weighs expected damage, armour, ammunition, reload and equipped ties. Zombie choice considers prey, existing grasp, Scent Fear, bite healing and infection. The resolver uses shared attack stats and RNG, ammunition, breakage, actual damage, XP, hit poses, witness hostility, grasp and Headshot. Infection drains HP on positive AP spending by a standing infected human. Combat, infection and human jumps can call `die`. Damage, sound, logging, nearby wakeups, interrupted rest and cache updates are observable consequences even when the actor was previously distant.
* **Buildings.** Persist exact strength (band plus damage, 0–21), doors, pounding, ingress assignments, generator presence/HP/fuel deadline, radio, graffiti on each side, decorations, mast, complex/fort/zoo, discovery and descriptions. Construction odds depend on strength, darkness and indoor standing zombies. Strength 10 is the normal accessible target, 21 requires a viable alternate approach in the planner. Ransack checks defenders, generator and building legality. Five hits permit Ruin. Ruin clears matching Scout state across all actors. Repair cost grows by one per full day since `ruined_at`. Power depends on eligibility, HP and `fuel_until > minute` (fuel lasts 1,440 minutes). Search profiles depend on compartment, building, power, damage, mall store and skills. Keep [search](search-rules.md), [ruin](environment-and-ruin-rules.md) and [inventory](encumbrance-and-layout.md) rules centralized.

### Death, reanimation and revival

| State or event | Authoritative representation and next transition |
| --- | --- |
| Standing human | `human && !down`. A revived original undead who prefers undeath may route to a tall building and jump. |
| Death | `die` (1380) clears grasp and related scent links, resets combat/Scout/speech state, unequips, keeps inventory, skills, XP, relationships and identity. Sets zero HP, undead, down, non-dormant, ready in 30 minutes. Schedules the NPC. A dying human NPC sets `wants_revive = original_human` and clears supply work. Repeated deaths count as events. |
| Dormant corpse | Down undead with `dormant`. A 20% independent midnight roll makes it eligible, clears dormancy and schedules it 10–600 steps later. It still has to stand. Dumping relocates the same body. |
| Other down undead | `down && !human && !dormant`, including newly stirred bodies. Stand costs 10 AP or 1 with Ankle Grab, plus 5 for Headshot. Zombie stand restores max HP and clears tags and sampled skills. |
| Standing zombie | `!human && !down`. Includes seekers. They retain identity and can pursue local clinics, markers or remembered leads. Other zombies pursue, breach, attack, vandalize or wander. A seeker is distinct from a treated actor. |
| Injection | Local Lab Experience and a syringe required. `reason` permits nonhuman targets including down undead. Ordinary revival costs 1 AP. Brain Rot requires an indoor powered NecroTech lab and NecroNet, costs 10 AP and blocks DNA extraction. Medical scoring uses the player exception or current sampled human training. Successful revival consumes the syringe, grants XP/trust, may adopt the reviver's home and increments revivals. |
| Revivifying | `human && down`, zero HP, non-dormant, no longer seeking. Recovery mode clears. Ready after five minutes, then must afford stand to return at half max HP. Standing human does not reset DNA. |

### Save boundary

`save_to` (1937) writes full-precision v3 JSON. It includes blocks, actors, configuration and provenance, seed and RNG state as strings, step/fraction/minute, cursor, actor deadlines, next item UID, metrics, dialogue timing, messages/event sequence, scan and sense data, observations, defense calls, visit history and marker seeding. Player rest/sleep sessions, worker state, transient views, scent heatmap, graph, reverse indexes, queue tickets, caches and managed mirrors are not serialized.

`load_from` (1954–2094) accepts v1–3, validates records, dimensions, IDs, inventory and required clock/event fields before replacement. It normalizes JSON numbers, supplies legacy defaults and reconstructs missing identity fields. V1 derives clock, staggered turns and events. Other upgrades cover routes, trust, sex/names, obsolete scent markers, radio frequencies, spray charges, descriptions, doors, structural age and visits. It restores RNG, checks trails and defense calls, seeds missing Malton markers, rebuilds geography, spatial and runtime indexes, restores valid observations and schedules from actor deadlines. Player recovery stops on load. Offline NPC recovery is reconstructed. The identity check uses `parsed.actors.find(a)` inside the actor loop, a potential quadratic load cost worth profiling separately.

[SaveData](../scripts/save_data.gd) handles one-time file migration of three slots and settings through temporary copies, preserves existing destinations and marks completion. [SaveSlots](../scripts/save_slots.gd) parses the full JSON per preview and reads actor zero. Slot preview time is separate from a single simulation load. Interface quicksave joins the worker. Slot save also stops player recovery. Load resets the presentation. No migration is needed in Stage 0.

## Dependency inventory

### Which assumptions are live?

| Assumption | Consumers and failure if removed |
| --- | --- |
| Actor ID equals array index | `_actor`, `player`, `_clock_step`, `_ready_npcs`, `learn`, `occupants`, scent/grasp links, `reason`, `execute`, extended actions, AI searches, UI targets/profiles/sprites/contacts, sleep snapshots and load validation directly dereference IDs. Scheduler, optional ActionGate packed lanes, location rows, landmark views, batch jobs/results, managed actors, site occupants and plan offsets use dense IDs. Slot preview needs index 0. Test fixtures assign roles by index, balance ledgers index by ID, telemetry subtracts one. Compacting or reusing an ID silently redirects relationships and changes order, timing, preferences and tie breaks. |
| Every actor participates citywide | Start, identity naming, marker knowledge, reindex, schedule reset, AP grants, midnight, Scout invalidation on ruin, population reporting, full rest copies, persistence and balance instrumentation visit the roster. Every eligible NPC can act anywhere. The scheduler already skips dormant bodies and parks recovery. There is **no** per-actor AI scan on every step. Dormant, recovering and offscreen are three different conditions. |
| Complete spatial membership | `reindex` includes player, downed, revivifying, dormant and recovering. `spatial[site]` stores sorted IDs, **both** compartments. `occupants` filters on read. `_relocate` falls back to full reindex if the source is missing. Local targeting, danger, wakes, witnesses, speech, gifts, corpse actions, construction interference, defender checks, NPC AI, planner, supplies, scent, calls, scans, managed rows, UI and rest views rely on it. Missing IDs look like empty streets or undefended buildings. Fixture shelter selection also treats bodies as occupancy. |
| Exact chronological steps | All elapsed, budgeted, worker and test advance paths funnel into `_clock_step`. The scheduler takes equality only. A jump can strand a ticket forever. Preserve midnight before refill, refill before turns, rotating order, early wakes, interruptions, wake after dispatch, budget/backlog and stop polling. Busy times, offline deadlines, cooldowns, attacks, AP debt, movement and signals can change what is due next. Fuel, hostility, memory, tagging, repair debt, speech, avoidance and request locks also depend on the clock, often by comparison at read time. |
| Global access to actors and sites | Global storage enables direct targeting and ID lookup, simultaneous citywide consequences, nonlocal phone/trail checks, radio, global Scout invalidation, population, marker seeding, world/slot previews, full copies and test reports. Normal NPC perception is bounded. Older wide-awareness and optional scoring paths still compile and require broader data. An actor's knowledge, the engine's ability to look up a record and the player's right to see it are separate. |

### References and invalidation

* **Relationships and equipment.** `trust` and `request_after` use stringified helper/requester IDs. Aid, shelter work and gifts can build trust. Sharing checks equipment, stock, encumbrance, need, cooldown, trust and RNG. The same item dictionary moves between inventories. A witnessed player attack clears player trust, wakes witnesses and sets three days of hostility with decaying negative trust. `next_item_id` allocates unique UIDs. `equipped` and action payloads reference a UID in its owner's inventory. Preserve order, ammo, durability, wear, radio tuning and spray charges. Consumption clears equipment. Do not regenerate items when changing form or moving between areas.
* **Targeting.** `grasp_target` and `grasped_by` are reciprocal actor IDs. Movement, compartment changes, death and revival can clear either end. `trail_from` references an actor. `memory`, `route_goal`, route entries, `home`, `supply_goal`, `avoid_site`, `scout_site`, `heard_call_site`, clinics and markers instead reference **blocks**. Preserve negative sentinels and actor zero. `player_action_target` handles classic stacks and tagged order. `dna_target` prefers a valid fresh selection then searches the compartment. Ordered iteration matters for ties.
* **Perception and memory.** `npc_local_sites` is a clipped 3×3. `npc_seen_occupants` uses the actor's compartment here and exteriors elsewhere. `_visible_human` has an open-entrance exception. `nearby_light` uses radius one for local NPCs, otherwise three. [Supplies](../scripts/npc_utility/supplies.gd) observes on compartment/site change or after 60 minutes. [LocationMemory](../scripts/npc_utility/location_memory.gd) maps actor ID to 12 slots of site, minute and five quality bytes. It protects home/entry during replacement, discounts age and distance, and exports records separately. Exterior glimpses preserve known interiors. Stock cache keys cover perceived type, ruin, power, shopping skills and loot-table hash. Shelter safety is recomputed. `npc_observed` and time are persistent. Resetting records alone can suppress relearning.
* **Landmarks and navigation.** Up to eight clinics and eight marker IDs per actor survive as leads. Landmark view keys use site, compartment, recognition and graffiti revision. Exterior `set_graffiti` updates the marker index and revision. `_shelter_target` writes shared `npc_entry` and `npc_ingress`. Supply selection uses remembered finalists, nearby observations, public geography and both route directions. [RouteCache](../scripts/npc_utility/route_cache.gd) holds 4,096 directed pairs per graph, returns copies and bypasses temporary disabled points. Graph replacement invalidates on next lookup. In-place topology edits would need explicit clearing, plus checks on retained actor routes. A temporary obstacle mutates the shared graph and must stay on the owner.
* **Wider reads.** With local awareness off, AI keeper/regroup/group need, tall-building search, retreat, call checks and clinic search can consult the roster or wider indexes. Planner grouping, managed shelter entry, service queues, revival, staffing and light have wider branches. Even in local mode, inspect special paths such as `_respond_to_radio` (adjacent garrison), `_seek_revival` (staffing on a visible remembered site), public supplies, home access and live contact trails. Applying one generic visibility cutoff would change decisions.

### Signals crossing neighbourhoods

Distances below are in blocks. Most ranges use clipped squares. These queries can cross district boundaries even when both participants stay still.

| Channel | Records and effects to preserve |
| --- | --- |
| Scent Trail | Contact via attack, bite, extraction, healing or blocked Brain Rot revival can register a tracker. Resolve the live survivor by ID at distance <10. Relocation checks either endpoint. Death clears inbound and outbound links. Reindex rebuilds `scent_trackers`. |
| Scent Death and blood | Radius 5 counts bodies, revivifying subset and standing zombies separately across compartments. NPC scent goals last 45 minutes. Fear/Blood and Diagnosis gate wound/HP information. |
| DNA and NecroNet | Successful extraction copies both skill trees, gives 4 XP and tags to midnight. Player scan stores 81 cells at radius 4. NPC scan excludes seekers and avoids the largest tagged hostile concentration for 120 minutes. Historical feed reports retain the sampled skills independently. |
| Groan, Bellow, flare and gesture | Extended rules traverse spatial buckets at radii 6, 10 and 14. Calls set hearing data, eligible undead get 90-minute leads and wake requests. Gesture relays sight locally for 45 minutes. Preserve offline guards, same-compartment rules and player audibility. |
| Radio and phone | Per-item receiver frequencies and powered intact stations determine reception. Defense calls persist by frequency for 90 minutes. NPC response considers distance up to three. Phone selection can enumerate the whole city and checks handsets, form, standing status and powered mast coverage in each current suburb. |
| UI and narration | Both interface styles depend on local occupants, map state and selected IDs. Classic caches a 3×3 signature. Profiles, animations, departing actors, tooltips, stack options and contacts hold IDs. Binoculars count exterior standing figures in a directional 3×3 or outdoor 7×7, with skyline landmarks out to ten. Minimap art also uses connected footprints and known blocks. `_action_observable` considers origin, destination, remote, audible and targeted effects. Preserve RNG even when formatting is skipped. `log_event` keeps 1,000 events with IDs, actor, action and time. [EventFeed](../scripts/event_feed.gd) deduplicates and groups using these, and links DNA reports by event ID. |

### Single writer, derived views and managed code

[Interface](../scripts/interface.gd) owns ordinary play. [SleepSimulation](../scripts/sleep_simulation.gd) takes exclusive live ownership during threaded recovery on multicore machines. It integrates elapsed wall time with 8 ms slices and publishes progress, events, effects and counters under a mutex. The interface redirects damage and sound signals and reconnects after joining. Sleep reads progress. Rest first deep-copies **all** actors and blocks, then publishes radius-three blocks, current and previously visible actors and the player's trail target at roughly 250 ms intervals. Applying a view reindexes the copy. Structural changes, pause, cancellation, save, load and teardown must respect handoff. Check `game.resting` or published progress while the worker runs. Reading live dictionaries for telemetry would be a race.

[ManagedQueries](../scripts/npc_utility/managed_queries.gd) activates only on eligible recovery ticks with C# available. [NpcQueryKernel](../scripts/NpcQueryKernel.cs) mirrors all cells with 13 integers each, including flags, walls, ruin, fort, fuel deadline, standing compartment counts, first human IDs and staffing. Labs and markers have sorted sets. Local light and retreat use dedicated methods. Wide queries remain available. Dirty cells flush before queries. Fuel expiry is checked against the supplied minute. `execute` marks actor and target before and after mutation. Home changes, skill learning, grasp changes and AP refills have additional invalidation paths. Reindex, recovery start, runtime reset and midnight reset the mirror.

The optional [C# planner](../scripts/NpcPlannerScoring.cs) uses 14-integer actor rows and per-site ordered occupant IDs and wall strength. It indexes actor arrays by ID. Actor metadata depends on form, equipment, inventory and skills. Plans depend on a revision and nearby dirty cells. Site flushes consume pending actor changes on demand. The default on-turn policy avoids this mirror unless forced. Medical choices stay in GDScript. [PlanningBatch](../scripts/npc_utility/planning_batch.gd) supports speculative GDScript scoring, joining read-only jobs before ordered commits. Dirty proximity checks invalidate prepared results (2 blocks, group 5, retreat 8, global-home dependencies more broadly). Worker tuning is a performance decision. Never let timing decide RNG order or action order. Any future bulk mutation bypassing `execute` must account for old and new cells, both actors, indirect references, memory, derived views and pending plans.

## Recommended integration points and risks

These are prospective boundaries for later stages. Stage 0 implements none of them.

1. **Keep a reference configuration.** When introducing a second path, select it at the simulation advance boundary and keep the current fixed-step implementation available. Run identical seeds, input steps and saves through both. Do not overload the existing recovery, narration, awareness, route or managed-planner experiment flags.
2. **Establish conservation before optimizing.** Keep the dense roster and flat persistent blocks as the source of truth. Derive neighbourhood and strategic counts from explicit membership. Account for each actor and item exactly once through movement, death, treatment and changes of simulation level. Never generate an encounter replacement. Verify stable ID, name, form, location, skills, AP, inventory, links, pending timers and memory across a round trip between levels.
3. **Put boundaries around reads first.** Start with `occupants`, `npc_seen_occupants`, `_visible_human`, `query_route`, direct spatial loops and actor lookup. Separate exact target lists from counts and remembered evidence. Define what must be current before local simulation, UI access, a cross-boundary signal or a remote phone query. Test adjacent districts, fort entrances, multi-block buildings and every signal radius. Player discovery alone is insufficient.
4. **Preserve one transaction owner.** Keep detailed active turns in the utility planner. Leave legality, costs, RNG, inventory transfer and combat effects in the existing resolver. Include mutations outside `execute` such as planning goals, observation writes, training, deadlines and marker changes. Future neighbourhood and strategic work must reconcile with that same owner before publication. Never run two writers on an actor during handoff.
5. **Prove time advancement separately.** Any future skipping must identify the next due ticket, AP boundary, midnight, player deadline and externally visible interruption. An exact-step bucket cannot simply be passed over. Rebuild obsolete tickets safely and preserve cursor rotation. `ActionGate.ap_at` only models +1, and byte AP lanes cannot express debt. Test sleep gains, dangerous exhaustion, equal-time events, save mid-recovery, individual RNG draw order and frame cancellation. Reducing empty ticks alone leaves the dominant work intact.
6. **Version persistence deliberately.** Rebuild derived indexes after load and on ownership changes. If future work adds authoritative state that cannot be derived, introduce an explicit version and deterministic v1–3 migration, retaining slot previews and legacy file migration. Check old worlds, missing fields, overflow and invalid references with data-only validation. Compare continuation across midnight, including observation slots, individual item ownership, RNG, routes, messages and next action order.
7. **Measure the transition cost independently.** Instrument rest copy/reindex, publication and wake refresh before changing their design. Compare the same fixtures at the same caps with uncapped, later-day and all-awake controls. Follow the CPU counters with per-branch profiling. The short early-game measurements here apply to this workload and hardware.

## Verification

All 34 existing test scripts below exited 0 and reported no failed checks under headless Godot .NET. The minimap movement run emitted an intermittent shutdown warning about three ObjectDB instances and an error about one resource still in use after all 85 checks passed. One verbose repeat also showed the warning without identifying the resource. Subsequent repeats, including two with the same FPS cap and logging, exited cleanly. This remains an unresolved teardown diagnostic. No existing test or production script was changed.

| Coverage | Scripts in `tests/` (append `_test.gd`) |
| --- | --- |
| Clock, replay, rules and geography | simulation, survival, world, new_world_rules, barricade, fort_rules, free_running, environment_rules, ruin_debt, search, loot_and_trust, encumbrance |
| Identity, AI and population | balance_cohort_metrics, npc_balance, npc_neighborhood, npc_recovery, npc_narration, npc_naming, npc_sex, npc_starting_skills, dna_medical |
| Time, concurrency and acceleration | sleep, threaded_sleep, recovery_budget, parallel_planner, managed_queries, managed_planner, route_cache |
| Persistence and presentation | save_data, save_slots, dashboard_refresh, classic_interface, interface_parity, minimap_movement |

The neighbourhood comparison reported zero differences over 16,398 visibility and 16,400 light checks. Threaded recovery verified 26,947 ordered NPC actions. Managed query and planner tests ran 404 and 972 checks. The 24 benchmark cases passed their invariants. A separate repeat of the 1,000-NPC seed 4815 day produced a byte-identical save and the same 72,719 planner calls and 21,948 NPC actions. A repeated play pair passed the runner's automatic outcome comparison. Repeat timings are excluded from the tables.

## Stage 2 measurements

26 December 2026. The [six uncapped days](../reports/world-simulation-stage-2.jsonl) used the [Stage 1 commands](#stage-1-measurements) and the same Windows NT 10.0.26300, Intel Core i5-13400F (16 logical CPUs), Godot 4.7.2 stable .NET official ed1daf0bf and project 0.2.4 Debug assembly. Each Original Malton run advanced 14,400 steps from 08:00 with a stationary player and natural dormancy. The [probe](../tests/world_simulation_baseline.gd) also audited both population indexes before and after advance and after load, outside the timed phases. The subsequent roster length guard and partial rest view change do not affect the measured day advance.

| Seed | NPCs | Mode | Stage 1 CPU s | Stage 2 CPU s | Wall s | Load ms | Added save bytes | NPC actions |
| ---: | ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 23 | 1,000 | LEGACY | 7.38 | 7.48 | 7.551 | 584 | 17,089 | 20,710 |
| 23 | 1,000 | HYBRID | 7.23 | 7.47 | 7.482 | 592 | 17,089 | 20,710 |
| 4815 | 1,000 | LEGACY | 7.45 | 7.47 | 7.714 | 578 | 17,096 | 21,948 |
| 4815 | 1,000 | HYBRID | 7.56 | 7.48 | 7.645 | 597 | 17,096 | 21,948 |
| 4815 | 4,000 | LEGACY | 30.03 | 30.13 | 30.817 | 905 | 68,911 | 93,295 |
| 4815 | 4,000 | HYBRID | 30.02 | 29.95 | 30.592 | 900 | 68,911 | 93,295 |

The 4,000-NPC day used 29.66 CPU seconds in Stage 0. All six Stage 2 observations fell within 3.3% of their matched Stage 1 CPU times. Godot static memory at the end of advance increased by about 2.0 MiB for 1,000 NPCs and 7.0 MiB for 4,000. At 4,000 NPCs warm load fell from 1,129–1,142 ms to 900–905 ms with direct ID validation replacing a search per actor. With one observation per case these are descriptive differences. No rendered or late-game timing was measured in Stage 2.

Both modes agreed on save bytes. Steps, player AP, RNG state, planner calls, actions, routes, A* searches, AP visits and initial and final censuses matched Stage 1. To compare formats, remove the numeric `significance` fields on NPCs and the top-level `roster_size` with their trailing commas from the compact v4 JSON, then restore `"version":3` without reformatting any numbers. SHA-256 of those UTF-8 bytes matched the corresponding [Stage 1 hashes](../reports/world-simulation-stage-1.jsonl) in all six cases.

An additional migration check loaded the retained seed 4815, 4,000-NPC v3 day save and its v4 counterpart. The v3 evidence identified 606 significant NPCs compared with 1,786 tracked live. Both retained every actor. After 60 further game minutes, both audits were clean. Actor records excluding significance, blocks, events, metrics and RNG agreed, including 100,420 cumulative actions and RNG state `-4548569524931089231`. This is a continuation check separate from the timing table.

## Stage 3 measurements

26 December 2026. The first 27 [raw results](../reports/world-simulation-stage-3.jsonl) contain six LEGACY days, six HYBRID days, nine uncapped HYBRID play and recovery runs, then three repeated 4,000-NPC controls paired with three rendered runs. The final ten rows repeat selected controls after a route correction. The [Stage 0 workload](#reproduction), seeds, natural dormancy, player position and pace caps are unchanged. The [probe](../tests/world_simulation_baseline.gd) now also checks scheduler eligibility and future deadlines at each census, outside the timed interval. All 37 runs passed. Each day includes a fresh load.

Windows NT 10.0.26300, Intel Core i5-13400F (16 logical CPUs), Godot 4.7.2 stable .NET official ed1daf0bf, project 0.2.4 Debug assembly. Rendered runs used the NVIDIA GeForce RTX 4060, driver 610.88, OpenGL Compatibility, 1536×864, VSync off and 60 FPS limit. The process sampler polls about every 25 ms. Treat subsecond CPU times as approximate, especially the very short play cases.

### Uncapped Original Malton day

Each row covers the first run of 14,400 steps from 08:00. The last four columns describe HYBRID. Tickets count all scheduled NPCs including active recovery and downed actors.

| Seed | NPCs | Stage 0 CPU s | LEGACY CPU s | HYBRID CPU s | HYBRID wall s | Tickets start → end | Planner calls | Actions | Load ms |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 4815 | 1,000 | 7.56 | 7.64 | 0.094 | 0.059 | 2 → 1 | 107 | 80 | 585 |
| 4815 | 3,000 | 21.72 | 22.27 | 0.141 | 0.145 | 5 → 5 | 564 | 200 | 715 |
| 4815 | 4,000 | 29.66 | 30.50 | 0.234 | 0.204 | 7 → 6 | 942 | 178 | 783 |
| 23 | 1,000 | 7.33 | 7.31 | 0.109 | 0.090 | 4 → 3 | 453 | 52 | 545 |
| 23 | 3,000 | 21.64 | 22.11 | 0.219 | 0.188 | 9 → 8 | 1,201 | 59 | 700 |
| 23 | 4,000 | 29.17 | 30.17 | 0.250 | 0.238 | 11 → 8 | 1,422 | 195 | 787 |

All six LEGACY runs reproduced Stage 0 steps, player AP, RNG, planner calls, NPC actions, routes, A* searches, AP visits and every original census value. Restoring the version to 4 and removing only the empty `simulation_detail` field reproduced all three corresponding [Stage 2 LEGACY save hashes](../reports/world-simulation-stage-2.jsonl). LEGACY CPU ranged from 0.2% below to 3.4% above Stage 0 in single observations.

**HYBRID temporarily skips distant decisions.** Both seeds began and ended with 49 active blocks out of 10,000. At 4,000 NPCs, decision counts fell from 291,119–292,487 to 942–1,422. A* searches fell from 7,163–7,695 to 26–49. AP still visited 192,048 records in each day, taking about 77 ms. Peak private memory was 179.1–179.2 MiB against 175.3–175.9 MiB in Stage 0. HYBRID saves were 9,968,702 and 9,971,078 bytes for seeds 4815 and 23. All 4,000 NPCs remained in each save.

City outcomes diverge by design. At 4,000 NPCs HYBRID ended with 2,000 standing survivors, 323 standing zombies, 341 or 337 other down undead and 1,336 or 1,340 dormant bodies. Distant midnight rolls still stir bodies, but they cannot stand until active. There were zero deaths and zero barricaded sites compared with 45–56 deaths and 91–98 barricaded sites in Stage 0. The changed RNG stream also changes which bodies stir. These quiet openings measure the cost of active-only simulation. They cannot predict the cost or balance of the future abstract city or of sustained overlapping calls.

### Play, rest and sleep

Wall seconds at seed 4815. Uncapped values use the first run at each size. Play performs six searches. Rest restores 40→50 AP and sleep restores 0→50 AP.

| NPCs | Stage 0 play | HYBRID play | Stage 0 rest | HYBRID rest | Stage 0 sleep | HYBRID sleep |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1,000 | 0.271 | 0.002 | 2.183 | 0.100 | 8.582 | 0.187 |
| 3,000 | 0.802 | 0.003 | 6.370 | 0.125 | 23.837 | 0.296 |
| 4,000 | 1.152 | 0.004 | 9.353 | 0.130 | 32.821 | 0.349 |

Rendered 4,000-NPC runs used fresh headless controls of 0.004, 0.132 and 0.413 wall seconds. Each pair matched on steps, AP, actions, planner calls, route counters, AP visits, RNG, censuses and scheduled counts. Both recovery pairs used managed queries. The rendered recovery worker was enabled.

| Case | Stage 0 wall s | HYBRID wall s | Stage 0 CPU s | HYBRID CPU s | HYBRID p99 ms | HYBRID worst ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Play | 12.004 | 12.003 | 3.63 | 2.34 | 16.79 | 34.58 |
| Rest | 37.652 | 37.622 | 20.38 | 8.70 | 16.72 | 99.30 |
| Sleep | 46.957 | 46.881 | 39.06 | 6.72 | 16.70 | 17.11 |

The 8× rest and 32× sleep caps still govern the player's wait. The first rest interval remained the slowest at 99.30 ms, close to Stage 0's 99.12 ms. The earlier long wake frame did not recur in this one sleep run. No UI or pacing changes were made.

### Reproduction and verification

Use the same `$engine` as in [Reproduction](#reproduction). The commands below produce the raw batches in file order.

```powershell
./godot/tools/world_simulation_baseline.ps1 -GodotPath $engine -Seeds 4815,23 -Cases day -SimulationMode LEGACY
./godot/tools/world_simulation_baseline.ps1 -GodotPath $engine -Seeds 4815,23 -Cases day -SimulationMode HYBRID
./godot/tools/world_simulation_baseline.ps1 -GodotPath $engine -Seeds 4815 -Cases play,rest,sleep -SimulationMode HYBRID
./godot/tools/world_simulation_baseline.ps1 -GodotPath $engine -Seeds 4815 -Populations 4000 -Cases play,rest,sleep,ui-play,ui-rest,ui-sleep -SimulationMode HYBRID
# Repeat controls
./godot/tools/world_simulation_baseline.ps1 -GodotPath $engine -Seeds 4815,23 -Cases day -SimulationMode HYBRID
./godot/tools/world_simulation_baseline.ps1 -GodotPath $engine -Seeds 4815 -Populations 4000 -Cases play,rest,sleep -SimulationMode HYBRID
./godot/tools/world_simulation_baseline.ps1 -GodotPath $engine -Seeds 4815 -Populations 1000 -Cases day -SimulationMode LEGACY
```

The first batches preceded a fix for activation during a Scent Trail move. The ten repeats after the fix matched the corresponding work counters, RNG and censuses. All seven repeated day saves matched their first-run SHA-256 hashes. The repeated HYBRID days at 4,000 NPCs took 0.219 and 0.297 CPU seconds, with wall times of 0.206 and 0.253 seconds. Repeated uncapped sleep took 0.351 seconds. Rendered captures were taken once.

The 34 [Stage 0 regression scripts](#verification), level and registry suites and [active NPC suite](../tests/active_npcs_test.gd) all passed. Full-map HYBRID matched LEGACY across midnight on two seeds. Restricted HYBRID matched its own uninterrupted continuation on ordered decisions, actions, RNG and all parsed save values. The test populated lazy block descriptions on both paths and compared JSON values because loading can format whole numbers in world configuration as decimals. Threaded and foreground HYBRID sleep agreed on 102 ordered actions. The 96-survivor fixture checked that the shared reaction deadline led to at most eight first decisions per step.

## Stage 4 measurements

26 December 2026. All 12 [raw Original Malton runs](../reports/world-simulation-stage-4.jsonl) passed the [existing probe](../tests/world_simulation_baseline.gd). Environment and workload match the headless Stage 3 runs on Windows NT 10.0.26300, Core i5-13400F with 16 logical CPUs, Godot 4.7.2 stable .NET official ed1daf0bf and project 0.2.4 Debug. Each day advances 14,400 steps from 08:00 with natural dormancy and an idle player, then checks a warm load outside the timed interval. The table uses the first HYBRID day for each pair.

| Seed | NPCs | Stage 3 CPU s | Stage 4 CPU s | Wall ms | AP sweep ms | Actions | Save bytes | Load ms |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 4815 | 1,000 | 0.094 | 0.078 | 49 | 4.5 | 80 | 6,424,430 | 599 |
| 4815 | 3,000 | 0.141 | 0.125 | 106 | 14.6 | 122 | 8,967,098 | 784 |
| 4815 | 4,000 | 0.234 | 0.172 | 149 | 20.1 | 243 | 10,239,518 | 796 |
| 23 | 1,000 | 0.109 | 0.109 | 77 | 4.6 | 52 | 6,423,164 | 564 |
| 23 | 3,000 | 0.219 | 0.188 | 158 | 14.3 | 100 | 8,977,190 | 728 |
| 23 | 4,000 | 0.250 | 0.203 | 194 | 20.6 | 332 | 10,241,361 | 796 |

At 4,000 NPCs the HYBRID repeats used 0.156 and 0.219 CPU seconds. Each repeated day reproduced its first save SHA-256. Uncapped sleep from 0 to 50 AP used 0.313 and 0.359 CPU seconds over 15,000 steps. Rendered pacing was outside this headless comparison.

The refill loop still inspected 192,048 actor records per 4,000-NPC day. It skipped writes at the AP cap and used the block cursor for inactive residents below it. The first measured AP sweeps fell from about 77 ms in Stage 3 to 20–21 ms. This counter excludes the midnight pass, which now also settles the refill on blocks with daily work. Total wall time includes both. Distinct inactive streams changed the detailed actions after midnight, so the day comparisons include different work. CPU sampling at roughly 25 ms also limits precision.

With 4,000 NPCs, HYBRID ended with 1,373 and 1,345 dormant bodies, 303 and 332 other down undead, and 324 and 323 standing zombies in seed order. Both runs retained 2,000 standing NPC survivors with no deaths or barricades. Distant decisions remain suspended. These opening days do not measure future neighbourhood activity or long sieges.

The two LEGACY controls used 7.547 CPU seconds at 1,000 NPCs and 30.625 at 4,000 for seed 4815, compared with 7.64 and 30.50 in Stage 3. Their saves grew by exactly 280,000 bytes each across 10,000 blocks. Removing each `last_simulated_step` field and changing version 6 to 5 reproduced the corresponding [Stage 3 save hashes](../reports/world-simulation-stage-3.jsonl). HYBRID saves at 4,000 grew by 270,816 and 270,283 bytes, including differences in the simulated outcomes.

Reproduce in file order using the [original runner and engine path](#reproduction).

```powershell
./godot/tools/world_simulation_baseline.ps1 -GodotPath $engine -Seeds 4815,23 -Cases day -SimulationMode HYBRID
./godot/tools/world_simulation_baseline.ps1 -GodotPath $engine -Seeds 4815,23 -Populations 4000 -Cases day,sleep -SimulationMode HYBRID
./godot/tools/world_simulation_baseline.ps1 -GodotPath $engine -Seeds 4815 -Populations 1000,4000 -Cases day -SimulationMode LEGACY
```

The final 38-script run passed without engine errors. The [deferred block suite](../tests/deferred_blocks_test.gd) passed 82 checks. The existing intermittent minimap teardown error appeared on the first regression pass after all 85 checks succeeded. Threaded sleep agreed with 102 ordered foreground actions.

A separate migration check used the retained v5 HYBRID day save matching the Stage 3 hash for seed 4815 at 4,000 NPCs. All 10,000 clocks initialized at the saved step. AP, tag deadlines, dormancy and ready times matched each saved actor, and RNG state matched the save. Advancing directly after migration and advancing after an immediate v6 save and reload produced identical file hashes after another 14,400 steps. Both population audits passed.

## Stage 5 measurements

26 December 2026. [Raw city runs](../reports/world-simulation-stage-5.jsonl) use Godot 4.7.2 stable .NET official ed1daf0bf, project 0.2.4 Debug, Windows NT 10.0.26300 and a Core i5-13400F with 16 logical CPUs. The [probe](../tests/world_simulation_baseline.gd) retains the Stage 0 headless workload, natural dormancy, idle Private, equal starting numbers, 08:00 start and day-end warm load. HYBRID used radii 3, 5 and 10 with a 15-minute neighbourhood assessment. CPU is process time during advance. Wall and warm load use separate elapsed clocks.

### Original Malton

First HYBRID day per seed and size, 14,400 steps. Rounds count occupied block visits with available participants, including follow-ups and visits that commit nothing. Collective actions count commands and purchases during those visits. Total actions include detailed turns. Planner calls count detailed decisions only.

| Seed | NPCs | Stage 4 CPU s | Stage 5 CPU s | Wall ms | Planner calls | Rounds | Collective actions | Total actions | Save bytes | Load ms |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 4815 | 1,000 | 0.078 | 0.453 | 426 | 126 | 2,614 | 362 | 459 | 6,425,535 | 1,310 |
| 4815 | 3,000 | 0.125 | 1.000 | 1,001 | 830 | 5,134 | 1,080 | 1,443 | 8,969,342 | 1,654 |
| 4815 | 4,000 | 0.172 | 1.188 | 1,308 | 821 | 6,196 | 1,690 | 2,031 | 10,242,535 | 1,779 |
| 23 | 1,000 | 0.109 | 0.406 | 384 | 415 | 2,199 | 213 | 336 | 6,424,034 | 1,290 |
| 23 | 3,000 | 0.188 | 1.063 | 1,048 | 1,434 | 5,257 | 1,136 | 1,506 | 8,973,033 | 1,580 |
| 23 | 4,000 | 0.203 | 1.250 | 1,269 | 1,312 | 6,492 | 1,369 | 1,788 | 10,246,164 | 1,802 |

At 4,000 NPCs, repeated HYBRID days used 1.156 and 1.188 CPU seconds in seed order. Both repeats reproduced their first save byte for byte. Uncapped sleep from 0 to 50 AP took 1.781 and 1.703 CPU seconds over 15,000 steps. Stage 4 used 0.313 and 0.359 seconds with neighbourhood decisions suspended. The Stage 5 days recorded three deaths and zero deaths respectively. Both ended with no barricades, powered buildings, revivals or ruins. The 1,000-NPC seed 4815 day ended with one barricaded building. Starting supplies and unlocks limit maintenance. The sparse opening and suspended strategic decisions limit conclusions about city balance.

**Timing caveat.** The first two LEGACY controls ran before a session interruption. They used 7.688 and 30.875 CPU seconds at 1,000 and 4,000 NPCs, close to Stage 4's 7.547 and 30.625. The subsequent HYBRID runs and repeated LEGACY controls ran in the resumed session. The controls then used 15.078 and 59.594 CPU seconds. The 4,000-NPC LEGACY warm load increased from 909 to 2,052 ms. No cause was established. Compare modes within a session. Changes in host speed and changes in work both affect comparisons across stages.

Both pairs of seed 4815 LEGACY controls produced the same saves, with 21,948 and 93,295 actions. Each grew 24 bytes from Stage 4. Removing the empty `neighbourhood_work` field and changing version 7 to 6 reproduced both archived hashes. All 14 runs passed step, AP, route, population, spatial and ticket checks, including load checks on day runs. No rendered pacing, long campaigns or citywide strategic simulation were measured.

A separate continuation check loaded the retained [Stage 4](../reports/world-simulation-stage-4.jsonl) 4,000-NPC HYBRID day save for seed 4815, verified by its SHA-256. Migration started at step 19,200 with zero queued block rounds. At step 19,357 a v7 reload restored all 56 pending blocks. Another 14,400 steps, uninterrupted versus split into 7, 9,993, 40 and 4,360 steps after reload, passed both population audits. The resulting saves were byte-identical with SHA-256 `4909234c088080c0de6bdb3c76dcad41fb59662fc46a84270ba5e7aadd0198ab`.

### Paired neighbourhood scenarios

The [comparison script](../tests/neighbourhood_comparison.gd) uses [controlled fixtures](../tests/neighbourhood_fixture.gd) on a 16×16 street grid. Every pair uses the same world seed, loadouts, skills, injuries, positions and initial RNG. The test block is at (8, 5) and the player stays at (0, 0). Only the player's block is ACTIVE in HYBRID. The other sites are NEIGHBOURHOOD. Each scenario runs for 90 minutes on 24 fixed seeds. LEGACY runs the full utility planner. All 120 final HYBRID cases made zero detailed turns. The fixture rechecks legality, AP and cooldowns at every command and audits population after advancement. Instrumented scenario timings include this overhead.

The [initial pilot](../reports/world-simulation-stage-5-initial.jsonl) allowed one action per ready resident per 15-minute assessment. The [tuned results](../reports/world-simulation-stage-5-final.jsonl) include sparse follow-up rounds, medical priority, shared target selection and staggered pounding. All 120 detailed outcomes repeated across the two batches after excluding time. The same cohort informed tuning and evaluation, so the results describe these fixtures only.

| Scenario | Mean attacks, detailed / pilot / tuned | Mean deaths, detailed / pilot / tuned | Mean AP spent, detailed / tuned | Main outcome at minute 90 |
| --- | ---: | ---: | ---: | --- |
| Defended hospital | 172.92 / 0 / 207.96 | 1.83 / 0 / 2.33 | 263.42 / 277.75 | Three defenders, power and a strength-7 wall face four zombies. Mean remaining defenders fell from 1.17 detailed to 0.71 tuned. Power survived in 16/24 and 18/24 runs respectively. |
| Breached safehouse | 132.75 / 27 / 127.96 | 2.46 / 0 / 2.50 | 246.71 / 195.29 | Two defenders face one indoor and two outdoor zombies. Both modes ended with the warehouse ruined in 24/24 runs. The pilot never ruined it. |
| Revive point | 0 / 0 / 0 | 0 / 0 / 0 | 68.21 / 25.00 | One technician, two seekers and one syringe produced two samples and one revival in each run. Both modes ended at 75 total human HP. |
| Ruined building | 0 / 0 / 0 | 0 / 0 / 0 | 15.33 / 15.54 | One equipped builder powered and repaired a dark two-day bank ruin. Mean wall strength rose from 3 in the pilot to 10, matching detailed play. |
| Mixed occupants | 117.83 / 27.54 / 120.21 | 3.83 / 0.38 / 3.88 | 244.25 / 187.63 | Three survivors and two zombies with Infectious Bite shared an office. Mean human HP was 12.67 detailed and 4.92 tuned. Ruins occurred in 13/24 and 15/24 runs. |

The pilot was especially slow at sustained work. One-minute mutual-combat responses and three-minute work rounds brought mean attack counts within 4% of detailed play for the breached safehouse and mixed office. The hospital still saw 20.3% more attacks and 0.50 additional deaths on average. Its building was ruined in only 1/24 tuned runs against 4/24 detailed. The collective model does less travel after work ends. At the revive point the detailed technician and patients made 55.2 moves on average against 12 collective moves. Movement and recovery timing explain much of the AP gap there. No damage, odds, costs or loot tables were adjusted. The automated cohort checks flag attack deviations above 30% or mean death differences above one in combat cases and check the revival and repair endpoints.

### Reproduction

Use the [Stage 0 engine and runner setup](#reproduction). The LEGACY command ran twice, once before and once after the HYBRID batches. The comparison script prints one JSON row per case and a mean per cohort. The pilot captures the earlier implementation. The current script reproduces the tuned policy.

```powershell
./godot/tools/world_simulation_baseline.ps1 -GodotPath $engine -Seeds 4815 -Populations 1000,4000 -Cases day -SimulationMode LEGACY
./godot/tools/world_simulation_baseline.ps1 -GodotPath $engine -Seeds 4815,23 -Cases day -SimulationMode HYBRID
./godot/tools/world_simulation_baseline.ps1 -GodotPath $engine -Seeds 4815,23 -Populations 4000 -Cases day,sleep -SimulationMode HYBRID
$console = $engine.Replace('.exe','_console.exe')
& $console --headless --path godot --audio-driver Dummy --script res://tests/neighbourhood_test.gd
& $console --headless --path godot --audio-driver Dummy --script res://tests/neighbourhood_comparison.gd |
    Where-Object { $_.StartsWith('{') } | Set-Content -Encoding utf8 godot/.runtime/neighbourhood-results.jsonl
```

## Stage 6 measurements

26 December 2026. The [city runs](../reports/world-simulation-stage-6.jsonl) use the [Stage 0 procedure](#reproduction) on Windows NT 10.0.26300, Intel Core i5-13400F, 16 logical CPUs, Godot 4.7.2 stable .NET official ed1daf0bf and project 0.2.4 Debug. All runs are headless with dummy audio. Original Malton starts at 08:00 with natural dormancy, equal survivor and zombie counts and a stationary, targetable Private. HYBRID uses radii 3, 5 and 10, a 15-minute neighbourhood interval and a 120-minute strategic interval. The process CPU interval excludes world setup, the final census, saving and loading.

### Opening day

First HYBRID run for each seed and size, 14,400 clock steps. Planner calls cover active utility decisions. Strategic rounds count blocks with eligible participants, including follow-ups. Strategic actions include purchases. Crossings count committed strategic NPC walks across suburb boundaries, including repeat trips. Total actions cover all three levels.

| Seed | NPCs | Stage 0 CPU s | Stage 6 CPU s | Wall s | Planner calls | Strategic rounds | Strategic actions | Crossings | Total actions | Save bytes | Load ms |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 4815 | 1,000 | 7.5625 | 3.7344 | 3.726 | 126 | 14,474 | 12,550 | 277 | 13,073 | 6,543,882 | 1,278 |
| 4815 | 3,000 | 21.7188 | 10.2031 | 10.409 | 830 | 36,439 | 37,299 | 811 | 38,782 | 9,217,468 | 1,733 |
| 4815 | 4,000 | 29.6563 | 13.8906 | 13.968 | 821 | 46,949 | 52,781 | 950 | 55,054 | 10,557,936 | 1,873 |
| 23 | 1,000 | 7.3281 | 3.7656 | 3.763 | 415 | 14,743 | 12,770 | 300 | 13,154 | 6,540,672 | 1,364 |
| 23 | 3,000 | 21.6406 | 9.9531 | 10.264 | 1,434 | 36,597 | 37,547 | 830 | 39,170 | 9,217,151 | 1,695 |
| 23 | 4,000 | 29.1719 | 13.0625 | 13.356 | 1,312 | 47,231 | 52,600 | 1,087 | 54,657 | 10,555,749 | 1,894 |

**Timing caveat.** As in the second Stage 5 session, the same LEGACY work was much slower than at Stage 0. Seed 4815 used 14.469 and 59.078 CPU seconds at 1,000 and 4,000 NPCs. The controls matched the original 21,948 and 93,295 actions and 72,719 and 291,119 planner calls. Each LEGACY save grew 20 bytes from Stage 5. Removing the empty `strategic_work` field and reverting the version number reproduced both archived Stage 5 hashes. The cause of the timing difference remains unknown. At 4,000 NPCs the first HYBRID day used 76.5% less CPU than the same-session LEGACY control for seed 4815. Sampled peak private memory was 196.4 MiB versus 198.3 MiB in that control and 175.3 MiB at Stage 0.

### Population and buildings at 4,000 NPCs

| Seed | Mode | Humans | Zombies | Dormant | Down undead | Deaths | Closed | Barricaded | Generators | Powered |
| ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 4815 | Stage 0 | 1,994 | 659 | 1,316 | 31 | 56 | 1,746 | 91 | 98 | 74 |
| 4815 | Stage 6 HYBRID | 1,996 | 626 | 1,375 | 3 | 22 | 2,817 | 48 | 90 | 54 |
| 23 | Stage 0 | 1,995 | 623 | 1,355 | 27 | 45 | 1,675 | 97 | 99 | 85 |
| 23 | Stage 6 HYBRID | 1,997 | 657 | 1,344 | 2 | 18 | 2,782 | 46 | 74 | 47 |

No revivals or structural ruins occurred in these opening days. The two Stage 5 HYBRID days used only 1.188 and 1.250 CPU seconds while strategic decisions were suspended. Both ended with zero powered sites and zero barricades. Stage 6 restores distant work, with fewer deaths and barricades and more closed doors than the original simulation. Different AP spending, travel cadence and independent rolls limit balance comparisons. A conserved roster does not imply matching outcomes.

Summing the 100 regional snapshots after each 4,000-NPC HYBRID reload reproduced all seven registry buckets, seekers, 10,000 blocks, 5,469 buildings and the benchmark's barricade, generator, power and ransack counts. The two cities had 1,480 and 1,469 occupied shelter blocks in seed order. Neither had a standing NPC with Lab Experience or a powered lab at the end of the day. The controlled revival fixture supplies a trained technician to exercise that path.

### Repetition and recovery

All 12 headless runs passed their step, AP, route, population, occupancy and scheduler checks. Day saves also passed warm-load checks. Repeating the 4,000-NPC HYBRID days took 13.516 and 13.422 CPU seconds in seed order. Both repeats matched their first save byte for byte. The two uncapped 0→50 AP sleeps took 15.219 and 15.250 CPU seconds, or 15.820 and 15.753 wall seconds. The corresponding Stage 0 seed 4815 sleep took 32.188 CPU and 32.821 wall seconds. No matching Stage 0 sleep exists for seed 23. Rendered pacing, UI transition stalls and late-campaign throughput were not measured in Stage 6.

The [strategic suite](../tests/strategic_test.gd) advanced a seeded 23×13 city for 21 days. All 50 NPCs retained their identity, a single location and correct ownership at each daily audit. There were 11,402 strategic actions and 1,248 strategic crossings. The final census was 10 standing survivors and 40 standing zombies, including eight seekers. All 27 initially dormant bodies had stirred. This small, deliberately populated grid exercises conservation and deadlines. Its density differs from Original Malton.

The [Stage 5 scenarios](../tests/neighbourhood_comparison.gd) reproduced all 240 [archived outcomes](../reports/world-simulation-stage-5-final.jsonl) after excluding elapsed time. A separate migration probe loaded the archived v7 HYBRID seed 4815 day with 4,000 NPCs and SHA-256 `dd5d2f9297bf1f9b43c8567a214fef08daf45eaf1fce6c5751866837f962195e`. It started at step 19,200 with no strategic follow-ups. After 157 more steps, v8 restored all 64 pending strategic sites. A further day in one call versus 7, 9,993, 40 and 4,360 steps on the reloaded copy passed both population audits and yielded identical saves with SHA-256 `91edf282225cc8f89a8418b5ef89bd186bc9e783af157d92ea16d8c098070029`.

### Reproduction

Use the [Stage 0 setup](#reproduction) from the repository root. The three benchmark batches produced the 12 rows in order.

```powershell
./godot/tools/world_simulation_baseline.ps1 -GodotPath $engine -SimulationMode LEGACY -Seeds 4815 -Populations 1000,4000 -Cases day
./godot/tools/world_simulation_baseline.ps1 -GodotPath $engine -SimulationMode HYBRID -Seeds 4815,23 -Cases day
./godot/tools/world_simulation_baseline.ps1 -GodotPath $engine -SimulationMode HYBRID -Seeds 4815,23 -Populations 4000 -Cases day,sleep
$console = $engine.Replace('.exe','_console.exe')
& $console --headless --path godot --audio-driver Dummy --script res://tests/strategic_test.gd
& $console --headless --path godot --audio-driver Dummy --script res://tests/neighbourhood_comparison.gd
```

## Stage 7 measurements

26 December 2026. The [Original Malton runs](../reports/world-simulation-stage-7.jsonl) use the [Stage 0 procedure](#reproduction), Windows, Intel Core i5-13400F, 16 logical CPUs, Godot 4.7.2 stable .NET official ed1daf0bf and project 0.2.4 Debug. Headless with dummy audio, natural dormancy, equal survivor and zombie counts, stationary Private at 08:00. The HYBRID radii are 3, 5 and 10 and the intervals are 15 and 120 minutes. Timing excludes setup, diagnostics, save and load.

### Matched opening days

First HYBRID observation per population and seed for 14,400 steps. Actions include all three levels. Crossings count successful strategic walks.

| Seed | NPCs | Stage 0 CPU s | Stage 6 CPU s | Stage 7 CPU s | Wall s | Planner calls | Strategic actions | Crossings | Actions | Save bytes | Load ms |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 4815 | 1,000 | 7.5625 | 3.7344 | 3.6406 | 3.775 | 133 | 12,652 | 279 | 13,206 | 6,544,625 | 1,367 |
| 4815 | 3,000 | 21.7188 | 10.2031 | 10.1563 | 10.588 | 721 | 37,224 | 796 | 38,652 | 9,219,576 | 1,763 |
| 4815 | 4,000 | 29.6563 | 13.8906 | 13.8750 | 14.398 | 927 | 52,666 | 923 | 55,095 | 10,560,954 | 1,926 |
| 23 | 1,000 | 7.3281 | 3.7656 | 3.9375 | 3.984 | 442 | 12,850 | 300 | 13,204 | 6,541,620 | 1,398 |
| 23 | 3,000 | 21.6406 | 9.9531 | 10.2969 | 10.618 | 1,578 | 37,530 | 836 | 39,327 | 9,220,456 | 1,760 |
| 23 | 4,000 | 29.1719 | 13.0625 | 14.0156 | 14.411 | 1,334 | 52,750 | 1,077 | 54,523 | 10,556,604 | 1,895 |

At 4,000 NPCs the first days used 53.2% and 52.0% less CPU than Stage 0, respectively. Against Stage 6 the differences were −0.1% and +7.3%. Sampled peak private memory was 197.4 and 196.2 MiB. The [Stage 6 timing caveat](#opening-day) still applies.

| Seed | Humans | Zombies | Dormant | Down undead | Deaths | Closed | Barricaded | Generators | Powered |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 4815 | 1,998 | 626 | 1,374 | 2 | 19 | 2,865 | 48 | 90 | 55 |
| 23 | 1,997 | 653 | 1,348 | 2 | 18 | 2,783 | 47 | 75 | 48 |

The player is included in the city benchmark. The suburb reports count NPCs only. Neither opening day produced a revival or a ruin. Both runs still had fewer deaths, fewer barricades and more closed doors than Stage 0. The [Stage 6 results](#population-and-buildings-at-4000-npcs) show a similar gap.

### Repetition, fallback and save migration

All 11 headless cases passed the runner's invariants. Both 4,000-NPC repeats reproduced the full save hash for their seed, using 14.125 and 13.656 CPU seconds. Uncapped 0→50 AP sleep took 16.203 and 16.359 CPU seconds, or 16.771 and 16.774 wall seconds. Stage 6 recorded 15.219 and 15.250 CPU seconds. The Stage 0 seed 4815 sleep took 32.188 CPU seconds. These runs do not measure rendered pacing or UI stalls.

The same-session LEGACY control for 4,000 NPCs, seed 4815, used 64.016 CPU seconds and 65.927 wall seconds. Its 291,119 planner calls, 93,295 actions and final RNG matched Stage 6. Removing the three optional building stamps and reverting the version number reproduced the archived v8 SHA-256 `60e04fb3e11d0915db57df194a8282f06bd6ddce2a68c2b87db94debda1081d2`. The v9 file grew 171 bytes. For this seed the first HYBRID day used 78.3% less CPU than the same-session control. Host timing still differs substantially from Stage 0.

A migration probe loaded the retained Stage 6 v8 HYBRID day save for seed 4815 and 4,000 NPCs, SHA-256 `65c58fb52d11e9d0796e5c697b96c9ead2816c2f7f16d66852b0f8e8c2b94346`. All three new stamps were absent. After 157 more steps a v9 reload retained 45 pending strategic sites. One full day versus 7, 9,993, 40 and 4,360 steps after reload produced identical saves, SHA-256 `818b1b5829f0d590e380bcd492a501bd6fe15907f4526024fb4371a9d72d727a`. Both population audits passed.

### Controlled suburb outcomes

The [suburb suite](../tests/suburb_conditions_test.gd) runs the same seeded challenges under both schedulers. The [ten reports](../reports/world-simulation-stage-7-scenarios.jsonl) include the action counts and complete suburb measurements at each checkpoint. These fixtures give existing actors specific skills, AP, equipment or delays to isolate the decisions. They cannot estimate the frequency of these conditions in natural play.

| Scenario | Evidence at both levels |
| --- | --- |
| Green defence | A builder reinforced the strength-6 entrance, returned by roof and raised the hospital above 10. The non-runner kept a VSB entry. After renewed damage the builder restored it again. A separate staffed hospital went from GREEN to YELLOW under a small attack and held. |
| Collapse | Five attackers converged on light. A wounded defender fell after the breach. Generator destruction preceded five ransacks and ruin. Structural condition fell from 1 to 0. |
| Grey abandonment | A hunter left a ruined hospital and crossed to visible light. A seeker and dormant body remained. Danger dropped to zero with two ruins and 12 AP of repair debt still present. |
| Reclamation | One worker arrived from outside the suburb, spent 4 and 3 AP on the hospital and lab, used a generator and fuel and retained the toolbox. Both buildings became functional. |
| Renewed pressure | Three hunters crossed into the recovering suburb. The classification went from GREEN to RED while structural condition stayed at 1. The group then attacked the wall. |

The [paired neighbourhood comparison](../tests/neighbourhood_comparison.gd) passed all five cohort bounds across 240 runs. The mixed office now averaged 120.38 collective attacks and 3.88 deaths against 117.83 and 3.83 detailed. The defended hospital still averaged 207.96 and 2.33 against 172.92 and 1.83 detailed. The [strategic suite](../tests/strategic_test.gd) recorded 11,119 strategic actions and 1,280 crossings over 21 days on its 23×13 grid. All 50 identities were retained.

### Suburb reports over ten days

The [daily city summaries](../reports/world-simulation-stage-7-suburbs.jsonl) come from loading both 4,000-NPC HYBRID day saves and advancing seed 4815 by nine more days. Each 08:00 report reconciled all seven registry buckets, all 4,000 NPCs, 100 suburbs, 10,000 blocks and 5,469 buildings. The daily snapshot calculation took 153–185 ms for all 100 suburbs, excluding JSON output and the full population audit. These are diagnostic timings, outside the benchmark interval. The counts below are observations of one trajectory. They are not distribution targets.

| Seed | Day | GREEN | YELLOW | ORANGE | RED | GREY | Held safehouses | Ruins | Constructors | Ransackers |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 4815 | 1 | 8 | 70 | 22 | 0 | 0 | 1,295 | 0 | 0 | 0 |
| 4815 | 3 | 6 | 39 | 51 | 4 | 0 | 1,243 | 0 | 0 | 0 |
| 4815 | 7 | 7 | 27 | 42 | 24 | 0 | 1,140 | 0 | 0 | 0 |
| 4815 | 9 | 2 | 31 | 36 | 31 | 0 | 1,112 | 7 | 0 | 2 |
| 4815 | 10 | 2 | 35 | 26 | 37 | 0 | 1,093 | 10 | 1 | 3 |
| 23 | 1 | 3 | 65 | 32 | 0 | 0 | 1,275 | 0 | 0 | 0 |

By day 10, 1,498 NPC survivors remained standing. The ten ruins required 17 AP of structural repairs in total. The only standing constructor also had Free Running and a toolbox. The five standing technicians carried no syringes. None of the ten daily snapshots showed an accessible strength-10 entry, a connected refuge or a GREY suburb. A checkpoint cannot rule out short-lived changes between samples. The controlled cases show what is possible with trained actors. Longer independent cohorts are still needed to measure how often a normal opening produces sustained networks and recovery.

### Stage 7 reproduction

Use the engine path and imported Debug build from [Stage 0](#reproduction). The [runner](../tools/world_simulation_baseline.ps1) prints its output path. The [report script](../tests/suburb_report.gd) accepts a save path or a numeric seed for a new default-population Malton world. The last argument gives additional days. It prints one JSON object per suburb followed by a city summary at each checkpoint and leaves the input save untouched.

```powershell
./godot/tools/world_simulation_baseline.ps1 -GodotPath $engine -SimulationMode HYBRID -Seeds 4815,23 -Cases day
./godot/tools/world_simulation_baseline.ps1 -GodotPath $engine -SimulationMode HYBRID -Seeds 4815,23 -Populations 4000 -Cases day,sleep
./godot/tools/world_simulation_baseline.ps1 -GodotPath $engine -SimulationMode LEGACY -Seeds 4815 -Populations 4000 -Cases day
$console = $engine.Replace('.exe','_console.exe')
& $console --headless --path godot --audio-driver Dummy --script res://tests/suburb_conditions_test.gd
& $console --headless --path godot --audio-driver Dummy --script res://tests/neighbourhood_comparison.gd
# Set $batch to the first HYBRID summary file path, including its .jsonl suffix.
$stem = (Resolve-Path -LiteralPath $batch).Path -replace '\.jsonl$', ''
foreach ($seed in 4815,23) {
    $save = Join-Path "${stem}_${seed}_4000_day" 'Malton Reborn/baseline.json'
    $days = if ($seed -eq 4815) { 9 } else { 0 }
    & $console --headless --path godot --audio-driver Dummy --script res://tests/suburb_report.gd -- $save $days
}
```

### Stage 7 starting XP study

26 December 2026 · [Findings and interpretation](starting-xp-balance.md) · [Daily city observations](../reports/starting-xp-daily.csv) · [Final occupation data](../reports/starting-xp-occupations.csv) · [Reclamation observations](../reports/starting-xp-reclamation.jsonl)

Same Windows 10.0.26300 host, Core i5-13400F, 16 logical processors, Godot 4.7.2 stable .NET `ed1daf0bf`, Debug build and headless dummy audio as Stage 7. Concurrent headless processes recorded individual action and skill ledgers and a daily census. Their elapsed times are unsuitable for CPU or pacing comparisons. The Stage 7 runtime measurements above still apply.

The normal HYBRID opening reproduced all 14 overlapping census fields on the ten seed 4815 checkpoints and the seed 23 day-one checkpoint. Day one of seed 4815 again took 55,095 HYBRID and 93,295 LEGACY NPC actions with matching final RNG states in each mode. Two HYBRID trials initially stopped when the targetable player died. The test ledger now counts those deaths and excludes the player from the NPC cohort. Both replacements matched all completed days of the interrupted runs. Five extra one-day repeats of seed 4815 matched all recorded fields.

For reproduction from the repository root use the imported project and engine path from [Stage 0](#reproduction). The runner uses an isolated Godot profile per process. The Python 3.9+ reducer checks matching rosters, world RNG at entry, recipients and daily accounts. It accepts repeated trial directories only when overlapping observations agree. The full actor ledgers stay under the ignored `godot/.runtime` directory.

```powershell
$legacy = ./godot/tools/starting_xp_trials.ps1 -GodotPath $engine -Mode LEGACY
$hybrid = ./godot/tools/starting_xp_trials.ps1 -GodotPath $engine -Mode HYBRID -Policies control,random100,random200,priority,specialists,specialists_syringe
$folders = @($legacy[0], $hybrid[0]) -replace '^Trial directory ', ''
python godot/tools/summarize_starting_xp.py @folders
$console = $engine.Replace('.exe','_console.exe')
& $console --headless --path godot --audio-driver Dummy --script res://tests/starting_xp_test.gd
& $console --headless --path godot --audio-driver Dummy --script res://tests/starting_xp_reclamation.gd |
    Where-Object { $_.StartsWith('{') } | Set-Content -Encoding utf8NoBOM godot/reports/starting-xp-reclamation.jsonl
```

### Staggered experience study

27 December 2026 · [Analysis](experienced-city-balance.md) · [Daily cities](../reports/experienced-city-daily.csv) · [Cohorts](../reports/experienced-city-cohorts.csv) · [Weapons](../reports/experienced-city-weapons.csv)

Same Stage 7 headless environment, Windows NT 10.0.26300, Core i5-13400F, Godot 4.7.2 stable .NET `ed1daf0bf`, Debug assembly, dummy audio. A stationary targetable Private, natural dormancy, original geography and 4,000 NPCs were retained. Parallel instrumented processes served as balance trials only. Their elapsed time includes observations and contention and cannot be compared with the Stage 0 CPU baseline.

The 60 fresh city days and 30 supplied specialist control days matched the [previous study](#stage-7-starting-xp-study) on opening and end-of-day RNG, actions, queue, marker population, injections, held shelters, pairs and ruins. The medical controls were repeated after adding the extractor drop counter. All overlapping fields matched. The [reducer](../tools/summarize_experienced_city.py) checks opening splits and costs, attacks, XP, service checks, queues and standing populations. Original ledgers stay under `godot/.runtime`.

From the repository root use the engine path and imported Debug build in [Stage 0](#reproduction). Each batch prints the directory containing its per-city ledgers.

```powershell
$legacy = ./godot/tools/starting_xp_trials.ps1 -GodotPath $engine -Mode LEGACY -Policies fresh,mixed
$hybrid = ./godot/tools/starting_xp_trials.ps1 -GodotPath $engine -Mode HYBRID -Policies fresh,mixed,survivors,fresh_hunt,fresh_whack,mixed_whack,stock,stock_keep,stock_routes,stock_both
$folders = @($legacy[0], $hybrid[0]) -replace '^Trial directory ', ''
python godot/tools/summarize_experienced_city.py @folders
$console = $engine.Replace('.exe','_console.exe')
& $console --headless --path godot --audio-driver Dummy --script res://tests/experienced_city_test.gd
```

### Balance handoff for later stages

27 December 2026 · [Open work and suggested comparisons](world-simulation-balance.md). The two studies above use the same three seeds. Repeated control trajectories are useful for checking reproducibility. Count each seed once when assessing variation across cities. Both studies report whole-city outcomes. To attribute changes to the strategic scheduler, follow actors through complete tasks, record the level of each action and keep a separate group that stays strategic throughout.

This documentation pass changes no runtime behaviour and introduces no new performance measurement. Compare future scheduler changes with the [Stage 7 runs](../reports/world-simulation-stage-7.jsonl) using the [original timing procedure](#reproduction) and profile long or congested campaigns separately.

## Stage 8 measurements

27 December 2026 · [Raw results](../reports/world-simulation-stage-8.jsonl) · [Design](world-simulation-design.md#stage-8--coordinated-world-events) · [Event tests](../tests/world_events_test.gd)

All 11 cases passed on Windows, Intel Core i5-13400F, 16 logical CPUs, Godot 4.7.2 stable .NET official ed1daf0bf and the existing project 0.2.4 Debug build. The [Stage 0 workload](#reproduction) uses Original Malton, natural dormancy, equal starting sides, a stationary Private, headless rendering and dummy audio. HYBRID used radii 3/5/10, 15-minute neighbourhood and 120-minute strategic assessments with 15-minute event reviews. Process CPU and wall time exclude setup, census, save and load. The [probe](../tests/world_simulation_baseline.gd) now checks live assignments on reload and reports event counts.

### Opening days and recovery

First HYBRID observation at each seed and population, 14,400 steps. Actions include all levels. Live events are counted at the end of the day.

| Seed | NPCs | Stage 0 CPU s | Stage 7 CPU s | Stage 8 CPU s | Wall s | Planner calls | Strategic actions | Crossings | Actions | Live events | Save bytes | Load ms |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 4815 | 1,000 | 7.5625 | 3.6406 | 2.0000 | 1.977 | 133 | 12,650 | 286 | 13,207 | 2 | 6,545,331 | 629 |
| 4815 | 3,000 | 21.7188 | 10.1563 | 10.7813 | 11.214 | 718 | 37,214 | 880 | 38,661 | 26 | 9,210,232 | 1,720 |
| 4815 | 4,000 | 29.6563 | 13.8750 | 9.7188 | 9.944 | 927 | 51,952 | 1,009 | 54,384 | 30 | 10,536,126 | 870 |
| 23 | 1,000 | 7.3281 | 3.9375 | 4.0938 | 4.168 | 442 | 12,905 | 304 | 13,261 | 1 | 6,541,008 | 1,348 |
| 23 | 3,000 | 21.6406 | 10.2969 | 10.9531 | 11.380 | 1,578 | 38,304 | 951 | 40,105 | 16 | 9,212,606 | 1,701 |
| 23 | 4,000 | 29.1719 | 14.0156 | 9.0000 | 9.207 | 1,334 | 53,101 | 1,263 | 54,826 | 24 | 10,541,044 | 1,003 |

The repeated 4,000-NPC days took 7.641 and 7.422 CPU seconds and reproduced the complete save hashes for seeds 4815 and 23 respectively. Sampled peak private memory in the first pair was 197.1 and 198.7 MiB. Uncapped 0→50 AP sleep took 8.828 and 8.641 CPU seconds, or 8.824 and 8.725 wall seconds. These runs exclude rendered pacing, frame stalls and late-game congestion.

The same-session LEGACY control at 4,000 NPCs on seed 4815 used 37.984 CPU seconds and 38.811 wall seconds. Its 291,119 planner calls, 93,295 actions and final RNG agree with Stage 7. Removing the empty event manager and reverting the version number reproduced the retained v9 save exactly. The new metadata added 43 bytes. This same workload took 64.016 CPU seconds in Stage 7. Even within Stage 8 both 3,000-NPC cases took longer than the 4,000-NPC cases. The variability limits conclusions about incremental overhead. The event-enabled runs retain a substantial cost advantage over citywide utility turns on these openings.

### Event evidence and limits

| Seed at 4,000 | Roaming | Building siege | Mall siege | Dispersal | Evacuation or migration | Safehouse | Deaths | Barricaded | Powered |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 4815 | 53 | 160 | 7 | 136 | 90 | 99 | 24 | 35 | 43 |
| 23 | 59 | 150 | 12 | 136 | 75 | 80 | 29 | 36 | 38 |

The first six columns after seed count entries into an activity, including changes of objective or type on the same ID. A siege can therefore contribute to several columns. Deaths cover all levels. Barricades and power are final block counts. Stage 7 recorded 19 and 18 deaths, 48 and 47 barricaded sites and 55 and 48 powered sites in the same two cities. Neither Stage 8 opening produced a structural ruin or revival. Calls, reclamation, lab restoration and revive point work occurred in controlled tests. Their frequency and sustainability in established cities remain open questions.

A retained HYBRID v9 day save with 4,000 NPCs and seed 4815 (SHA-256 `ec7afc63a1ba11aaa4569e38e54719b09dcadaecf2a5f2899f932aebdaf45e77`) loaded without invented events. After 1,577 steps a v10 reload restored 52 live events. One further day versus 7, 9,993, 40 and 4,360 steps after reload yielded identical saves (`58d62991b7d9147187b5723aa63bd34f3e34d329b28dab528945d797a905ffb0`). Both population audits passed.

### Stage 8 reproduction

Use the existing imported Debug project and engine path from [Stage 0](#reproduction). Run these batches sequentially. The raw file concatenates them in this order.

```powershell
./godot/tools/world_simulation_baseline.ps1 -GodotPath $engine -SimulationMode HYBRID -Seeds 4815,23 -Populations 4000 -Cases day
./godot/tools/world_simulation_baseline.ps1 -GodotPath $engine -SimulationMode HYBRID -Seeds 4815,23 -Populations 4000 -Cases day,sleep
./godot/tools/world_simulation_baseline.ps1 -GodotPath $engine -SimulationMode HYBRID -Seeds 4815,23 -Populations 1000,3000 -Cases day
./godot/tools/world_simulation_baseline.ps1 -GodotPath $engine -SimulationMode LEGACY -Seeds 4815 -Populations 4000 -Cases day
$console = $engine.Replace('.exe','_console.exe')
& $console --headless --path godot --audio-driver Dummy --script res://tests/world_events_test.gd
& $console --headless --path godot --audio-driver Dummy --script res://tests/neighbourhood_comparison.gd
```

## Stage 9 measurements

27 December 2026 · [Raw results](../reports/world-simulation-stage-9.jsonl) · [Clock design](world-simulation-design.md#stage-9--deadline-aware-advancement) · [Controlled comparisons](../tests/deadline_clock_test.gd)

Windows, Core i5-13400F, 16 logical CPUs, Godot 4.7.2 stable .NET official ed1daf0bf, project 0.2.4 Debug. These runs use the [Stage 0 protocol](#reproduction) with Original Malton, natural dormancy, equal starting sides, a stationary Private, 08:00 start and dummy audio. HYBRID used radii 3/5/10, neighbourhood and strategic periods of 15 and 120 minutes and 15-minute event reviews. The fixed control dispatches every step with the same level settings. Each process ran separately. All CPU measurements cover the process across threads. Setup, census, save hashing and warm load fall outside the timed interval.

### Uncapped throughput

The [probe](../tests/world_simulation_baseline.gd) advances exactly 14,400 steps for a day, 15,000 for 0→50 AP sleep and 3,000 for 40→50 AP rest. Throughput is simulated minutes divided by wall seconds, with no pacing. A skipped step advances the clock without calling the step handler. The fixed control skips zero. Logical step counts include both dispatches and skips.

Each paired cell gives fixed / deadline results. The first six comparisons use 4,000 NPCs in HYBRID. The rest row uses the last consecutive pair. The sparse run isolates empty steps, and the final row checks the default LEGACY level mode.

| Workload | Seed | Wall s | CPU s | Achieved × | Skips | NPC actions |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Day | 4815 | 15.100 / 14.768 | 14.578 / 14.531 | 95.36 / 97.51 | 12,149 | 54,384 |
| Day | 23 | 7.455 / 7.557 | 7.469 / 7.469 | 193.16 / 190.54 | 11,815 | 54,826 |
| Sleep | 4815 | 17.321 / 16.918 | 16.766 / 16.422 | 86.60 / 88.66 | 12,638 | 56,650 |
| Sleep repeat | 4815 | 8.746 / 8.695 | 8.703 / 8.578 | 171.51 / 172.51 | 12,638 | 56,650 |
| Sleep | 23 | 8.695 / 8.634 | 8.656 / 8.531 | 172.52 / 173.73 | 12,309 | 57,333 |
| Rest | 4815 | 2.253 / 2.226 | 2.266 / 2.188 | 133.15 / 134.80 | 2,517 | 15,962 |
| Day, 2 NPCs | 4815 | 0.0467 / 0.0146 | 0.031 / 0.047 | 30,821 / 98,969 | 13,200 | 35 |
| Day, LEGACY 1,000 NPCs | 4815 | 7.687 / 7.865 | 7.641 / 7.797 | 187.32 / 183.08 | 929 | 21,948 |

All 24 main runs across seven matched workloads passed. Within each workload the clocks, presentations and repeats produced byte-identical saves, equal RNG, AP counts, event activity, actions, route counts and population audits. The two 4,000-NPC day hashes reproduce [Stage 8](#stage-8-measurements) exactly. The LEGACY day produced the same 72,719 planner calls and 21,948 actions as Stage 0. The new index adds no saved fields.

At 4,000 NPCs maximum observed deadline throughput was 190.54× for a day and 173.73× for full sleep. The slower opening sleep still exceeded 64×. Skipping 82–84% of logical steps saved 0.6–2.3% of uncapped sleep wall time in these pairs. Most work remains inside actual turns and collective actions. The two-NPC day shows a larger effect on elapsed time, though its duration is too short for meaningful sampled process CPU. The dense LEGACY case was slightly slower. Seed 4815 sleep nearly doubled in speed on both clocks between batches. Earlier rest observations were 2.213 seconds fixed and 4.481 seconds deadline in separate batches. Host variation exceeds the small differences between busy clocks. The opening samples do not predict late-game performance or demonstrate a consistent CPU improvement.

### Player-facing recovery

The rendered runs used the actual gameplay scene, Modern interface, threaded recovery, GeForce RTX 4060, OpenGL Compatibility, 1536×864, VSync off and a 60 FPS cap. Measurements include entry, handoff and the final presentation interval. All runs below used HYBRID, seed 4815 and 4,000 NPCs.

| Clock and target | Wall s | CPU s | Achieved | Skips | Frame p99 ms | Worst ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Fixed sleep 32× | 47.050 | 33.109 | 31.88× | 0 | 17.00 | 118.55 |
| Fixed sleep 32× repeat | 47.008 | 33.063 | 31.91× | 0 | 17.04 | 93.89 |
| Deadline sleep 32× | 46.955 | 9.609 | 31.95× | 2,000 | 16.75 | 73.79 |
| Deadline sleep 32× repeat | 46.966 | 25.031 | 31.94× | 1,950 | 16.73 | 67.74 |
| Deadline sleep 64× | 23.519 | 5.406 | 63.78× | 6,607 | 16.70 | 69.67 |
| Deadline rest 8× | 37.653 | 11.047 | 7.97× | 6 | 16.85 | 102.99 |

Each sleep finished with 56,650 NPC actions, 987 planner calls, 43,105 AP grants, 28 live events and the same full save as uncapped sleep (SHA-256 `02baebc9dbebdc58115e2d4fa1bbad2093054c4edd7851f96ab55dd48b5f6d68`). The 32× pacing floor is 46.875 seconds, close to Stage 0's 46.96 seconds. At 64× it is 23.4375 seconds. The accelerated option changes wall pacing alone. A worker that is caught up often has only a fraction of one tick available, especially at 8×. This explains why actual skips depend on presentation and the cost of preceding work.

Two [discarded polling trials](../reports/world-simulation-stage-9-polling.jsonl) let more idle time accumulate. Waiting 8 ms after catching up used 36.61–38.08 CPU seconds at 32×. Polling every millisecond until 8 ms had elapsed since the start of the slice used 37.67–38.88. Both skipped over 10,000 steps per sleep. The original 1 ms wait was retained for responsiveness and lower observed CPU. The two fixed controls used that original wait. The first control and initial pacing trials preceded a fractional-time precision fix. The second control and final deadline captures include it. All matching saves agree. The large variation even between repeats limits attribution of CPU differences to the clock.

### Stage 9 reproduction and checks

Use the imported .NET Debug project and `$engine` from [Stage 0](#reproduction). The [runner](../tools/world_simulation_baseline.ps1) accepts independent clock and sleep overrides. These commands reproduce the main workloads, grouped by clock for convenience. Run each process alone. Compare `save_sha256` by level mode, population, seed and workload across the printed JSONL files. Raw rows preserve capture order. The first seed used fixed then deadline for uncapped sleep and day, with the order reversed for seed 23 and the seed 4815 recovery repeat.

```powershell
$runner = './godot/tools/world_simulation_baseline.ps1'
$city = @{GodotPath=$engine; SimulationMode='HYBRID'; Populations=4000}
foreach ($clock in 'FIXED','DEADLINE') {
    & $runner @city -ClockMode $clock -Seeds 4815,23 -Cases sleep,day
    & $runner @city -ClockMode $clock -Seeds 4815 -Cases rest,ui-sleep
    & $runner @city -ClockMode $clock -Seeds 4815 -Cases rest,sleep,ui-sleep
    & $runner -GodotPath $engine -SimulationMode HYBRID -ClockMode $clock -Populations 2 -Seeds 4815 -Cases day
    & $runner -GodotPath $engine -SimulationMode LEGACY -ClockMode $clock -Populations 1000 -Seeds 4815 -Cases day
}
& $runner @city -ClockMode DEADLINE -Seeds 4815 -Cases ui-rest
& $runner @city -ClockMode DEADLINE -SleepMode ACCELERATED -Seeds 4815 -Cases ui-sleep
$console = $engine.Replace('.exe','_console.exe')
foreach ($suite in 'deadline_clock_test','threaded_sleep_test','recovery_budget_test','neighbourhood_comparison') {
    & $console --headless --path godot --audio-driver Dummy --max-fps 60 --script "res://tests/$suite.gd"
}
```

The 44 earlier regression scripts and [106 new checks](../tests/deadline_clock_test.gd) passed. The [threaded test](../tests/threaded_sleep_test.gd) matched 11,053 ordered actions between fixed foreground and deadline worker with all 3,600 steps accounted for. The [240 neighbourhood observations](../tests/neighbourhood_comparison.gd) matched the retained Stage 8 run after excluding wall time. Controlled comparisons include interruption, local combat, AP debt, standing, death speed changes, manual wake, repeated sleep, midnight and timed demotion, work and event deadlines and saved fractions. Synthetic interrupt fixtures explicitly declare their injected deadlines. Per-tick profiling and injected stress turns use the fixed clock.

## Stage 10 measurements

27 December 2026 · [Comparison and reproduction](world-simulation-comparison.md) · [Benchmark JSONL](../reports/world-simulation-stage-10.jsonl) · [Daily JSONL](../reports/world-simulation-stage-10-campaigns.jsonl) · [Tables](../reports/world-simulation-stage-10-checkpoints.md) · [Test results](../reports/world-simulation-stage-10-regression.jsonl)

Revision `c4fdbd326eaed1d149036806b09d3595fa79caaf`, project 0.2.4 Debug, Godot 4.7.2 stable .NET ed1daf0bf on Windows, i5-13400F with 16 logical CPUs and RTX 4060. Rendered runs used the modern interface, OpenGL compatibility, 1536×864, VSync off and a 60 fps limit. The original runner isolated each case. Benchmark processes ran sequentially before the long campaigns. Short development checks and variable desktop load limit timing attribution. The [four rendered repeats](../reports/world-simulation-stage-10-repeats.jsonl) ran after the campaigns and regression tests. Uncapped cases have one observation each.

Original Malton, 4,000 NPCs, natural dormancy, seed 4815 except where marked. The workload is unchanged from Stage 0. The deadline-aware clock is now enabled. The LEGACY results reproduce Stage 0 actions, planner and route counts and final RNG for all six cases. HYBRID reproduces the Stage 9 day and sleep save hashes. CPU and wall time are seconds.

| Workload | Stage 0 CPU | LEGACY CPU | HYBRID CPU | LEGACY wall | HYBRID wall |
| --- | ---: | ---: | ---: | ---: | ---: |
| Day 4815 | 29.66 | 31.03 | 14.80 | 31.38 | 15.40 |
| Day 23 | 29.17 | 45.19 | 14.30 | 46.49 | 14.68 |
| Uncapped sleep | 32.19 | 33.97 | 17.02 | 34.27 | 17.44 |
| Rendered sleep | 39.06 | 40.28 | 45.03 | 47.04 | 47.00 |

Stage 0 uncapped and rendered sleeps took 32.82 and 46.96 wall seconds. Stage 10's slowest sleep frame was the last in every case. The first pair peaked at 41.50 ms LEGACY and 102.84 ms HYBRID. The repeats took 66.56 and 47.06 wall seconds and peaked at 60.87 and 113.92 ms respectively. Across both rounds play peaked at 76.04 and 87.86 ms. [Frame percentiles, saves, memory and load times](world-simulation-comparison.md#frame-intervals-and-storage) distinguish process private memory from engine static usage.

The longer campaign matrix uses additional audit hooks and concurrent Godot processes. Use those timings only to estimate diagnostic cost. Each day records an uninterrupted advance followed by a census. Only the last checkpoint saves and reloads. Smaller, rectangular generated maps extend the study to days 30 and 60. Direct comparison to Stage 0 is limited to the common Malton first-day and pacing cases.

### Stage 10 survivor follow-up

27 December 2026 · [Findings and reproduction](world-simulation-survivors.md) · [Campaign counters](../reports/world-simulation-stage-10-survivors.jsonl) · [Controlled trials](../reports/world-simulation-stage-10-opportunities.jsonl)

Same Windows machine and Godot 4.7.2 .NET Debug import as Stage 10. Two matched 4,000-NPC Malton seeds through day seven and two 30×20 Medium pairs through day 60. The optional observer separates human XP from zombie XP. The original campaign XP column combines both forms. The runs used concurrent workers and extra checks, so the Stage 10 CPU and frame measurements above remain the performance reference.

| Six-hour opportunity, seeds 23, 307 and 4815 | LEGACY | HYBRID active | Neighbourhood | Strategic 120 min | Strategic 60 min |
| --- | ---: | ---: | ---: | ---: | ---: |
| Survivor XP against stationary hostile in same room, sum | 180 | 180 | 180 | 57 | 129 |
| Survivor XP with same enemy outside, sum | 180 | 180 | 0 | 0 | 0 |
| Funded skill purchases, sum | 6 | 6 | 6 | 6 | 6 |
| Time to injection at adjacent marker, game minutes | 13.8–14.7 | 13.8–14.7 | 33 | 243 | 123 |

The alternate strategic interval applied only to these controls. All controls held the original action rules fixed. A move can delay the next task by most of a strategic interval. A faster assessment still left some opportunities unused. No runtime change or new timing baseline was introduced.

## B0 measurements

28 December 2026 · [Reproduction and interpretation](npc-behaviour-baseline.md) · [Process timings](../reports/npc-behaviour-b0-performance.jsonl) · [Campaign checkpoints](../reports/npc-behaviour-b0-campaigns.jsonl) · [Opportunities](../reports/npc-behaviour-b0-opportunities.jsonl) · [Regression](../reports/npc-behaviour-b0-regression.jsonl)

Same Windows i5-13400F and imported Godot 4.7.2 .NET Debug project. Sequential uncapped headless days on 4,000-NPC Original Malton with the Stage 10 deadline clock and stationary Private. Cells give CPU seconds on 4815 / 23. One sample per combination.

| Mode | Stage 10 | B0 ORIGINAL | B0 REVISED |
| --- | ---: | ---: | ---: |
| LEGACY | 31.03 / 45.19 | 30.86 / 30.81 | 30.52 / 30.70 |
| HYBRID | 14.80 / 14.30 | 7.48 / 7.44 | 7.55 / 7.50 |

The eight day hashes matched Stage 10. Both policies share the same implementation. Host variability limits timing comparisons. No new rendered or sleep measurements were taken. Concurrent diagnostic replays retained 156,171 / 59,034 human XP across the matched LEGACY / HYBRID Malton weeks, equivalent to 5.88 / 2.38 XP per standing survivor-day. All eight final campaign hashes matched.

## B1 measurements

28 December 2026 · [Definitions and reproduction](npc-behaviour-baseline.md#b1-measurements) · [Timings](../reports/npc-behaviour-b1-performance.jsonl) · [Checkpoints](../reports/npc-behaviour-b1-campaigns.jsonl) · [Carriers](../reports/npc-behaviour-b1-carriers.jsonl) · [Trials](../reports/npc-behaviour-b1-opportunities.jsonl) · [Tests](../reports/npc-behaviour-b1-regression.jsonl)

Same Windows i5-13400F, imported Godot 4.7.2 .NET Debug project and default deadline clock. Sequential headless Original Malton days with 4,000 NPCs and stationary Private. One sample per setting without diagnostic observers. Cells give process CPU seconds on 4815 / 23.

| Mode | B0 ORIGINAL | B1 ORIGINAL | B1 REVISED |
| --- | ---: | ---: | ---: |
| LEGACY | 30.86 / 30.81 | 31.84 / 30.84 | 30.52 / 30.53 |
| HYBRID | 7.48 / 7.44 | 7.50 / 7.36 | 7.23 / 7.17 |

All four ORIGINAL save hashes matched B0. REVISED executed fewer actions in every timing, with day-one counts and RNG matching the diagnostic campaigns. Seven-day assistant survival rose from 469 to 499 in LEGACY and 200 to 554 in HYBRID out of 560 per mode. Extractions changed from 3,659 to 6,548 and 3,678 to 2,031 respectively. Overall human XP per standing day fell in both modes. These results do not measure rendered pacing, sleep or later campaigns.

## B2 measurements

28 December 2026 · [Definitions and reproduction](npc-behaviour-baseline.md#b2-measurements) · [Timings](../reports/npc-behaviour-b2-performance.jsonl) · [Campaigns](../reports/npc-behaviour-b2-campaigns.jsonl) · [Trials](../reports/npc-behaviour-b2-opportunities.jsonl) · [Tests](../reports/npc-behaviour-b2-regression.jsonl)

Same Windows i5-13400F, Godot 4.7.2 .NET Debug import and stationary 4,000-NPC Original Malton opening as B0. One headless run per cell and seed with the default deadline clock, no campaign observer. Cells give process CPU seconds for 4815 / 23.

| Mode | B0 ORIGINAL | B2 ORIGINAL | B2 REVISED |
| --- | ---: | ---: | ---: |
| LEGACY | 30.86 / 30.81 | 31.34 / 30.83 | 30.02 / 30.58 |
| HYBRID | 7.48 / 7.44 | 7.66 / 7.55 | 8.80 / 8.36 |

All four ORIGINAL hashes matched B0. Across both HYBRID days REVISED increased collective rounds from 110,988 to 120,244, detailed planner calls from 2,261 to 2,362 and A* searches from 14,586 to 19,911. Collective actions fell from 108,769 to 99,902. Mean CPU rose 15.0% against archived B0. Strategic assessments stayed at 1,200 per day. The adjacent injection control took 129 minutes against 243. Across both weeks HYBRID survivor AP spent fell from 390,807 to 252,876 and standing humans rose from 2,852 to 3,920. No new rendered or late-city performance measurements.

## B3 measurements

28 December 2026 · [Definitions and reproduction](npc-behaviour-baseline.md#b3-measurements) · [Timings](../reports/npc-behaviour-b3-performance.jsonl) · [Campaigns](../reports/npc-behaviour-b3-campaigns.jsonl) · [Daily ledger](../reports/npc-behaviour-b3-combat.jsonl) · [Controls](../reports/npc-behaviour-b3-opportunities.jsonl) · [Regression](../reports/npc-behaviour-b3-regression.jsonl)

Windows, i5-13400F with 16 logical CPUs, Godot 4.7.2 stable .NET ed1daf0bf, imported Debug project. Same 4,000-NPC Original Malton opening, stationary Private, 08:00 start, natural dormancy and deadline clock. Each headless run advanced one day without campaign observers. Use the new ORIGINAL controls to compare CPU because the identical reference workloads ran considerably slower than in B2.

The three paired campaign batches covered 96 observations and 12 final reloads. ORIGINAL and B2 reproduced all eight archived endpoint hashes. Relative to B2, combat XP for starting survivors still standing at day seven rose from 102,358 to 124,156 in LEGACY and from 21,855 to 75,236 in HYBRID. Human deaths changed from 395 to 350 and 80 to 107 respectively. No new rendered, sleep or late-city timing was measured.

| Mode | ORIGINAL CPU seconds 4815 / 23 | REVISED CPU seconds 4815 / 23 | Mean change |
| --- | ---: | ---: | ---: |
| LEGACY | 59.88 / 59.66 | 68.34 / 68.44 | +14.4% |
| HYBRID | 14.67 / 14.81 | 26.84 / 26.92 | +82.4% |

All four ORIGINAL day saves matched B0. REVISED reproduced the diagnostic opening-day counts and RNG. HYBRID actions rose from 109,210 to 163,115 across both days and collective rounds from 110,988 to 159,555. REVISED HYBRID used 60.7% less CPU than REVISED LEGACY. The [work breakdown](npc-behaviour-baseline.md#b3-opening-day-processing-cost) includes restricted turns and uncached routes. One sample per setting and seed limits timing claims.

## B4 measurements

28 December 2026 · [Paired campaigns and definitions](npc-behaviour-baseline.md#b4-measurements) · [Raw timings](../reports/npc-behaviour-b4-performance.jsonl) · [Daily results](../reports/npc-behaviour-b4-campaigns.jsonl) · [Regression](../reports/npc-behaviour-b4-regression.jsonl)

Windows, i5-13400F, 16 logical CPUs, imported Godot 4.7.2 stable .NET ed1daf0bf Debug project. Headless Original Malton, seed 4815, 2,000 survivors and 2,000 zombies, stationary Private, 08:00 start, natural dormancy and deadline clock. One 14,400-step opening day per setting. Process CPU excludes setup, observer, save and reload. The care control disables only the intentional attack and heal sequence. All four timed runs reproduced the corresponding diagnostic workload's actions, planner calls, route counts and RNG.

| Mode | REVISED variant | CPU seconds | Elapsed seconds | Actions | Planner calls | A* searches |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| LEGACY | Care | 73.81 | 101.97 | 112,175 | 275,930 | 8,074 |
| LEGACY | B4 | 70.41 | 72.27 | 110,904 | 276,298 | 7,944 |
| HYBRID | Care | 33.66 | 89.47 | 94,253 | 1,166 | 11,886 |
| HYBRID | B4 | 33.23 | 61.65 | 94,123 | 1,166 | 11,900 |

Under B4, HYBRID used 52.8% less process CPU than LEGACY. [Archived B3](../reports/npc-behaviour-b3-performance.jsonl) used 68.34 / 26.84 CPU seconds for 98,128 / 81,419 actions on the same seed. The additional actions and higher HYBRID cost merit investigation. These timings ran sequentially while other campaign and regression processes finished. Uneven contention and a single observation per setting preclude attributing a speed gain to the switch. No fresh rendered, sleep, late-city or holdout measurements.

The two-seed 48-hour comparison found 84 completed follow-ups from 534 deliberate attacks. Relative to care alone, healing XP rose by 160 across both modes and combat XP fell by 2,812. Coverage improved against B3 in both modes, while HYBRID deaths increased. Preserve the original defaults.

## B5 measurements

28 December 2026 · [Definitions and reproduction](npc-behaviour-baseline.md#b5-measurements) · [Raw timings](../reports/npc-behaviour-b5-performance.jsonl) · [Campaign counters](../reports/npc-behaviour-b5-campaigns.jsonl) · [Trials](../reports/npc-behaviour-b5-opportunities.jsonl) · [Regression](../reports/npc-behaviour-b5-regression.jsonl)

Fresh paired opening days on Windows, Core i5-13400F, 16 logical CPUs, Godot 4.7.2 stable .NET ed1daf0bf, imported Debug project. Each headless process advanced 14,400 steps on Original Malton, seed 4815, 2,000 survivors and 2,000 zombies, stationary Private, 08:00, natural dormancy, deadline clock, REVISED and Whack n' FAK enabled. Process CPU excludes setup, campaign instrumentation, saving and reloading. Use the new B4 samples for comparison. Both matched the archived B4 save hashes despite substantial differences in host timing.

| Mode and stage | CPU seconds | Wall seconds | Actions | Detailed decisions | Route queries | Invited workers |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| LEGACY B4 | 37.45 | 37.88 | 110,904 | 276,298 | 42,891 | 0 |
| LEGACY B5 | 37.08 | 37.48 | 110,904 | 276,298 | 42,891 | 0 |
| HYBRID B4 | 16.41 | 16.52 | 94,123 | 1,166 | 28,845 | 39,261 |
| HYBRID B5 | 16.33 | 16.61 | 95,426 | 1,138 | 29,637 | 39,885 |

B5 HYBRID used 56.0% less process CPU than B5 LEGACY. The two LEGACY opening saves were identical. All four workloads reproduced the corresponding campaign's first-day actions, planner calls, route counts and RNG. Neither mode produced a technician on this opening day. This measures the opening decision cost and sampling activity. Later restocking costs remain unisolated. One sample per setting cannot establish a speedup. No new rendered, sleep, late-city or holdout timings.

The two seven-day seed pairs per stage increased Lab Experience purchases from 95 to 106 in LEGACY and 7 to 64 in HYBRID. Human deaths rose from 355 to 403 and 103 to 120 respectively. All eight endpoints passed reload. See the [stockout analysis](npc-behaviour-baseline.md#b5-measurements) before drawing conclusions about medical coverage.

## B6 measurements

29 December 2026 · [Full revival funnel and reproduction](npc-behaviour-baseline.md#b6-measurements) · [Timings](../reports/npc-behaviour-b6-performance.jsonl) · [Campaigns](../reports/npc-behaviour-b6-campaigns.jsonl) · [Trials](../reports/npc-behaviour-b6-opportunities.jsonl) · [Regression](../reports/npc-behaviour-b6-regression.jsonl)

The paired headless opening days ran on Windows with Godot 4.7.2 stable .NET Debug, Core i5-13400F and 16 logical processors. Each advanced 14,400 steps on Original Malton, seed 4815, 2,000 starting survivors and 2,000 zombies, with standard deadlines, natural dormancy, REVISED and Whack n' FAK enabled. Process CPU excludes initialization, diagnostics, save and reload.

| Mode and stage | CPU seconds | Wall seconds | Actions | Detailed decisions | Route queries | Invited workers |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| LEGACY B5 | 36.84 | 37.10 | 110,904 | 276,298 | 42,891 | 0 |
| LEGACY B6 | 36.80 | 37.13 | 110,904 | 276,298 | 42,891 | 0 |
| HYBRID B5 | 16.34 | 16.51 | 95,426 | 1,138 | 29,637 | 39,885 |
| HYBRID B6 | 16.06 | 16.09 | 95,426 | 1,138 | 29,637 | 39,885 |

Within each mode the opening saves were identical across B5 and B6. All four runs matched their campaign's first-day actions, planner calls, route counts and RNG. No technician qualified that day. One sample per setting establishes neither a speedup nor the cost of service later in the week. The seven-day diagnostic campaigns ran in parallel and are excluded from timings.

On days one through seven across two seeds, LEGACY / HYBRID saw 35 / 2 injections and 35 / 2 human stands. Stage 10 saw none. Human deaths increased from B5's 403 / 120 to 418 / 121. All four new saves reloaded. Keep the current defaults and defer longer-term survival, independent seeds, late-city and rendered measurements.

## B6 verification

29 December 2026 · [Raw timings](../reports/npc-behaviour-b6-verification-performance.jsonl) · [Campaign endpoints](../reports/npc-behaviour-b6-verification-campaigns.jsonl) · [Regression](../reports/npc-behaviour-b6-verification-regression.jsonl) · [Funnel and reproduction](npc-behaviour-baseline.md#b6-verification)

Repeated the [B6 opening day](#b6-measurements) sequentially before and after the marker memory corrections. Windows, Godot 4.7.2 stable .NET Debug, Core i5-13400F, 16 logical processors, headless Original Malton, 4,000 NPCs, seed 4815, REVISED, default deadlines and natural dormancy. Each timing excludes campaign diagnostics, setup, save and reload.

| Mode | CPU seconds before | CPU seconds after | Wall seconds before | Wall seconds after | Actions in both runs |
| --- | ---: | ---: | ---: | ---: | ---: |
| LEGACY | 37.38 | 36.97 | 37.83 | 37.54 | 110,904 |
| HYBRID | 16.94 | 16.48 | 17.08 | 16.68 | 95,426 |

Within each mode both results reproduced the original B6 opening save, RNG, route queries, detailed decisions and worker counts. With one run per setting and no trained technicians on day one, these differences cannot establish a speedup or measure active service cost. The separately instrumented weeks reproduced the Stage 10 zero-injection result in ORIGINAL and 35 / 2 in REVISED. All four corrected campaigns matched the archived B6 daily counters. Their final saves differed only in 44 actors' service observations.

## B7 measurements

30 December 2026 · [Raw timings](../reports/npc-behaviour-b7-performance.jsonl) · [Daily campaigns](../reports/npc-behaviour-b7-campaigns.jsonl) · [Behaviour and reproduction](npc-behaviour-baseline.md#b7-measurements)

Sequential headless opening days on Windows, Core i5-13400F, 16 logical processors, Godot 4.7.2 stable .NET Debug, project 0.2.4. Original Malton, seed 4815, 4,000 NPCs, natural dormancy, stationary player, REVISED, default deadline clock. Timings exclude setup, diagnostics and serialization. Discarded an initial B6 run after engine errors exposed a missing audio bus layout in the isolated copy. Restored the project layout before collecting all four samples.

| Mode | B6 CPU s | B7 CPU s | B6 wall s | B7 wall s | B6 actions | B7 actions |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| LEGACY | 38.50 | 37.52 | 39.29 | 38.07 | 110,904 | 110,832 |
| HYBRID | 17.33 | 16.50 | 17.58 | 16.67 | 95,426 | 95,434 |

The [verifier](../tools/verify_npc_behaviour_b7.mjs) matched actions, RNG and route counts with each instrumented first day. HYBRID used 56% less opening-day CPU than LEGACY under B7. Both remain above the [Stage 10 replay](../reports/npc-behaviour-b0-performance.jsonl) at 30.86 / 7.48 CPU seconds with ORIGINAL. One day per setting and few funded workers cannot establish a speedup from B7 or measure later training and service costs.

Across both seven-day seeds, LEGACY / HYBRID deaths fell by 20 / 14 against B6. Returns fell by 25 / 0. The final standing count changed by −5 / +13, with opposite changes by seed. Keep LEGACY and ORIGINAL as defaults.

## B8 measurements

30 December 2026 · [Process timings](../reports/npc-behaviour-b8-performance.jsonl) · [Daily campaigns](../reports/npc-behaviour-b8-campaigns.jsonl) · [Behaviour and reproduction](npc-behaviour-baseline.md#b8-measurements)

Sequential headless opening days on Windows, Core i5-13400F, 16 logical processors, Godot 4.7.2 stable .NET Debug, project 0.2.4. Original Malton, 4,000 NPCs, seed 4815, natural dormancy, stationary player, REVISED, deadline clock and default radii. The B7 script copy came from `eb0a74c`. Measurements exclude initialization, diagnostic campaigns and serialization. The [verifier](../tools/verify_npc_behaviour_b8.mjs) matched first-day actions, route counts and RNG with the corresponding observed campaign.

| Mode | B7 CPU s | B8 CPU s | B7 wall s | B8 wall s | B7 actions | B8 actions |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| LEGACY | 36.11 | 36.30 | 36.44 | 36.57 | 110,832 | 131,930 |
| HYBRID | 15.98 | 19.34 | 16.11 | 19.60 | 95,434 | 120,850 |

LEGACY CPU changed by +0.5% and HYBRID by +21.0%. HYBRID used 46.7% less CPU than LEGACY with B8. The [Stage 10 replay](../reports/npc-behaviour-b0-performance.jsonl) measured 30.86 / 7.48 seconds with ORIGINAL. These are single opening days. They do not measure late-city rebuilding, rendered stalls or establish the significance of a small difference.

Across two Malton weeks in each mode, day-one starts rose from 243 / 257 to 507 / 518, LEGACY / HYBRID. Wall site-days rose from 4,876 / 783 to 6,742 / 1,288. End-of-week occupied accessible shelters fell from 2,085 / 2,589 to 1,831 / 2,041. Standing humans fell by 25 / 104. Retain LEGACY and ORIGINAL.

## B8 balance measurements

30 December 2026 · [Isolated day samples](../reports/npc-behaviour-b8-balance-performance.jsonl) · [Malton campaigns](../reports/npc-behaviour-b8-balance-campaigns.jsonl) · [Pressure trials](../reports/npc-behaviour-b8-balance-trials.jsonl) · [Behaviour analysis and reproduction](npc-behaviour-baseline.md#b8-balance-measurements)

Windows, Intel Core i5-13400F, Godot 4.7.2 .NET headless with GDScript planning, dummy audio and deadline advancement. REVISED on Original Malton with 4,000 NPCs and seed 4815. Timed one opening day per mode and revision sequentially after campaigns ended. Reference scripts came from B8 revision `4caf4d8`. Actions, routes and RNG matched day one of each corresponding observer run. CPU measurements exclude diagnostics.

| Mode | Before CPU s | After CPU s | CPU change | Before wall s | After wall s | Before actions | After actions |
| --- | --- | --- | --- | --- | --- | --- | --- |
| LEGACY | 37.47 | 38.91 | 3.8% | 37.84 | 39.52 | 131,930 | 127,719 |
| HYBRID | 20.39 | 20.67 | 1.4% | 20.60 | 21.24 | 120,850 | 117,727 |

HYBRID used 46.9% less CPU than LEGACY after the B8 changes. These single samples include changed behaviour and action counts. Small differences can reflect host noise. They provide no rendered timing or long-term cost bound.

Across paired Malton weeks, LEGACY / HYBRID human deaths fell from 462 / 217 to 63 / 22 and occupied accessible safehouses rose from 1,831 / 2,041 to 2,068 / 2,052. Time above barricade strength one changed from 1,706 / 324 to 2,208 / 236 site-days. HYBRID survivors earned less XP and trained fewer builders. A separate 60-minute strategic test lost more walls than the 120-minute setting in the immediate siege. Keep current defaults and assess local follow-through before changing global cadence.

## B9 measurements

30 December 2026 · [B9 day runs](../reports/npc-behaviour-b9-performance.jsonl) · [B8 reference](../reports/npc-behaviour-b8-balance-performance.jsonl) · [Daily campaigns](../reports/npc-behaviour-b9-campaigns.jsonl) · [Behaviour audit and reproduction](npc-behaviour-baseline.md#b9-measurements)

Windows, Intel Core i5-13400F, Godot 4.7.2 .NET headless, dummy audio, GDScript planning, deadline advancement. Same REVISED Original Malton opening as the B8 balance comparison, 4,000 NPCs, seed 4815, stationary player, 14,400 steps. Ran the two B9 days sequentially without the observer after campaigns completed. Actions, routes and RNG matched each corresponding first campaign day. B8 values are archived after-cooperation samples.

| Mode | B8 CPU s | B9 CPU s | Change | B8 wall s | B9 wall s | B8 actions | B9 actions |
| --- | --- | --- | --- | --- | --- | --- | --- |
| LEGACY | 38.91 | 39.59 | +1.8% | 39.52 | 39.94 | 127,719 | 134,375 |
| HYBRID | 20.67 | 22.11 | +7.0% | 21.24 | 22.36 | 117,727 | 120,470 |

HYBRID used 44.2% less CPU than LEGACY on this B9 day. Costs include different action mixes and extra reactive decisions. One sample per arm cannot establish the size of a small regression. No rendered or late-city bound. Keep LEGACY and ORIGINAL as defaults. All 18 campaigns passed their final reload. More productive hunter travel and higher XP per AP accompanied the loss of all standing human NPCs by days 51 and 45 in the two smaller LEGACY cities. Strategic follow-up cannot explain that result in a mode that never uses it.

## B9 follow-up

30 December 2026 · [Sequential day measurements](../reports/npc-behaviour-b9-followup-performance.jsonl) · [B9 comparison](../reports/npc-behaviour-b9-performance.jsonl) · [Daily campaign evidence](../reports/npc-behaviour-b9-followup-campaigns.jsonl) · [Reproduction and interpretation](npc-behaviour-baseline.md#b9-follow-up)

Same Windows i5-13400F, Godot 4.7.2 .NET headless, dummy audio, GDScript planning and deadline clock. REVISED, Malton 4,000, seed 4815, 14,400 steps with a stationary player. Ran each mode alone after campaign workers exited. Compare with the archived B9 day above.

| Mode | CPU s before / after | Wall s before / after | Actions before / after |
| --- | --- | --- | --- |
| LEGACY | 39.59 / 39.59 | 39.94 / 39.98 | 134,375 / 135,384 |
| HYBRID | 22.11 / 22.28 | 22.36 / 22.55 | 120,470 / 120,403 |

CPU change was 0.0% and +0.8% respectively. Single samples include different actions. They give no reliable bound on late sieges, rendering or small regressions. All 1,952 daily observations across 32 small-map runs conserved the population and all final saves reloaded. The normal opening with revised human choices increased standing survivor-days from 5,948 to 7,810 in LEGACY and from 8,716 to 10,332 in HYBRID. Late LEGACY collapse persists.

## B9 strategic-only diagnostic

30 December 2026 · [50-hour study](npc-behaviour-baseline.md#b9-strategic-only-campaigns) · [Daily data](../reports/npc-behaviour-b9-strategic.csv) · [Purchase changes](../reports/npc-behaviour-b9-strategic-skills.csv)

Windows, Godot 4.7.2 .NET headless, dummy audio, REVISED, 180 NPCs, 600 strategic sites, six districts per city. Through day 847 each skill-linked city recorded 60,984 strategic district assessments and zero detailed planner calls. The four concurrent skill-linked runs spent 1,435–2,011 seconds each inside instrumented advancement through day 847. The controls took 1,914–2,143 seconds. These are elapsed times under contention. They cannot estimate isolated CPU cost or achievable interactive speed. No production performance change was made. The study verified all eight terminal saves with matching level membership.

## B9 strategic balance follow-up

30 December 2026. Windows, Godot 4.7.2 stable .NET headless, i5-13400F, seed 4815, 4,000 NPCs, one opening day with DEADLINE and REVISED. Ran modes serially with campaign workers stopped. [Previous follow-up](../reports/npc-behaviour-b9-followup-performance.jsonl) and [current results](../reports/npc-behaviour-b9-balance-performance.jsonl) use the same setup.

| Mode | CPU seconds, previous → current | Wall seconds, previous → current | Actions, previous → current |
| --- | ---: | ---: | ---: |
| LEGACY | 39.59 → 39.78 | 39.98 → 40.00 | 135,384 → 158,327 |
| HYBRID | 22.28 → 24.52 | 22.55 → 24.77 | 120,403 → 150,008 |

HYBRID used 10.0% more CPU for 24.6% more actions. LEGACY used 0.5% more for 16.9% more actions. Each mode has one observation. The mix of work changed, so this cannot isolate planner overhead. HYBRID still used about 38% less CPU than current LEGACY. Reproduce with the existing baseline runner, `-Populations 4000 -Cases day -Seeds 4815 -BehaviourPolicy REVISED` and each simulation mode.

The [paired strategic study](npc-behaviour-baseline.md#b9-strategic-balance) uses much smaller cities and additional diagnostics. Its [summaries](../reports/npc-behaviour-b9-balance-summary.csv) include concurrent elapsed advancement in microseconds, variable stopping days and save verification flags. The 100 XP final runs spent 127–180 seconds advancing to days 48–58. These timings include contention. The [regression report](../reports/npc-behaviour-b9-balance-regression.jsonl) covers 38 suites and 12,725 checks.

## B10 measurements

31 December 2026. Windows, i5-13400F, 16 logical processors, Godot 4.7.2 stable .NET headless, project 0.2.4. [Eight timed days](../reports/npc-behaviour-b10-performance.jsonl) compare B9 at `1e05173` with B10. Fresh Original Malton starts, 4,000 NPCs, seed 4815, REVISED, DEADLINE, 14,400 steps. The [B9 archive](../reports/npc-behaviour-b9-balance-performance.jsonl) and both B9 repetitions have identical save hashes within each mode. Both B10 repetitions also matched within each mode. Each run passed the index check.

| Mode | CPU seconds B9 → B10 | Wall seconds B9 → B10 | Actions B9 → B10 |
| --- | ---: | ---: | ---: |
| LEGACY, ordinary scheduling | 74.30 → 77.84 | 76.69 → 79.85 | 158,327 → 156,906 |
| HYBRID, ordinary scheduling | 25.33 → 48.66 | 25.61 → 50.29 | 150,008 → 147,682 |
| LEGACY, affinity mask 4 | 41.08 → 41.09 | 44.19 → 43.93 | 158,327 → 156,906 |
| HYBRID, affinity mask 4 | 25.81 → 25.47 | 27.66 → 27.67 | 150,008 → 147,682 |

The first timings varied substantially even against archived B9 days of 39.78 and 24.52 CPU seconds. Repeat with both revisions on logical processor 2 to reduce scheduling variation. Under that constraint CPU changed by +0.04% and −1.33% respectively, with 0.9% and 1.6% fewer actions. One sample per configuration and a changed action mix cannot establish a precise per-decision cost. The ordinary HYBRID slowdown did not reproduce with fixed affinity. No change to runtime affinity settings.

Use the [baseline runner](../tools/world_simulation_baseline.ps1) with `-Populations 4000 -Cases day -Seeds 4815 -BehaviourPolicy REVISED` and each simulation mode. For the controlled repeat, set `$engineProcess.ProcessorAffinity = [IntPtr] 4` in a temporary runner immediately after launch, before the ready/go handshake. Run B9 then B10 serially in HYBRID then LEGACY. The [behaviour comparisons](npc-behaviour-baseline.md#b10-measurements) use separate instrumented campaigns. [39 regression runs](../reports/npc-behaviour-b10-regression.jsonl) passed 12,887 checks, including REVISED versions of parallel planner and threaded sleep.

## B11 measurements

31 December 2026 · [24 timed cases with ordered frame intervals](../reports/npc-behaviour-b11-performance.jsonl) · [Reproduction](npc-behaviour-baseline.md#b11-measurements) · [Behaviour and recommendation](npc-behaviour-comparison.md)

The opening workloads used the original [Stage 10 benchmark](../tests/world_simulation_baseline.gd) with 0.2.4 Debug, Godot .NET 4.7.2 stable ed1daf0bf, Windows NT 10.0.26300, i5-13400F with 16 logical CPUs and RTX 4060, OpenGL compatibility renderer. Normal processor scheduling. A stationary Private on Original Malton with 2,000 humans and 2,000 undead including 1,680 dormant. Default deadline clock, natural release, no tuning overrides. Each timed observation used a fresh process. Both day seeds ran serially, in reverse arm order on 23. A stopped process before seed 23 produced no observation and that batch restarted. The seed 4815 series included a brief separate one-day fixture smoke test during the first arm, so small differences should be treated cautiously. Full campaigns and regression runs followed the timing series.

### Uncapped opening day

14,400 steps. CPU measures process time during the ready/go to done interval, excluding setup, censuses and saving. Simulation measures elapsed time in instrumented advancement and rounds to wall time here. Planner calls count detailed utility decisions. Routes include shared path queries. Strategic entries show assessments / rounds / actions, including follow-up. LEGACY uses no strategic scheduler.

| Mode / policy | Seed | CPU s | Wall s | Simulation s | Planners | Routes | Strategic work | All actions |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| LEGACY / ORIGINAL | 4815 | 32.25 | 32.59 | 32.59 | 291,119 | 61,581 | — | 93,295 |
| HYBRID / ORIGINAL | 4815 | 7.89 | 8.00 | 8.00 | 927 | 25,022 | 1,200 / 48,659 / 51,952 | 54,384 |
| LEGACY / REVISED | 4815 | 40.45 | 40.90 | 40.90 | 261,955 | 73,213 | — | 156,906 |
| HYBRID / REVISED | 4815 | 25.55 | 25.90 | 25.90 | 1,161 | 89,711 | 1,200 / 110,205 / 139,771 | 147,682 |
| LEGACY / ORIGINAL | 23 | 31.73 | 31.94 | 31.94 | 292,487 | 59,804 | — | 87,013 |
| HYBRID / ORIGINAL | 23 | 7.97 | 7.98 | 7.98 | 1,334 | 25,810 | 1,200 / 48,996 / 53,101 | 54,826 |
| LEGACY / REVISED | 23 | 42.06 | 42.42 | 42.42 | 261,173 | 73,243 | — | 158,320 |
| HYBRID / REVISED | 23 | 25.77 | 25.89 | 25.89 | 1,426 | 90,185 | 1,200 / 111,160 / 139,382 | 146,835 |

Mean CPU was 31.99 / 7.93 seconds in ORIGINAL and 41.26 / 25.66 in REVISED, LEGACY / HYBRID. Policy cost rose 29% and 224% respectively. HYBRID / REVISED still used 20% less CPU than LEGACY / ORIGINAL, but requested more routes than either LEGACY policy. It dispatched 62,041 / 61,689 session rounds on 4815 / 23. Session counters overlap the level counters. The same 1,200 assessments drove over twice as many strategic rounds. Count this extra work alongside the reduction in detailed calls. Isolating its CPU share requires profiling. The four ORIGINAL day saves matched Stage 10 and both REVISED 4815 saves matched B10. See [B10](#b10-measurements) for scheduling variance on this host.

### Play and sleep on 4815

Each timing triple gives CPU / wall / simulation seconds. The six searches in 12 minutes use 120 steps. The full 0–50 AP sleep uses 15,000. Rendered intervals include entry and exit at 1536×864, vsync disabled and 60 fps cap. Time spent advancing on the sleep worker overlaps frame presentation. Never add the two columns. Each headless and rendered pair agreed on actions, planner calls, routes, RNG, census and ending AP. Each sleep pair also produced identical full-save hashes.

| Mode / policy | Case | Headless seconds | Rendered seconds | Frames | p50 / p95 / p99 / worst ms |
| --- | --- | ---: | ---: | ---: | ---: |
| LEGACY / ORIGINAL | Play | 1.31 / 1.28 / 1.28 | 4.13 / 12.01 / 1.44 | 715 | 16.67 / 23.47 / 35.15 / 52.84 |
| HYBRID / ORIGINAL | Play | 0.05 / 0.03 / 0.03 | 3.03 / 11.99 / 0.10 | 718 | 16.67 / 16.71 / 16.90 / 48.11 |
| LEGACY / REVISED | Play | 1.59 / 1.59 / 1.59 | 4.42 / 12.01 / 1.75 | 716 | 16.67 / 25.97 / 31.69 / 46.90 |
| HYBRID / REVISED | Play | 0.06 / 0.05 / 0.05 | 2.78 / 12.00 / 0.11 | 718 | 16.67 / 16.71 / 19.29 / 48.07 |
| LEGACY / ORIGINAL | Sleep | 35.44 / 35.88 / 35.88 | 42.78 / 47.06 / 37.27 | 2,822 | 16.67 / 16.68 / 16.69 / 40.79 |
| HYBRID / ORIGINAL | Sleep | 9.20 / 9.23 / 9.23 | 12.98 / 46.98 / 11.95 | 2,815 | 16.67 / 16.69 / 16.72 / 77.14 |
| LEGACY / REVISED | Sleep | 44.83 / 45.56 / 45.56 | 51.28 / 47.80 / 46.33 | 2,866 | 16.67 / 16.68 / 16.69 / 54.93 |
| HYBRID / REVISED | Sleep | 28.42 / 28.63 / 28.63 | 42.83 / 46.95 / 30.70 | 2,817 | 16.67 / 16.68 / 16.70 / 20.89 |

All four sleeps peaked on wake. LEGACY / REVISED achieved 31.38×, close to its worker limit. The others finished near the 46.875-second pacing floor. Stage 10 saw HYBRID wake frames above 100 ms and a 66.56-second LEGACY sleep. One new observation per arm cannot bound the tail. CPU sampling granularity matters particularly for the 30–50 ms headless play cases. Repeat established sieges, high movement and late saves before drawing general conclusions on responsiveness or 64× sleep. Concurrent audit timings include observer overhead and are unsuitable for speed comparisons.

### Day-30 continuations

[Eight late measurements](../reports/npc-behaviour-b11-late.jsonl) used the same timer boundaries with the new optional `late` case. Load the corresponding day-30 stationary Private save, keep its mode and policy and advance the next 120 game minutes, 1,200 steps, without diagnostic observers. Only new actions count. The [verifier](../tools/verify_npc_comparison.py) joins each source hash and initial population to the campaign endpoint. Run order reversed on 10973. Each HYBRID run had 100 strategic assessments.

| Mode / policy | Seed | CPU s | Wall s | Simulation s | Planners | Routes | Strategic rounds / actions | All actions |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| LEGACY / ORIGINAL | 4815 | 3.77 | 3.78 | 3.78 | 27,561 | 13,981 | — | 5,986 |
| HYBRID / ORIGINAL | 4815 | 0.80 | 0.77 | 0.77 | 167 | 1,462 | 2,800 / 4,081 | 4,298 |
| LEGACY / REVISED | 4815 | 7.25 | 7.36 | 7.36 | 25,430 | 7,660 | — | 15,040 |
| HYBRID / REVISED | 4815 | 2.20 | 2.26 | 2.26 | 153 | 1,700 | 5,070 / 7,091 | 7,639 |
| LEGACY / ORIGINAL | 10973 | 3.80 | 3.82 | 3.82 | 28,125 | 12,944 | — | 6,130 |
| HYBRID / ORIGINAL | 10973 | 0.80 | 0.77 | 0.77 | 26 | 1,446 | 2,921 / 4,574 | 4,629 |
| LEGACY / REVISED | 10973 | 7.44 | 7.41 | 7.41 | 26,343 | 8,671 | — | 15,849 |
| HYBRID / REVISED | 10973 | 2.22 | 2.21 | 2.21 | 12 | 2,360 | 5,341 / 7,472 | 7,952 |

The two LEGACY / REVISED windows took almost twice the CPU of LEGACY / ORIGINAL even with fewer route queries. More surviving workers and more commands make these materially different workloads. Each 120-minute window has just 3.75 wall seconds available at 32×. Both LEGACY / REVISED samples exceeded that budget in uncapped headless advancement. This suggests a risk for late sleep. Actual recovery uses different paths and presentation, so no late rendered speed follows from these samples. HYBRID / REVISED stayed below budget, with many fewer surviving humans than LEGACY / REVISED. Neither seed isolates the cost of a particular decision. Active exposure also varies sharply, especially the 12 versus 153 HYBRID / REVISED planner calls. The CPU sampler polls about every 25 ms, which matters for subsecond runs.

## Statistical feasibility measurements

1 January 2027 · [Study and reproduction](statistical-simulation-study.md) · [Raw HYBRID timing profiles](../reports/npc-statistical-profile.jsonl) · [Raw timing and probability histograms](../reports/npc-statistical-trials.jsonl)

On the B11 host, eight instrumented windows matched the B11 censuses and work counters. Far resolution consumed 88.5% of REVISED opening elapsed time and 85.5% of late elapsed time. Median isolated probability sampling was 3.03–3.61× faster for first finds and 13.13–18.07× faster for unopposed breaches. These exclude gameplay and table construction. No integrated statistical CPU or frame measurement yet.

## S0 measurements

1 January 2027 · [Clean process timing](../reports/statistical-s0-clean.jsonl) · [Ownership and save audit](../reports/statistical-s0-audit.jsonl) · [Exclusive profile](../reports/statistical-s0-profile.jsonl) · [Reproduction](statistical-simulation-progress.md#reproduce-s0)

Windows NT 10.0.26300, Intel Core i5-13400F with 16 logical processors and Godot 4.7.2 .NET `ed1daf0bf`, project 0.2.4 Debug. Normal scheduling, uncapped headless, deadline clock, 4,000 NPCs. The managed query backend was unavailable in these windows, as in the corresponding B11 records. Each observation used a fresh process. The opening seeds were 4815 and 23. The 120-minute mature windows loaded the eight verified stationary-Private B11 day-30 saves on 4815 and 10973. Scope and results refer to existing resolvers. All B11 census, RNG, actions, route queries, planner and scheduler counters, available save hashes and late source hashes matched the clean rerun.

| Mode and policy | B11 opening CPU s | S0 opening CPU s | B11 mature CPU s | S0 mature CPU s |
| --- | ---: | ---: | ---: | ---: |
| LEGACY / ORIGINAL | 31.99 | 32.11 | 3.78 | 3.85 |
| LEGACY / REVISED | 41.26 | 40.10 | 7.34 | 7.36 |
| HYBRID / ORIGINAL | 7.93 | 7.80 | 0.80 | 0.80 |
| HYBRID / REVISED | 25.66 | 25.38 | 2.21 | 2.20 |

Each cell is the mean of two seeds. Clean opening CPU spans 31.95–32.27, 39.88–40.33, 7.75–7.86 and 25.19–25.58 seconds in table order. Clean mature wall time spans 3.888–3.897, 7.305–7.556, 0.771–0.794 and 2.206–2.239 seconds. The audit pass adds two state snapshots outside the timed section. Its opening means in table order are 31.85, 40.39, 7.79 and 25.39 CPU seconds. Use clean times for throughput. These repetitions characterize the reference workloads. S5 calls for five serial repetitions and separate rendered tests.

The [quiet and busy workload definitions](statistical-simulation-s0-protocol.md#cost-and-integrity) classify both HYBRID / ORIGINAL saves as quiet (4,298 and 4,629 actions) and both HYBRID / REVISED and LEGACY / REVISED saves as busy (7,639–15,849). The two LEGACY / ORIGINAL windows are intermediate (5,986 and 6,130). The mature workloads retain the historic policy and population differences. Their costs cannot isolate the incremental price of a command.

### Attributed distant work

These are mean **instrumented elapsed seconds** across the two HYBRID seeds in each window. The far columns measure strategic scopes. Session work records begin, plan and commit under their calling level. Cross-level invitation dispatch has a separate exclusive scope. Eligibility covers shared validator calls and block preparation includes settlement, pool formation and follow-ups. Remaining decisions include collective action selection and unisolated rule work. Small counter updates inside these scopes add overhead. The full raw profile contains the local and active scopes, observation costs and the values needed to calculate the unscoped remainder.

| Window and policy | Wall | Far scheduling | Far block preparation | Far sessions | Far eligibility | Far routes | Far movement | Far other action execution | Far remaining decisions |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Opening ORIGINAL | 10.38 | 0.263 | 1.880 | 0 | 0.482 | 0.138 | 0.489 | 1.231 | 3.444 |
| Opening REVISED | 32.59 | 0.300 | 4.403 | 1.798 | 1.283 | 0.405 | 1.988 | 2.584 | 13.131 |
| Mature ORIGINAL, quiet | 0.96 | 0.029 | 0.113 | 0 | 0.045 | 0.018 | 0.148 | 0.014 | 0.375 |
| Mature REVISED, busy | 2.58 | 0.036 | 0.267 | 0.085 | 0.085 | 0.018 | 0.133 | 0.176 | 1.274 |

In the REVISED openings 173,260 of 179,896 route requests were strategic. Distant block calls rose from 126,431 under ORIGINAL to 257,013 under REVISED across the same two seeds. Under REVISED, 35,648 calls resolved no round and 121,470 included session invitations. The latter can overlap the former. Far scopes account for 86.1% of the instrumented REVISED opening wall time with explicit observations included. Direct route calls explain about 0.41 elapsed seconds per opening despite the higher request count. Pool preparation and remaining decisions take much more time. Keep this scope definition distinct from the nested feasibility profile above.

Cross-level invitation dispatch averaged 0.662 opening seconds and 0.024 mature seconds under REVISED. The four profile classes in table order left 0.648, 1.751, 0.069 and 0.112 seconds unscoped. Mature far routes numbered 2,822 and 3,815 across the respective ORIGINAL and REVISED pairs. All 16 profiled windows matched the audit pass on initial and final ownership fingerprints, current route state and full final save fingerprints. Both passes matched the archived work and state.
