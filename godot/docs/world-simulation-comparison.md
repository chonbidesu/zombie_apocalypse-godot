# Stage 10 · LEGACY and HYBRID comparison

27 December 2026 · [Progress](world-simulation-progress.md) · [Architecture](world-simulation-design.md) · [Stage 0 reference](world-simulation-baseline.md) · [Checkpoint tables](../reports/world-simulation-stage-10-checkpoints.md)

**Keep LEGACY as the default.** HYBRID substantially reduced opening-day CPU time. The recovery clock still determines how long the player waits, and the rendered samples do not establish smoother play. More importantly, the campaigns do not demonstrate sustained medical service, skill progression and recovery of lost territory. LEGACY is the reference and fallback. It has serious balance problems of its own.

Keep the deadline-aware clock enabled, sleep at 32× and rest at 8×. Leave 64× sleep opt-in. For HYBRID experiments use the current 3/5/10 block radii, 15-minute neighbourhood rounds and 120-minute strategic assessments. These runs kept those settings fixed. They do not establish an optimal cadence. No gameplay, configuration, AI, UI, save format or migration changes were made.

The [survivor follow-up](world-simulation-survivors.md) separates XP earned in each form, traces starts and losses of barricades, and tests which parts of treatment fail when distance, staffing or supplies change.

## Processing and sleep

[12 benchmark observations](../reports/world-simulation-stage-10.jsonl) · [Four rendered repeats](../reports/world-simulation-stage-10-repeats.jsonl) · [Workload and timing boundaries](world-simulation-baseline.md#reproduction)

Fresh Original Malton starts with 2,000 survivor and 2,000 zombie NPCs, natural dormancy and a stationary Private. The day advances 14,400 steps. Sleep recovers 0–50 AP over 15,000 steps. Play includes six searches over 12 game minutes. CPU is process time. Wall is elapsed time. Simulation is time inside instrumented advancement, which overlaps presentation during threaded sleep. Planner counts measure individual utility decisions. Collective work also costs CPU and can request routes.

| Mode | Seed | Workload | CPU s | Wall s | Simulation s | Planner calls | Routes | NPC actions | Peak private MiB |
| --- | ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| LEGACY | 4815 | Day | 31.03 | 31.38 | 31.38 | 291,119 | 61,581 | 93,295 | 200.2 |
| HYBRID | 4815 | Day | 14.80 | 15.40 | 15.40 | 927 | 25,022 | 54,384 | 197.7 |
| LEGACY | 23 | Day | 45.19 | 46.49 | 46.49 | 292,487 | 59,804 | 87,013 | 200.4 |
| HYBRID | 23 | Day | 14.30 | 14.68 | 14.68 | 1,334 | 25,810 | 54,826 | 197.5 |
| LEGACY | 4815 | Uncapped sleep | 33.97 | 34.27 | 34.27 | 305,978 | 65,900 | 100,420 | 225.5 |
| HYBRID | 4815 | Uncapped sleep | 17.02 | 17.44 | 17.44 | 987 | 26,472 | 56,650 | 216.7 |
| LEGACY | 4815 | Rendered sleep | 40.28 | 47.04 | 35.57 | 305,978 | 65,900 | 100,420 | 562.4 |
| HYBRID | 4815 | Rendered sleep | 45.03 | 47.00 | 30.11 | 987 | 26,472 | 56,650 | 576.5 |
| LEGACY | 4815 | Uncapped play | 1.22 | 1.20 | 1.20 | 7,692 | 872 | 6,303 | 196.6 |
| HYBRID | 4815 | Uncapped play | 0.05 | 0.06 | 0.06 | 16 | 74 | 194 | 195.6 |
| LEGACY | 4815 | Rendered play | 4.16 | 12.00 | 1.47 | 7,692 | 872 | 6,303 | 542.5 |
| HYBRID | 4815 | Rendered play | 5.86 | 12.03 | 0.18 | 16 | 74 | 194 | 549.6 |

Opening-day CPU fell by 52% and 68% against the corresponding LEGACY samples. Uncapped sleep was 49% shorter. At 32× the 46.875-second pacing floor left very little room for improvement. The two sleep presentations within each mode produced identical full saves. All LEGACY workloads reproduced Stage 0 actions, planner calls, route requests and RNG states. HYBRID day and sleep save hashes match Stage 9.

### Frame intervals and storage

| Seed 4815 at 60 fps | Frames | p50 ms | p95 ms | p99 ms | Worst ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| LEGACY sleep | 2,821 | 16.67 | 16.68 | 16.70 | 41.50 |
| HYBRID sleep | 2,815 | 16.67 | 16.87 | 17.04 | 102.84 |
| LEGACY play | 715 | 16.67 | 24.02 | 34.13 | 46.09 |
| HYBRID play | 696 | 16.67 | 23.26 | 56.65 | 87.86 |

Nearest-rank intervals include entry and exit. The worst play frames were 315 of 715 for LEGACY and 115 of 696 for HYBRID. Some short fixture checks overlapped the initial benchmark batch. A second pass ran in reverse mode order after the regression and campaign processes exited.

| Rendered repeat | CPU s | Wall s | Simulation s | Frames | p50 ms | p95 ms | p99 ms | Worst ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| HYBRID play | 6.66 | 12.01 | 0.22 | 691 | 16.67 | 25.89 | 56.35 | 75.94 |
| HYBRID sleep | 33.98 | 47.06 | 26.50 | 2,818 | 16.05 | 27.72 | 31.39 | 113.92 |
| LEGACY play | 8.47 | 12.05 | 3.32 | 625 | 16.48 | 50.12 | 61.16 | 76.04 |
| LEGACY sleep | 69.67 | 66.56 | 66.24 | 3,991 | 16.11 | 26.62 | 31.33 | 60.87 |

The last wake frame was slowest in **all four sleeps**. HYBRID exceeded 100 ms at wake twice. LEGACY sustained only 22.54× in its repeat, with 66.24 seconds spent advancing. HYBRID held close to 32× both times. Both repeats preserved the matching action totals, planner and route counts, census, AP, RNG and sleep hashes. The reversal in rendered CPU ordering and play p99 shows how much host load can affect this comparison. Two runs on one machine cannot establish a reliable tail bound. Profile the transition separately and repeat on established sieges.

| Day save | Seed | Bytes | Reload ms | Godot static MiB |
| --- | ---: | ---: | ---: | ---: |
| LEGACY | 4815 | 11,014,989 | 905 | 126.6 |
| HYBRID | 4815 | 10,536,126 | 1,978 | 125.2 |
| LEGACY | 23 | 10,996,089 | 2,030 | 126.5 |
| HYBRID | 23 | 10,541,044 | 1,828 | 125.3 |

Private memory was sampled about every 25 ms during advancement. Static memory is Godot's end-of-advance reading. Both exclude the later second city used to test loading. The smaller HYBRID saves did not consistently load faster. [Final campaign saves](../reports/world-simulation-stage-10-checkpoints.md#activity-and-final-saves) include reloads under concurrent load.

## Campaign design

[Daily observations](../reports/world-simulation-stage-10-campaigns.jsonl) · [Audited simulation](../tests/world_simulation_campaign.gd) · [Balance questions](world-simulation-balance.md)

Each matched pair starts from the same seed with the player stationary, present and vulnerable. No extra training, supplies, forced reanimation or replacement actors. The long runs use unmodified Easy, Medium and Hard population scaling on 30×20 generated maps with one mall and six districts. The smaller maps let both modes reach day 60. They have different geography and a larger fraction of the map near the player. Compare within each pair. The 4,000-NPC custom population uses Original Malton's 100 suburbs. The full city was followed for seven days on both seeds because of the cost of citywide utility AI. Long-run Malton balance remains unverified.

Each campaign advanced continuously from 08:00. The daily owner-side sample reads the stored state at that instant, including any outstanding deferred work. A separate suburb index uses the same statistics for both modes. Reports never become planning inputs. The extra audits, action ledger and concurrent processes make campaign timings unsuitable for throughput comparisons.

* **Population** excludes the player. Dormant bodies, down undead and revivifying humans are separate. Seekers are standing zombies. Deaths include repeat deaths of either side and the player. Human losses count NPC deaths while human. Revival counts injections. A return requires the patient to stand as a human. Skills are purchases since opening. XP is earned before purchases.
* **Services** include public resource building blocks and NecroTech labs. Functionality requires an intact, uninvaded site with usable street or linked access. It does not guarantee power, staff or supplies. Ruin means structural ruin level 3. Barricade bins 0–7 correspond to strength 0, 1, 2–4, 5–7, 8–10, 11–13, 14–16 and 17–21.
* **Collapse** is a daily crossing from green, yellow or orange into red or grey. Grey includes abandonment. **Recovery** is the first subsequent green or yellow observation in that suburb. Re-entry from orange can count another loss before recovery. Starting red or grey alone earns neither count. These are control indicators. They miss shorter episodes and cannot prove irreversibility.
* **Migration** counts paid NPC walks across suburb boundaries, including return trips. Forced disposal and player travel are excluded. HYBRID records entries into roaming horde and dispersal phases, including changes of purpose. Scattered is an event end reason. A siege can disperse without a prior roaming phase. LEGACY has no analogous event ledger, so group counts are unavailable there.

## Long-run balance

[All checkpoints by seed](../reports/world-simulation-stage-10-checkpoints.md) · [Medical inventories and contact](../reports/world-simulation-stage-10-checkpoints.md#medical-service-at-the-final-checkpoint)

### Original Malton with 4,000 NPCs

All **764 checkpoints across 16 campaigns** passed the population, identity, index, reference and reward audits. All 16 final saves reloaded and matched the expected city census, event data, metrics, RNG and clock. No duplication, disappearance, artificial spawning or repeated reward surfaced in the checks. The audits cover selected links and sampled states. They cannot exclude all transient defects.

| Day 7 | LEGACY 4815 | HYBRID 4815 | LEGACY 23 | HYBRID 23 |
| --- | ---: | ---: | ---: | ---: |
| Standing humans | 1,766 | 1,438 | 1,757 | 1,414 |
| Standing zombies | 1,834 | 2,173 | 1,847 | 2,220 |
| Dormant / down / revivifying | 351 / 49 / 0 | 376 / 13 / 0 | 345 / 51 / 0 | 345 / 21 / 0 |
| Deaths / human losses | 804 / 234 | 664 / 562 | 907 / 243 | 725 / 586 |
| Seekers / injections | 221 / 0 | 553 / 0 | 231 / 0 | 567 / 0 |
| Human / zombie purchases | 216 / 21 | 18 / 44 | 268 / 26 | 24 / 50 |
| Standing builders | 39 | 1 | 60 | 0 |
| Barricaded buildings | 578 | 5 | 566 | 6 |
| Held safehouses | 1,111 | 900 | 1,124 | 900 |
| Functional resources of 1,740 | 1,326 | 1,512 | 1,377 | 1,495 |
| Structural ruins of 5,469 | 0 | 0 | 0 | 0 |
| Control losses / recoveries | 20 / 0 | 43 / 0 | 28 / 0 | 51 / 0 |
| NPC border crossings | 32,586 | 22,886 | 32,394 | 23,753 |
| Roaming / dispersal phase entries | — | 2,248 / 4,761 | — | 2,348 / 4,914 |

**Fewer total deaths concealed heavier human losses.** HYBRID lost 28–29% of its 2,000 survivors in a week against 12% in LEGACY. Both HYBRID runs had more accessible resource sites but fewer held shelters. A usable entrance counts even when nobody can maintain it. Only 5–6 buildings retained any barricade in HYBRID, all at level 1. LEGACY had 566–578, also mostly level 1. Across 1,400 suburb-days per mode, LEGACY recorded 3.43 losses of control per 100 suburb-days and HYBRID 6.71. Neither recorded a recovery in the first Malton week.

**Medical access was poor even where patients congregated.** Of 553 and 567 HYBRID seekers, 480 and 490 were on marked blocks. Three standing technicians in each city had extractors and remembered markers. No standing NPC survivor held a syringe. LEGACY had 17 and 15 technicians with one and two syringe carriers respectively. No technician in any of the four cities shared a compartment with a seeker at the final checkpoint. These snapshots identify two immediate obstacles. They cannot reconstruct a week's stock or contact history.

### Custom maps through day 60

These are paired, independent outcomes at day 60. H is standing humans. Each pair lists **LEGACY / HYBRID**. The final columns count cumulative events. New skills include both trees.

| Preset | Seed | H at start | H at day 60 | Ruined blocks | Skills bought | Injections | Losses of control | Recoveries |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Easy | 307 | 43 | 12 / 33 | 103 / 0 | 32 / 0 | 2 / 0 | 30 / 22 | 1 / 4 |
| Easy | 4815 | 43 | 16 / 33 | 0 / 0 | 12 / 3 | 0 / 0 | 17 / 26 | 0 / 6 |
| Medium | 307 | 90 | 22 / 48 | 161 / 85 | 69 / 11 | 1 / 0 | 15 / 26 | 0 / 2 |
| Medium | 4815 | 90 | 8 / 14 | 170 / 187 | 66 / 20 | 5 / 0 | 12 / 20 | 0 / 0 |
| Hard | 307 | 32 | 4 / 15 | 0 / 0 | 6 / 0 | 0 / 0 | 5 / 8 | 0 / 0 |
| Hard | 4815 | 32 | 6 / 15 | 0 / 0 | 2 / 1 | 0 / 0 | 6 / 4 | 0 / 0 |

HYBRID retained more humans on every small map. That advantage coincided with very little progression. Across these six campaigns LEGACY bought 114 human and 73 zombie skills, HYBRID nine and 26. LEGACY recorded eight injections and eight returns. HYBRID recorded none. Easy 307 and Hard 307 had no HYBRID purchases by either side after 60 days. There were no Hard ruins despite few surviving humans. The absence of ruins alone gives a misleading picture of control.

Across 2,160 custom-map suburb-days per mode, LEGACY recorded 3.94 losses and 0.05 recoveries per 100 suburb-days. HYBRID recorded 4.91 losses and 0.56 recoveries. Medium 4815 was especially severe. From day 30 to day 60, HYBRID fell from 48 to 14 standing humans and from 32 to five functional resource blocks. Ruins rose from 55 of 248 blocks (22.2%) to 187 (75.4%). Neither mode recorded a recovery on this map. Conversely, both HYBRID Easy cities recovered control repeatedly. These divergent outcomes and the weak medical response do not establish a sustainable equilibrium. No sampled city ran out of standing humans entirely. A finite run cannot prove that losses are permanent. Prioritize supply trips, patient and technician survival, and sustained reclamation in the [balance plan](world-simulation-balance.md). Retest on additional seeds, moving players and full-size late cities before changing defaults.

## Mechanical fidelity and risks

[Regression results including initial failures](../reports/world-simulation-stage-10-regression.jsonl) · [240 paired observations](../reports/world-simulation-stage-10-neighbourhood.jsonl)

All 64 existing test scripts ran with the project default. Scripts that configure their own modes retained those overrides. Nineteen gameplay suites also ran from a copy configured for HYBRID. All final checks passed, including 11,053 ordered worker actions and a 21-day strategic run with 50 identities and 1,725 crossings. The five neighbourhood cohorts met their existing comparison bounds on 24 seeds each. The defended hospital still averaged 207.96 attacks and 2.33 deaths in HYBRID against 172.92 and 1.83 in LEGACY. Both staffed revival controls averaged one injection. Both ruined building controls restored power and strength 10.

Four original scripts exposed issues under the extra HYBRID configuration. The raw results retain the original failures and the final results. Only test setup and coverage changed.

* [Call hearing](../tests/content_expansion_test.gd) replaced a 10×10 map with 22×10 blocks without rebuilding the indexes. This caused 20 out-of-range script errors despite a zero exit code. The fixture now generates the actual 22×10 geography at startup. [Supply travel](../tests/survival_test.gd) left a standing engineer with a downed actor's minute-999999 deadline. Restoring readiness let the engineer depart, search, return and install a generator.
* [Marker replay](../tests/simulation_test.gd) expected an individual wake within five steps on a neighbourhood block. The original and reload both reached site 34 on the next 15-minute round. [Marked treatment](../tests/dna_medical_test.gd) expected the remote Malton medic and patient to take individual turns before their suburb assessment. All original short-deadline assertions passed with full detail. The revised tests retain them on active sites and independently check the inactive paths. In the strategic case the patient stood at minute 744, **264 game minutes after death**, with six NPC actions. This is significant latency even when legal treatment succeeds.

The [Stage 10 suite](../tests/world_simulation_validation_test.gd) uses real actions and the [instrumented fixture](../tests/neighbourhood_fixture.gd). Its 835 checks passed. In both modes the same 128 active zombies made 296 decisions and 296 actions in six minutes, breached a strength-21 hospital and reached the player. This was a headless stress case. It provides no rendered frame bound. Other cases cover a lone survivor, a survivor-only group, blocked and legal entry, a completely ruined 100-building district, an undead-only NPC population with no reviver and a Brain Rot seeker. No worker, repair or injection appeared without a source.

* **Ownership and rewards.** The daily audit reconciles the original identities, spatial and population indexes, event participants, item IDs, selected actor and site references, action totals, XP, purchases, deaths and injections. It checks walking counts against HYBRID arrivals and departures. Repeated materialization through 24 alternating strategic and neighbourhood promotions retained the same two IDs and one sample reward. Brain Rot blocked the unpowered revival. A powered lab consumed one syringe and ten AP. Switching back to LEGACY did not replay it.
* **Information.** The technician's first choice matched with an unseen occupied or empty marker. The [strategic suite](../tests/strategic_test.gd) varies hidden prey and player locations. [Medical tests](../tests/dna_medical_test.gd) cover scan cooldowns and private reports. These probes cover specific channels. They cannot rule out every possible leak.
* **Intervention.** The [event suite](../tests/world_events_test.gd) follows player entry, injection of a siege participant, departure and pursuit, as well as aid and equipment transfers during shelter work. It checks interrupted loads, stale event references, overlapping calls and assignment release. The [population suite](../tests/population_registry_test.gd) exercises corrupt and missing records. The [clock](../tests/deadline_clock_test.gd) and [worker](../tests/threaded_sleep_test.gd) suites compare interruptions, ordered actions and save continuation.
* **Migration caveat.** Both checked-in [loot and trust](../test-loot-trust-save.json) and [survival](../test-survival-save.json) v3 saves lack sex fields. The existing loader assigns them and runs name normalization. **22 of 32 NPC names changed in each file** in both modes. This includes established names as well as placeholders. IDs, occupations, location, health, form, skill lists, inventory, XP and AP passed the migration checks. The v10 reload and split 90-minute continuation reproduced actor records, metrics and RNG. Resolve the identity policy before claiming full historical fidelity. No original v1 or v2 files were available. Reconstructed variants of each v3 file exercised the legacy text history and scheduling path for v1 and the structured v2 path. Original v1 and v2 compatibility remains an open check.

## Reproduction

Use the imported Godot 4.7.2 .NET Debug project and engine path from [Stage 0](world-simulation-baseline.md#reproduction). From the repository root in PowerShell 7, run the two performance batches per mode before any diagnostics. Combine the four printed JSONL files in order as `godot/reports/world-simulation-stage-10.jsonl`. The campaign runner produces a separate JSONL file. Pass that path to the summary script to verify the sibling saves and generate the daily evidence and tables. Omit the path to recheck the published JSONL alone.

```powershell
foreach ($mode in 'LEGACY','HYBRID') {
    ./godot/tools/world_simulation_baseline.ps1 -GodotPath $engine -SimulationMode $mode -Populations 4000 -Seeds 4815 -Cases day,sleep,ui-sleep,play,ui-play
    ./godot/tools/world_simulation_baseline.ps1 -GodotPath $engine -SimulationMode $mode -Populations 4000 -Seeds 23 -Cases day
}
# Combine the two repeat outputs separately as world-simulation-stage-10-repeats.jsonl
foreach ($mode in 'HYBRID','LEGACY') {
    ./godot/tools/world_simulation_baseline.ps1 -GodotPath $engine -SimulationMode $mode -Populations 4000 -Seeds 4815 -Cases ui-play,ui-sleep
}
$output = ./godot/tools/world_simulation_campaign.ps1 -GodotPath $engine -Workers 8
$campaignPath = ($output | Where-Object { $_ -like 'Results in *' }) -replace '^Results in ', ''
node godot/tools/summarize_world_simulation.mjs $campaignPath
```

For regression, run each `godot/tests/*_test.gd` and `neighbourhood_comparison.gd` in a fresh process with isolated APPDATA and LOCALAPPDATA. Use a disposable imported project copy because older tests write previews and fixture files. The [regression JSONL](../reports/world-simulation-stage-10-regression.jsonl) identifies the rendered suites and the 19 extra HYBRID cases. Use `--script res://tests/<suite>.gd --audio-driver Dummy` with `--headless` for non-rendered cases. Check exit codes and engine logs for errors. Change only `simulation/levels/mode` in the copy for the extra HYBRID cases.

The [campaign runner](../tools/world_simulation_campaign.ps1) defaults to one worker. Reduce concurrency on shared machines. Each process owns a separate city and save directory. The [summary script](../tools/summarize_world_simulation.mjs) checks coverage, accounting, matched openings, first-day results against the timed runs, prior evidence and paired presentation before writing tables.
