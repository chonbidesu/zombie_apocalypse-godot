# NPC behaviour baseline · B0 through B11

[B11 comparison](npc-behaviour-comparison.md) · [Measurements and reproduction](#b11-measurements) · 31 December 2026

[B10 preferences and local coordination](#b10-measurements) · 31 December 2026

[B9 paired campaigns and scheduling audit](#b9-measurements) · [Survivor follow-up](#b9-follow-up) · [Strategic-only study](#b9-strategic-only-campaigns) · 30 December 2026

28 December 2026 · [Definitions](npc-behaviour-design.md) · [Progress](npc-behaviour-progress.md) · [Stage 10 comparison](world-simulation-comparison.md)

**HYBRID survivors earned more XP per AP spent and much less XP per day alive.** They spent 74% of their standing time idle at the AP cap and made far fewer armed contacts. A useful change must be judged against exposure, income, survival and treatment together. B0 introduces no gameplay improvement or regression.

See [B1 measurements](#b1-measurements), [B2 measurements](#b2-measurements), [B3 measurements](#b3-measurements), [B4 measurements](#b4-measurements), [B5 measurements](#b5-measurements), [B6 measurements](#b6-measurements), [B7 measurements](#b7-measurements), [B8 measurements](#b8-measurements) and [B8 balance measurements](#b8-balance-measurements) for REVISED results. Earlier sections describe the frozen B0 reference.

## Performance

[Raw process and engine measurements](../reports/npc-behaviour-b0-performance.jsonl) · [Stage 10 timings](../reports/world-simulation-stage-10.jsonl)

Windows, i5-13400F, 16 logical CPUs, Godot 4.7.2 stable .NET ed1daf0bf, imported 0.2.4 Debug project based on `4e22457bc9dc57e3c9c8ce3a06aac960528a36e8`. One sequential headless observation per combination before diagnostic campaigns. Original Malton, 2,000 humans and 2,000 zombies with natural dormancy, stationary Private from 08:00, deadline clock, default radii and intervals. Each cell gives process CPU / elapsed wall seconds for 14,400 steps. No B0 observer in timed runs.

| Mode | Seed | Stage 10 | B0 ORIGINAL | B0 REVISED | Actions in all three |
| --- | ---: | ---: | ---: | ---: | ---: |
| LEGACY | 4815 | 31.03 / 31.38 | 30.86 / 31.28 | 30.52 / 30.96 | 93,295 |
| LEGACY | 23 | 45.19 / 46.49 | 30.81 / 31.08 | 30.70 / 31.28 | 87,013 |
| HYBRID | 4815 | 14.80 / 15.40 | 7.48 / 7.55 | 7.55 / 7.58 | 54,384 |
| HYBRID | 23 | 14.30 / 14.68 | 7.44 / 7.53 | 7.50 / 7.53 | 54,826 |

All eight day saves reproduced their Stage 10 hashes. Differences between the B0 policies are within 1.2% on these samples. Both use exactly the same code path. Host load and run order limit cross-run attribution, especially against the earlier results. No new throughput optimization was implemented. Rendered wake, sleep and pacing retain the [Stage 10 reference](world-simulation-comparison.md#processing-and-sleep).

## Behaviour on matched campaigns

[Checkpoint data](../reports/npc-behaviour-b0-campaigns.jsonl) · [Stage 10 full daily matrix](../reports/world-simulation-stage-10-campaigns.jsonl) · [Survivor investigation](world-simulation-survivors.md)

The ORIGINAL observer reproduced the shared gameplay fields of all 276 daily records, including openings and eight final save hashes. Each city passed the original daily audits and final reload. The published B0 subset includes days 0, 1 and 7 plus 30 and 60 where available. REVISED was also checked directly against ORIGINAL through the first week of both Medium pairs, including all new counters at 32 checkpoints. Longer comparisons below use ORIGINAL. Parallel diagnostic runs are excluded from CPU comparisons.

| Map and endpoint | Seed | Humans standing | Human AP spent | Human XP | XP per survivor-day | Human purchases | Outside human deaths |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Malton day 7 | 4815 | 1,766 / 1,438 | 640,341 / 197,171 | 75,549 / 28,787 | 5.66 / 2.32 | 216 / 18 | 170 / 526 |
| Malton day 7 | 23 | 1,757 / 1,414 | 614,622 / 193,636 | 80,622 / 30,247 | 6.09 / 2.44 | 268 / 24 | 171 / 556 |
| Medium day 60 | 4815 | 8 / 14 | 101,107 / 17,496 | 6,957 / 2,679 | 3.42 / 0.95 | 37 / 3 | 52 / 49 |
| Medium day 60 | 307 | 22 / 48 | 96,798 / 11,368 | 7,635 / 1,949 | 3.29 / 0.50 | 43 / 2 | 36 / 33 |

Pairs above are LEGACY / HYBRID. Medium uses 30×20 generated maps, one mall and ordinary Medium scaling. All subsequent Malton totals combine the two weeks, excluding actor zero. Commands and XP follow the form at execution. Exposure uses actual standing time, including partial days.

| Malton standing survivor measure | LEGACY | HYBRID |
| --- | ---: | ---: |
| Survivor-days | 26,581.4 | 24,799.6 |
| XP per AP spent / per survivor-day | 0.124 / 5.88 | 0.151 / 2.38 |
| AP earned / lost to cap | 1,219,637 / 642,752 | 368,974 / 897,405 |
| AP spent / still held by survivors | 1,254,963 / 156,869 | 390,807 / 136,509 |
| Idle share of standing time at 50 AP | 51.11% | 73.75% |
| Sessions opened / still open | 191,672 / 2,361 | 17,380 / 2,720 |
| Recovery endings / in-session deaths | 189,295 / 16 | 13,637 / 1,023 |
| Unsafe endings / all human deaths | 1,096 / 477 | 1,108 / 1,148 |
| AP fighting / healing / extracting | 203,282 / 6,645 / 3,659 | 92,370 / 4,500 / 3,678 |
| AP travelling / searching / building barricades | 581,171 / 439,160 / 6,429 | 62,454 / 221,280 / 790 |
| AP reloading / injecting / other | 3,559 / 0 / 11,058 | 628 / 0 / 5,107 |
| Armed / unready contact opportunities | 244,253 / 78,403 | 71,891 / 69,639 |
| Unready contacts with legal reload | 7,972 | 900 |
| Attacks damaging a target / attempts | 38,692 / 203,282 | 13,961 / 92,370 |
| Legal healing opportunities / heals | 35,048 / 6,645 | 4,826 / 4,500 |
| Weapons acquired / shots fired | 44,121 / 24,054 | 21,435 / 7,660 |
| Equipped / ready at census | 3,271 / 3,238 | 1,743 / 1,728 |
| Loaded rounds / pistol clips / shells retained | 2,913 / 1,050 / 995 | 5,267 / 1,133 / 526 |

A session can spend many hours waiting for work. Frequent recovery after a small expenditure can instead create many short sessions. Death during recovery counts as a death outside a session. Opening stock was 200,000 AP per mode among survivors. When someone dies their AP follows them into the downed group. The conservation check spans all forms. Opportunities count repeated decisions, with a shared pre-round sample for collective work. A target can be gone by a worker's turn.

| HYBRID survivor level | AP spent | XP | Idle at cap | Armed / unready contacts | Funded / bought | Outside deaths |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| ACTIVE | 3,735 | 630 | 56.2% | 884 / 376 | 2 / 2 | 3 |
| NEIGHBOURHOOD | 4,027 | 971 | 96.3% | 459 / 2,507 | 1 / 1 | 7 |
| STRATEGIC | 383,045 | 57,433 | 72.7% | 70,548 / 66,756 | 67 / 39 | 1,072 |

Levels contain different people and hazards. The stationary player gives a small active sample. Neither these totals nor the idle shares identify a causal effect of dispatch frequency.

### Funding and medical service

* **Malton training.** 375 LEGACY and 69 HYBRID individuals reached an affordable target. Counting later targets gives 485 / 70 episodes. Purchases resolved 484 / 42 with a mean wait of 11.7 / 287.7 game minutes among completed purchases. Death ended 0 / 27 episodes. One remained pending in each mode. Among HYBRID assistants, 31 funded Lab Experience, 15 bought it, 15 died before purchase and one remained waiting. Of 360 assistant deaths, 345 occurred outside.
* **Malton supplies.** Survivors found 1 / 0 extractors, discarded 210 / 99 and held 274 / 115 at census. They found and retained 4 / 0 syringes. None were manufactured or consumed. The earlier staffed-only census counted three LEGACY carriers. A person remembering a site counts once per type. 739 / 230 standing survivors remembered a lab and all 3,523 / 2,852 remembered a marker.
* **Malton contact.** Seekers reached a marked street 427 / 970 times. Technicians made 383 / 13 departures to the street and 409 / 12 entries indoors. Lab departures and arrivals were 17 and 18 in LEGACY and both zero in HYBRID. No technician reached a marked street or injected a patient in either mode. These transitions alone cannot establish why someone travelled.
* **Medium service.** Across both 60-day pairs, LEGACY found nine syringes, injected six patients and saw six stand. Five reached observed safety on 4815. One on 307 died first. HYBRID recorded zero for all these outcomes. Neither mode manufactured a syringe. Standing time idle at cap was 54.4% / 93.9%. These maps provide a positive treatment control even though neither Malton week had an injection.

## Controls and replication

[Observed trials](../reports/npc-behaviour-b0-opportunities.jsonl) · [Regression results](../reports/npc-behaviour-b0-regression.jsonl) · [B0 tests](../tests/npc_behaviour_test.gd) · [Verifier](../tools/verify_npc_behaviour.mjs)

Each policy reproduced all 210 Stage 10 outcomes, including first-command times, and matched the other policy's B0 counters. The retained data store one copy. Fourteen cases × seeds 23, 307 and 4815 × five schedules include active parity, ordinary and accelerated strategic assessment, live threat, ammo, shelter, funding and medical work. A supplied worker took 243 minutes for an adjacent marker under ordinary strategic timing and 123 at the 60-minute setting. The fixture holds the target busy, so use the campaign or positive controls for subsequent recovery. The 17 headless regression suites passed 9,433 checks.

From the root use the [Stage 0 engine path and import](world-simulation-baseline.md#reproduction), PowerShell 7 and Node 24. Run `node godot/tools/verify_npc_behaviour.mjs` alone to recheck published evidence. The following refreshes B0 files on the reference implementation. Run timing before other workloads. Future decision experiments should write separate reports.

```powershell
$timing = foreach ($policy in 'ORIGINAL','REVISED') {
    foreach ($mode in 'LEGACY','HYBRID') {
        ./godot/tools/world_simulation_baseline.ps1 -GodotPath $engine -SimulationMode $mode -BehaviourPolicy $policy -Populations 4000 -Seeds 4815,23 -Cases day
    }
}
$timing | Where-Object { $_ -like 'Results in *' } | ForEach-Object {
    Get-Content ($_ -replace '^Results in ','')
} | Set-Content -Encoding utf8 godot/reports/npc-behaviour-b0-performance.jsonl
$runner = './godot/tools/world_simulation_campaign.ps1'
$full = & $runner -GodotPath $engine -Workers 8 -BehaviourDiagnostics
$cases = foreach ($mode in 'LEGACY','HYBRID') {
    foreach ($seed in 4815,307) { "$mode $seed random medium 7" }
}
$week = & $runner -GodotPath $engine -Workers 4 -BehaviourDiagnostics -BehaviourPolicy REVISED -Cases $cases
$paths = (@($full) + @($week) | Where-Object { $_ -like 'Results in *' }) -replace '^Results in ', ''
$console = $engine.Replace('.exe','_console.exe')
$dir = (New-Item -ItemType Directory -Force godot/.runtime/b0-check).FullName
foreach ($policy in 'ORIGINAL','REVISED') {
    & $console --headless --path godot --audio-driver Dummy --log-file "$dir/$policy.log" --script res://tests/npc_behaviour_opportunities.gd -- $policy
    if ($LASTEXITCODE) { throw "Failed $policy trials" }
}
node godot/tools/verify_npc_behaviour.mjs $paths[0] "$dir/ORIGINAL.log" "$dir/REVISED.log" $paths[1]
```

**Reserved holdouts.** Seeds 10973 and 84239 were selected independently of the matched runs and left unrun. The campaign runner's explicit `-Holdout` switch selects both modes, Malton weeks and Easy, Medium and Hard 60-day custom maps. Use each policy separately after freezing future decisions. Keep holdouts out of ordinary development, tuning and B0 verification. Longer Malton, moving players, repeated transitions, late sieges and rendered wake stalls remain open.

## B1 measurements

28 December 2026 · [Decisions](npc-behaviour-design.md#b1--revised-only) · [Campaigns](../reports/npc-behaviour-b1-campaigns.jsonl) · [Carrier census](../reports/npc-behaviour-b1-carriers.jsonl) · [B0 checkpoints](../reports/npc-behaviour-b0-campaigns.jsonl)

**All 560 original assistants in each mode still had a scanner after seven days.** More assistants survived in both modes. LEGACY earned more DNA XP. HYBRID earned substantially less, even with more living assistants. The defaults remain unchanged.

Original Malton with 2,000 survivors and 2,000 zombies, stationary Private, natural dormancy, default clock, radii and intervals. Each cell compares archived B0 ORIGINAL with B1 REVISED on the same opening. Seeds 4815 and 23 started with 303 and 257 assistants respectively. Counts exclude the player. Standing means human and up at day seven. DNA earnings include work by assistants who subsequently died.

| Mode | Seed | Standing assistants | Standing carriers | Successful extractions | DNA XP | Assistant deaths outside |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| LEGACY | 4815 | 262 → 269 | 146 → 269 | 1,939 → 3,482 | 7,756 → 13,928 | 30 → 24 |
| LEGACY | 23 | 207 → 230 | 127 → 230 | 1,720 → 3,066 | 6,880 → 12,264 | 37 → 17 |
| HYBRID | 4815 | 106 → 298 | 58 → 298 | 1,998 → 1,093 | 7,992 → 4,372 | 187 → 1 |
| HYBRID | 23 | 94 → 256 | 57 → 256 | 1,680 → 938 | 6,720 → 3,752 | 158 → 1 |

* **Retention.** The [verifier](../tools/verify_npc_behaviour_b1.mjs) matched all eight endpoint saves to their campaign hashes before counting people with at least one extractor. Across all forms, LEGACY carriers rose from 350 to 560 and HYBRID from 461 to 560. B0 LEGACY had 274 scanners on 273 standing carriers. B1 had 503 on 499. LEGACY drops fell from 210 to two and HYBRID from 99 to zero. The two drops disposed of spares.
* **Income.** Extraction always pays four XP. Counts use actual extraction XP divided by four, checked against the new campaign action ledger. Assistant DNA XP per standing assistant-day went from 4.04 to 6.96 in LEGACY and 5.33 to 2.08 in HYBRID. Standing technicians changed from 32 to 106 and six to one. Two LEGACY injections occurred on 4815 under the existing treatment rules. The other three weeks had none.
* **Wider costs.** Total standing humans rose from 3,523 to 3,573 in LEGACY and 2,852 to 3,493 in HYBRID. Human attack attempts fell from 203,282 to 147,267 and 92,370 to 45,639. Total human XP fell from 156,171 to 146,950 and 59,034 to 38,370. XP per standing survivor-day fell from 5.88 to 5.50 and 2.38 to 1.44. HYBRID human purchases fell from 42 to 11. Fewer exposed decisions can also mean fewer income opportunities. These paired runs cannot isolate each rule's contribution.

### Controlled opportunities

[B1 trials](../reports/npc-behaviour-b1-opportunities.jsonl) · [B0 trials](../reports/npc-behaviour-b0-opportunities.jsonl) · [Test results](../reports/npc-behaviour-b1-regression.jsonl)

All 210 ORIGINAL outcomes matched B0 including counters. Each REVISED active HYBRID trial matched its LEGACY counterpart. In the three live untagged 120-minute strategic trials, assistants left at minute 120, sampled at 123 and entered at 126. They made zero attacks versus 19–25 each at B0. All ended inside at 48–50 HP. Neighbourhood workers entered at minute 21, then escaped later breaches into streets without nearby cover. They finished outside at 48–50 HP. Returning once does not guarantee safety. Each close and adjacent supplied treatment control still delivered one injection. The distant remembered controls delivered none.

The [extended suite](../tests/survivor_b1_opportunities_test.gd) adds full packs, duplicates, trusted transfers and gifts, exact action sequences and AP for success, Brain Rot refusal, an intervening sample, multiple samples, low reserves, changed barricades, ruins, outdoor healing and a v10 continuation during Free Running. The 22 suites passed 9,942 checks. The environment/inventory UI test ran its 91 assertions headlessly with the screenshot callback replaced by a one-frame wait because a headless renderer never emits the post-draw signal.

### Opening-day CPU

[Raw B1 timings](../reports/npc-behaviour-b1-performance.jsonl) · [B0 timings](../reports/npc-behaviour-b0-performance.jsonl)

Same Windows i5-13400F, 16 logical CPUs, Godot 4.7.2 stable .NET, imported 0.2.4 Debug project. Sequential headless, 14,400 steps without observers after the diagnostic runs completed. Seconds are process CPU / elapsed wall. The first column of figures is the archived B0 ORIGINAL reference.

| Mode | Seed | B0 | ORIGINAL rerun | REVISED | Actions ORIGINAL → REVISED |
| --- | ---: | ---: | ---: | ---: | ---: |
| LEGACY | 4815 | 30.86 / 31.28 | 31.84 / 32.41 | 30.52 / 30.91 | 93,295 → 83,582 |
| LEGACY | 23 | 30.81 / 31.08 | 30.84 / 31.33 | 30.53 / 31.00 | 87,013 → 79,420 |
| HYBRID | 4815 | 7.48 / 7.55 | 7.50 / 7.62 | 7.23 / 7.29 | 54,384 → 46,719 |
| HYBRID | 23 | 7.44 / 7.53 | 7.36 / 7.52 | 7.17 / 7.26 | 54,826 → 48,042 |

All four ORIGINAL day hashes matched B0. REVISED matched the corresponding observed day-one action counts and RNG states. Mean CPU changed from 31.34 to 30.52 seconds in LEGACY and 7.43 to 7.20 in HYBRID. One observation per cell and fewer actions limit any claim about planning efficiency.

### Reproduction

Use the B0 environment and command blocks above, keeping the B0 files intact. Save the eight timings as `npc-behaviour-b1-performance.jsonl`. Use the same two opportunity log commands with a separate directory. For the campaign batch and offline checks run

```powershell
$cases = foreach ($mode in 'LEGACY','HYBRID') {
    foreach ($seed in 4815,23) { "$mode $seed malton 4000 7" }
}
$result = ./godot/tools/world_simulation_campaign.ps1 -GodotPath $engine -Workers 4 -BehaviourDiagnostics -BehaviourPolicy REVISED -Cases $cases
$batch = ($result | Where-Object { $_ -like 'Results in *' }) -replace '^Results in ', ''
& $console --headless --path godot --audio-driver Dummy --log-file "$dir/b1.log" --script res://tests/survivor_b1_opportunities_test.gd
node godot/tools/verify_npc_behaviour_b1.mjs $batch "$dir/ORIGINAL.log" "$dir/REVISED.log"
node godot/tools/verify_npc_behaviour_b1.mjs
```

The optional fourth input is the complete B0 campaign batch path to recount the old saves. Otherwise the verifier retains the published B0 carrier rows. With no inputs it checks the archived results. Daily audits covered all 32 B1 observations and four final reloads. Published checkpoints retain days 0, 1 and 7. These development seeds do not establish general balance. No holdout, moving-player, long custom-map or rendered timing runs were added.

## B2 measurements

28 December 2026 · [Session design](npc-behaviour-design.md#b2--ap-sessions-under-revised) · [Controlled trials](../reports/npc-behaviour-b2-opportunities.jsonl) · [Campaigns](../reports/npc-behaviour-b2-campaigns.jsonl) · [Timings](../reports/npc-behaviour-b2-performance.jsonl) · [Regression results](../reports/npc-behaviour-b2-regression.jsonl)

**Travellers reached productive work sooner. More humans survived, but HYBRID survivors spent 88.30% of their standing time idle at 50 AP.** Keep REVISED experimental. These comparisons include B1's equipment and field safety decisions.

### Treatment after walking

The same adjacent, stationary patient on seeds 23, 307 and 4815 received one injection per trial. The worker used one AP each for departure, movement, extraction and ordinary injection. Elapsed game minutes below are relative to fixture start. All 210 ORIGINAL rows matched [B0](../reports/npc-behaviour-b0-opportunities.jsonl). All 42 REVISED active HYBRID controls matched LEGACY. Distant remembered patients still received no service.

| Schedule | B0 injection | B2 leave | Walk | Sample | Injection | Back inside |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Neighbourhood | 33 | 15 | 18 | 21 | 24 | 30 |
| Strategic 120 | 243 | 120 | 123 | 126 | 129 | 135 |
| Strategic 60 | 123 | 60 | 63 | 66 | 69 | 75 |

The [B2 suite](../tests/npc_ap_session_test.gd) exercises partial budgets, both recovery thresholds, danger, lost scanners, changed targets, inaccessible entrances, cooldowns, death, revival, repeated misses, free actions, promotion, demotion and walking between levels. Eleven concurrent travellers all searched without advancing an unrelated resident's turn. A five-block test exposed an early return before the first search. The final policy reserves follow-up turns for withdrawal after an affordable attempt and allows four more invitations for distant supply outings. The reported HYBRID weeks were rerun after that change. LEGACY has no collective invitations.

Fixed-step reloads matched deadline-driven action traces and RNG in all four schedules and on a generated Medium city across midnight. A parked actor's random opening minute rounded slightly through JSON. Tests require the same integer deadline and a difference below 10⁻⁹ minutes. The older inventory UI suite ran its 91 assertions with the two screenshot callbacks reduced to a frame wait under headless rendering.

### Paired Original Malton weeks

Each row combines two stationary-player campaigns, seeds 4815 and 23. Original Malton with 2,000 survivors and 2,000 zombies per seed, natural dormancy, 08:00 Private, default radii, clock and intervals. The player is excluded. Survivor spending and income are attributed at execution. Per-day rates use standing time. [B0](../reports/npc-behaviour-b0-campaigns.jsonl) and [B1](../reports/npc-behaviour-b1-campaigns.jsonl) are archived comparisons. The four B2 weeks passed 32 daily audits including initial conditions, AP accounting, identity, population and four final reloads. Published rows retain days 0, 1 and 7.

| Mode and policy | Standing | AP spent | AP per survivor-day | Idle at cap | XP per survivor-day | Purchases | Injections / stands |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| LEGACY B0 | 3,523 | 1,254,963 | 47.21 | 51.11% | 5.88 | 484 | 0 / 0 |
| LEGACY B1 | 3,573 | 1,210,333 | 45.30 | 52.77% | 5.50 | 486 | 2 / 2 |
| LEGACY B2 | 3,611 | 1,202,302 | 44.70 | 49.70% | 5.56 | 494 | 6 / 6 |
| HYBRID B0 | 2,852 | 390,807 | 15.76 | 73.75% | 2.38 | 42 | 0 / 0 |
| HYBRID B1 | 3,493 | 372,084 | 13.97 | 76.33% | 1.44 | 11 | 0 / 0 |
| HYBRID B2 | 3,920 | 252,876 | 9.13 | 88.30% | 1.26 | 22 | 0 / 0 |

* **LEGACY.** On 4815 / 23, 1,788 / 1,823 humans stood at day seven. Survivor AP spent travelling rose from 581,171 to 626,293 across both seeds. Search AP fell from 439,160 to 388,563 and combat AP from 203,282 to 155,538. Survivors earned 1,174,183 AP and lost 695,615 to the cap. XP fell from 156,171 to 149,576.
* **HYBRID.** On 4815 / 23, 1,958 / 1,962 humans stood at day seven. Outside human deaths fell from 1,082 to 27. Travel AP rose from 62,454 to 81,955, search AP fell from 221,280 to 117,177 and combat AP from 92,370 to 44,264. Survivors earned 249,060 AP and lost 1,221,244 to the cap. XP fell from 59,034 to 34,905. Five standing technicians remained. The controlled latency improvement did not produce a city injection.
* **Other forms.** Standing non-seeker zombie spending changed from 797,945 to 801,408 in LEGACY and 785,693 to 783,398 in HYBRID. HYBRID zombie combat AP fell from 153,934 to 58,780 and XP from 118,903 to 41,738. Total spending across all NPC forms changed from 2,098,420 to 2,045,299 in LEGACY and 1,225,969 to 1,065,261 in HYBRID.

The short job limits, earlier returns and different exposure all matter to interpreting these results. Faster arrival does not identify new work once a safe worker has exhausted known leads. The campaigns cannot isolate each cause. They leave questions about underused AP, progression, longer sieges, moving players and late medical service. The independent holdouts remain unused.

### Opening-day scheduler and CPU

Windows i5-13400F, 16 logical CPUs, imported Godot 4.7.2 stable .NET ed1daf0bf, project 0.2.4 Debug. One sequential headless day of 14,400 steps per setting and seed without campaign observers. Setup, loading and saves excluded. [B0](../reports/npc-behaviour-b0-performance.jsonl) and [B2](../reports/npc-behaviour-b2-performance.jsonl) workloads match. CPU and wall times are means in seconds per day. Counts sum both days. Planner calls count detailed turns. Collective rounds include restricted arrivals.

| Mode and policy | CPU / wall | Planner calls | Collective actions | Collective rounds | All actions | Clock steps skipped | A* searches |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| LEGACY B0 | 30.84 / 31.18 | 583,606 | 0 | 0 | 180,308 | 45 | 14,858 |
| LEGACY ORIGINAL rerun | 31.09 / 31.45 | 583,606 | 0 | 0 | 180,308 | 45 | 14,858 |
| LEGACY REVISED | 30.30 / 30.66 | 577,788 | 0 | 0 | 157,691 | 73 | 11,358 |
| HYBRID B0 | 7.46 / 7.54 | 2,261 | 108,769 | 110,988 | 109,210 | 23,964 | 14,586 |
| HYBRID ORIGINAL rerun | 7.60 / 7.64 | 2,261 | 108,769 | 110,988 | 109,210 | 23,964 | 14,586 |
| HYBRID REVISED | 8.58 / 8.63 | 2,362 | 99,902 | 120,244 | 100,507 | 23,978 | 19,911 |

* All four ORIGINAL save hashes reproduced B0. REVISED matched day-one actions, detailed calls, route counts and RNG from the diagnostic runs. The day benchmark reports new or changed objectives as `session_plans` and all saved budget updates as `session_estimates`. LEGACY recorded 28,611 objectives and 78,892 updates. HYBRID recorded 19,619 and 47,017.
* HYBRID still assessed 1,200 suburbs per simulated day. Neighbourhood / strategic actions changed from 3,716 / 105,053 to 2,601 / 97,301. The two days generated 47,310 requests. Ordinary work, replacement, promotion and interruptions can consume or cancel requests. 38,506 invitees in 34,997 additional rounds made 37,290 actions, already included in the totals. LEGACY issued zero requests.
* HYBRID CPU rose 15.0% against archived B0 and 12.8% against the fresh ORIGINAL control. Fewer actions did not offset more dispatches and more uncached route searches. Total route queries fell from 50,832 to 43,360. LEGACY CPU fell 1.7% against B0 with fewer actions. REVISED HYBRID took 71.7% less CPU than REVISED LEGACY. One sample per cell cannot establish an efficiency trend. No rendered or recovery timing changes were measured.

### Reproduce B2

Use the B0 timing loop above with the output filename changed to `npc-behaviour-b2-performance.jsonl`. Keep the original files intact. Use the B1 four-case campaign command and the B0 opportunity commands for both policies in a fresh log directory. The following checks all daily rows before publishing the matched subset. With no arguments the [verifier](../tools/verify_npc_behaviour_b2.mjs) checks the archived subset and paired timings.

```powershell
& $console --headless --path godot --audio-driver Dummy --log-file "$dir/b2.log" --script res://tests/npc_ap_session_test.gd
node godot/tools/verify_npc_behaviour_b2.mjs $batch "$dir/ORIGINAL.log" "$dir/REVISED.log"
node godot/tools/verify_npc_behaviour_b2.mjs
```

## B3 measurements

28 December 2026 · [Combat decisions](npc-behaviour-design.md#b3--survivor-combat-expeditions-under-revised) · [Daily combat ledger](../reports/npc-behaviour-b3-combat.jsonl) · [B3 checkpoints](../reports/npc-behaviour-b3-campaigns.jsonl) · [Opportunity trials](../reports/npc-behaviour-b3-opportunities.jsonl) · [Regression results](../reports/npc-behaviour-b3-regression.jsonl) · [CPU](../reports/npc-behaviour-b3-performance.jsonl)

### Matched opportunities

Three seeds, six hours each. The Firefighter starts indoors and sees a stationary zombie on the street outside. Attack counts sum the three trials. Times are game minutes from fixture start to first re-entry. The last column counts successful reloads in a separate quiet-room control with an empty pistol and one spare magazine.

| Schedule | Attacks ORIGINAL → B3 | First B3 return | Reloads ORIGINAL → B3 |
| --- | ---: | ---: | ---: |
| LEGACY | 117 → 95 | 22.2–22.7 | 3 → 3 |
| HYBRID ACTIVE | 117 → 95 | 22.2–22.7 | 3 → 3 |
| Neighbourhood | 0 → 99 | 33 | 0 → 3 |
| Strategic 120 | 0 → 30 | 138 | 0 → 3 |
| Strategic 60 | 0 → 75 | 78 | 0 → 3 |

The shorter outings cost the detailed fighters some swings. Their ORIGINAL first returns took 102.8–133.5 minutes. B3 strategic workers first returned 18 minutes after departure. All six started another outing at the minute-360 cutoff and ended the observation outside. A held target tests access and timing. It cannot establish safety under retaliation. In the separate live untagged assistant trials, no B3 worker attacked after sampling. All 210 ORIGINAL results matched B0. Active HYBRID matched LEGACY in all 42 REVISED comparisons.

The [B3 suite](../tests/npc_combat_expedition_test.gd) checks AP, ammo, alternate cover, replacement targets, live retaliation, handoff and fixed-step reload during a fight. Equipment controls specify a find with a positive local search chance. The campaigns below use normal loot rolls. A strategic worker returned with an axe at minute 138 and equipped on the next assessment at minute 240. Entry completed the trip and closed its B2 invitation chain.

### Malton comparison method

Three batches of four uninterrupted seven-day campaigns each. Same Original Malton opening as B2, with seeds 4815 and 23, 2,000 survivors and 2,000 zombies per city, ordinary dormancy, a stationary Private and default simulation settings. B0 denotes ORIGINAL. B2 and B3 use REVISED. Both reference batches ran with the extended passive ledger before B3 gameplay changes. The comparison checks their published checkpoints and endpoint hashes. Concurrent runs are used for behaviour only.

All flows exclude the player and follow the form when acting. Armed share is one minus unarmed attempts divided by all human attacks. Pistol and shotgun counts are rounds actually fired, including misses. Reloads consume a magazine or a shell. First buyers count starting human identities buying at least one human skill. Mortality counts human death events, including repeat deaths. Rates use summed standing-human steps divided by 14,400. **Standing XP** sums cumulative human earnings, including XP already spent, of starting humans standing as humans at day seven. The same filter gives standing combat XP. People lost by the endpoint contribute zero to these subtotals. People who died and returned can contribute. Each mode starts with 4,000 humans across its two seeds.

### HYBRID outcomes

**B3 more than doubled human combat XP against ORIGINAL while averaging almost the same number of attacks per day alive.** Its 40,510 additional combat XP recovers 44.3% of the original 91,431 combat gap against the frozen LEGACY benchmark. This calculation holds LEGACY fixed. B3 also changes detailed play.

| Two Malton weeks | B0 ORIGINAL | B2 REVISED | B3 REVISED |
| --- | ---: | ---: | ---: |
| Standing humans / survivor-days | 2,852 / 24,799.6 | 3,920 / 27,684.9 | 3,893 / 27,597.7 |
| Human deaths / outside deaths | 1,148 / 1,082 | 80 / 27 | 107 / 41 |
| Deaths per 1,000 survivor-days | 46.29 | 2.89 | 3.88 |
| Human XP / standing XP | 59,034 / 26,421 | 34,905 / 32,628 | 90,968 / 87,875 |
| Combat XP / standing combat XP | 37,467 / 19,474 | 23,910 / 21,855 | 77,977 / 75,236 |
| Human / combat XP per survivor-day | 2.38 / 1.51 | 1.26 / 0.86 | 3.30 / 2.83 |
| Attacks / armed share | 92,370 / 51.12% | 44,264 / 78.31% | 102,316 / 88.92% |
| Attacks per survivor-day / XP per attack | 3.72 / 0.406 | 1.60 / 0.540 | 3.71 / 0.762 |
| Axe swings / pistol shots / shotgun shots | 17,028 / 7,497 / 163 | 13,984 / 4,033 / 89 | 35,426 / 21,603 / 2,167 |
| Clips found / shells found / reloads | 704 / 720 / 628 | 288 / 237 / 275 | 2,696 / 2,653 / 3,826 |
| First buyers / human skills purchased | 41 / 42 | 22 / 22 | 116 / 123 |
| Standing builders / injections | 1 / 0 | 0 / 0 | 6 / 0 |
| Idle at AP cap | 73.75% | 88.30% | 73.67% |

* **Both seeds gained XP and lost people against B2.** On 4815 combat XP rose from 11,600 to 37,109, first buyers from 11 to 53 and deaths from 42 to 46. On 23 combat XP rose from 12,310 to 40,868, first buyers from 11 to 63 and deaths from 38 to 61.
* **Safety varied by job.** Firefighters earned 33,886 combat XP against 13,497 in B2 while their deaths fell from 17 to 13. Doctor and Medic deaths together rose from 12 to 34, including an increase from five to 13 outdoors. These are cohort totals. The ledger cannot attribute a specific death to an expedition, supply run or later breach.
* **Service remains weak.** DNA XP rose from 8,484 to 9,160 and healing XP from 2,505 to 3,830 against B2. Both were below ORIGINAL. No HYBRID campaign delivered an injection.

Of 102,316 B3 human attacks, 666 occurred in ACTIVE, 4,679 in NEIGHBOURHOOD and 96,971 in STRATEGIC. The stationary player leaves most workers far away. Use the matched fixtures for level comparisons.

### LEGACY outcomes

**The detailed fighters made fewer attacks and had a lower armed share than B2. They earned more XP per attack and more first purchases while losing fewer people.** The two B3 modes differ by 57,500 combat XP, down from 91,431 under ORIGINAL. Allowing both sides of the comparison to change closes 37.1% of the Stage 10 gap.

| Two Malton weeks | B0 ORIGINAL | B2 REVISED | B3 REVISED |
| --- | ---: | ---: | ---: |
| Standing humans / survivor-days | 3,523 / 26,581.4 | 3,611 / 26,898.6 | 3,659 / 26,945.2 |
| Human deaths / outside deaths | 477 / 341 | 395 / 265 | 350 / 221 |
| Deaths per 1,000 survivor-days | 17.94 | 14.68 | 12.99 |
| Human XP / standing XP | 156,171 / 141,380 | 149,576 / 136,759 | 165,175 / 151,546 |
| Combat XP / standing combat XP | 128,898 / 116,895 | 112,568 / 102,358 | 135,477 / 124,156 |
| Human / combat XP per survivor-day | 5.88 / 4.85 | 5.56 / 4.18 | 6.13 / 5.03 |
| Attacks / armed share | 203,282 / 78.87% | 155,538 / 87.25% | 150,514 / 85.61% |
| Attacks per survivor-day / XP per attack | 7.65 / 0.634 | 5.78 / 0.724 | 5.59 / 0.900 |
| Axe swings / pistol shots / shotgun shots | 70,582 / 22,502 / 1,552 | 65,158 / 20,703 / 1,573 | 62,898 / 35,744 / 4,909 |
| Clips found / shells found / reloads | 2,459 / 2,350 / 3,559 | 2,313 / 2,338 / 3,462 | 5,118 / 5,180 / 8,166 |
| First buyers / human skills purchased | 374 / 484 | 415 / 494 | 555 / 683 |
| Standing builders / injections / human stands | 99 / 0 / 0 | 75 / 6 / 6 | 103 / 10 / 9 |
| Idle at AP cap | 51.11% | 49.70% | 53.25% |

On 4815 combat XP rose from 52,014 to 64,056, first buyers from 189 to 261 and deaths fell from 214 to 182. On 23 combat XP rose from 60,554 to 71,421, first buyers from 226 to 294 and deaths fell from 181 to 168. Across the pair, DNA XP fell from 26,284 to 23,292 and healing XP from 10,555 to 6,220. The ledger cannot separate reduced medical demand from displaced medical work.

### B3 opening-day processing cost

[Eight raw observations](../reports/npc-behaviour-b3-performance.jsonl) · Windows i5-13400F, 16 logical CPUs, imported Godot 4.7.2 stable .NET ed1daf0bf Debug project. Sequential headless 4,000-NPC days after the campaigns. No campaign observer. Each run advances 14,400 steps excluding setup, save and load. CPU and elapsed seconds are means for seeds 4815 and 23. Work counts sum the two days.

| Mode and policy | CPU / elapsed seconds | Actions | Detailed calls | Collective rounds | A* searches |
| --- | ---: | ---: | ---: | ---: | ---: |
| LEGACY ORIGINAL | 59.77 / 61.11 | 180,308 | 583,606 | 0 | 14,858 |
| LEGACY REVISED | 68.39 / 70.51 | 194,646 | 566,681 | 0 | 11,407 |
| HYBRID ORIGINAL | 14.74 / 15.05 | 109,210 | 2,261 | 110,988 | 14,586 |
| HYBRID REVISED | 26.88 / 27.35 | 163,115 | 2,703 | 159,555 | 21,531 |

All four ORIGINAL saves matched B0. REVISED day-one actions, RNG, planner calls and route queries matched the diagnostic campaigns. ORIGINAL took nearly twice the archived CPU for identical outcomes. Use the fresh pairs for costs. Against ORIGINAL, REVISED CPU rose 14.4% in LEGACY and 82.4% in HYBRID. REVISED HYBRID used 60.7% less CPU than REVISED LEGACY. One observation per cell and changed action volumes limit attribution. These timings compare the cumulative REVISED policy with ORIGINAL. The earlier B2 CPU samples were collected separately.

HYBRID issued 95,666 invitations. Its 58,072 restricted rounds dispatched 65,156 workers who committed 62,374 actions, included above. Archived B2 recorded 34,997 such rounds and 37,290 actions for the same seeds. Total route queries barely changed against ORIGINAL, from 50,832 to 50,644, while uncached searches increased. Profile local stock selection, repeated street checks and arrival work before considering a default change. Assess medical worker exposure and strategic response timing on longer, independent runs.

### Verification and reproduction

The [verifier](../tools/verify_npc_behaviour_b3.mjs) checks the [96 daily rows](../reports/npc-behaviour-b3-combat.jsonl), including openings, against the earlier published observations and all eight reference endpoint hashes. Each campaign also passed a final save and reload. B3 retains detailed checkpoints for days 0, 1 and 7. The compact daily ledger stores the three level attack counts in active, neighbourhood and strategic order. Both comparison seeds are development seeds. No holdouts, moving players, later-city or rendered timing tests were added.

The 31 headless suites passed 12,231 checks including 370 B3 checks. As in B2, the inventory UI test skipped screenshot capture. REVISED repeat runs passed 55 more checks including 10,070 ordered actions for planner parity and 12,853 in threaded recovery. The strategic live control allowed normal retaliation. The five-strike limit survived a transition into and out of detailed play.

From the repository root, run `node godot/tools/verify_npc_behaviour_b3.mjs` to recheck the archived data. To repeat, use the B0 engine and timing loop with output named `npc-behaviour-b3-performance.jsonl`. Use the B1 four-case Malton command and B0 opportunity commands in a fresh directory. Preserve the B2 gameplay sources to regenerate the B2 batch with the [extended observer](../tests/survivor_diagnostic.gd). The three batch paths below are the results of ORIGINAL, pre-B3 REVISED and B3 REVISED respectively. They can be checked together before publishing the selected rows.

```powershell
& $console --headless --path godot --audio-driver Dummy --log-file "$dir/b3.log" --script res://tests/npc_combat_expedition_test.gd
node godot/tools/verify_npc_behaviour_b3.mjs $original $b2 $b3 "$dir/ORIGINAL.log" "$dir/REVISED.log"
node godot/tools/verify_npc_behaviour_b3.mjs
```

## B4 measurements

28 December 2026 · [Rules](npc-behaviour-design.md#b4--proactive-first-aid-under-revised) · [Daily observations](../reports/npc-behaviour-b4-campaigns.jsonl) · [Regression](../reports/npc-behaviour-b4-regression.jsonl) · [Timing](../reports/npc-behaviour-b4-performance.jsonl)

**Proactive care improved measured coverage in both modes. Whack n' FAK used kits that might otherwise have helped survivors.** Compare three REVISED runs within each mode. B3 uses the earlier gameplay with the extended observer. Care enables B4 with the intentional sequence disabled, including direct zombie treatment. B4 enables the sequence as well. All totals pool seeds 4815 and 23 at 48 hours on Original Malton, 2,000 humans and 2,000 zombies per seed, stationary Private, 08:00, natural dormancy, default intervals. Compare with the first two days of B3, not its seven-day totals.

| Measure | LEGACY B3 | Care | B4 | HYBRID B3 | Care | B4 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Healing XP | 1,455 | 2,545 | 2,595 | 1,260 | 1,875 | 1,985 |
| Kits consumed | 900 | 1,166 | 1,203 | 774 | 1,011 | 1,020 |
| XP per kit | 1.62 | 2.18 | 2.16 | 1.63 | 1.85 | 1.95 |
| Actual HP restored | 5,055 | 6,758 | 7,019 | 4,403 | 5,636 | 5,691 |
| Kits found searching | 1,366 | 1,903 | 1,961 | 1,006 | 1,475 | 1,470 |
| Self / other survivor / zombie treatments | 609 / 291 / 0 | 657 / 492 / 17 | 684 / 439 / 80 | 522 / 252 / 0 | 636 / 266 / 109 | 623 / 262 / 135 |
| Treated / observed patients | 539 / 1,024 | 592 / 1,022 | 587 / 990 | 508 / 990 | 583 / 1,056 | 574 / 1,053 |
| Coverage | 52.6% | 57.9% | 59.3% | 51.3% | 55.2% | 54.5% |
| Decisions with need but no kit | 113,232 | 110,855 | 105,657 | 44,757 | 46,694 | 46,663 |
| Share of decisions with need | 91.5% | 92.9% | 92.8% | 97.1% | 97.1% | 97.2% |
| Combat XP | 51,657 | 51,159 | 48,679 | 34,518 | 34,918 | 34,586 |
| Total human XP | 58,225 | 58,744 | 56,366 | 38,190 | 39,079 | 38,857 |
| Standing humans / human deaths | 3,935 / 65 | 3,919 / 81 | 3,941 / 59 | 3,971 / 29 | 3,965 / 35 | 3,964 / 36 |
| Doctor and Medic deaths | 9 | 11 | 6 | 7 | 9 | 8 |

The [observer](../tests/npc_behaviour_diagnostic.gd) counts distinct NPC identities observed with qualifying need at an eligible worker decision or treated for qualifying need. Coverage means at least one such treatment, including self-care. It misses injuries never seen before death and does not measure complete recovery. Shortage counts worker decisions with a qualifying patient in reach and zero kits on that worker. Repeated exposure and non-medical workers count. It is not a count of patients refused care. XP per kit includes self-care and zero-XP cures. No campaign cures occurred. The [fixtures](../tests/npc_first_aid_test.gd) exercised infection, surgery and capped restoration.

| Intentional sequence only | LEGACY | HYBRID |
| --- | ---: | ---: |
| Strikes / misses / lethal | 327 / 266 / 1 | 207 / 181 / 0 |
| Nonlethal hits / follow-up kits | 60 / 59 | 26 / 25 |
| Strike XP / follow-up healing XP | 361 / 295 | 142 / 125 |

Relative to care alone, total healing XP grew by just 50 / 110. Other-survivor treatments fell by 53 / 4 and combat XP fell by 2,480 / 332. Changes in targets, RNG consumption, supply use and exposure propagate across the city. The two-seed differences cannot establish that a particular kit would have reached another patient. LEGACY covered a larger fraction of a smaller patient pool, even though five fewer individuals received care. HYBRID lost one more human with the sequence enabled and seven more than B3. Keep the policy experimental.

### B4 reproduction

Run `node godot/tools/verify_npc_behaviour_b4.mjs` to check the published data. The [verifier](../tools/verify_npc_behaviour_b4.mjs) checks AP, exposure, identity counts, XP, treatment totals, B3 daily comparisons and timed workload parity. The eight B4 endpoints passed final reloads. The pre-change comparison uses the first two days of B3 replays, with no new day-two save. For fresh controls retain the pre-B4 gameplay and apply only the diagnostic observer additions. The two B4 batches use the B0 engine path and PowerShell 7.

```powershell
$cases = foreach ($mode in 'LEGACY','HYBRID') {
    foreach ($seed in 4815,23) { "$mode $seed malton 4000 2" }
}
$runner = './godot/tools/world_simulation_campaign.ps1'
$care = & $runner -GodotPath $engine -Workers 4 -BehaviourDiagnostics -BehaviourPolicy REVISED -Cases $cases -DisableWhack
$b4 = & $runner -GodotPath $engine -Workers 4 -BehaviourDiagnostics -BehaviourPolicy REVISED -Cases $cases
# Supply three campaign JSONL paths to regenerate the published comparison.
node godot/tools/verify_npc_behaviour_b4.mjs $b3Path $carePath $b4Path
& $console --headless --path godot --audio-driver Dummy --script res://tests/npc_first_aid_test.gd
```

For the [timing comparison](world-simulation-baseline.md#b4-measurements), run the B0 timing loop for REVISED and seed 4815 only, once with `-DisableWhack` and once without in each mode. Diagnostics are excluded from the sampled process. Time comparisons are limited by host contention and one sample per cell. No rendered, holdout or longer-run conclusions.

## B5 measurements

28 December 2026 · [Decisions](npc-behaviour-design.md#b5--necrotech-under-revised) · [Daily counters](../reports/npc-behaviour-b5-campaigns.jsonl) · [Opportunity trials](../reports/npc-behaviour-b5-opportunities.jsonl) · [Regression](../reports/npc-behaviour-b5-regression.jsonl) · [CPU](world-simulation-baseline.md#b5-measurements)

**More assistants qualified and carried more supplies on average. Most technicians still had no syringe at day seven.** Compare REVISED B4 and B5 within each mode. The two-day B4 results above had no Lab Experience purchases. These fresh runs therefore use seven days, pooling Original Malton seeds 4815 and 23. Each city started at 08:00 with 2,000 human NPCs, 2,000 zombie NPCs, natural dormancy, a stationary Private, default intervals and Whack n' FAK enabled. All 64 daily observations passed population, identity, item, AP and XP audits. All eight final saves reloaded.

| Measure across two cities | LEGACY B4 | LEGACY B5 | HYBRID B4 | HYBRID B5 |
| --- | ---: | ---: | ---: | ---: |
| Starting assistants | 560 | 560 | 560 | 560 |
| Reached first skill budget in human XP | 96 | 106 | 7 | 68 |
| Lab Experience purchases | 95 | 106 | 7 | 64 |
| Qualified before first death / starters | 17.0% | 18.9% | 1.3% | 11.4% |
| Mean funded wait to purchase, game minutes | 11.9 | 5.7 | 185.9 | 35.2 |
| Starting assistants standing as humans | 505 | 491 | 551 | 542 |
| Starting assistants retaining an extractor, all forms | 560 | 560 | 560 | 560 |
| DNA XP, all humans | 22,744 | 23,252 | 9,292 | 20,984 |
| Standing technicians / with a known lab | 90 / 46 | 96 / 50 | 7 / 3 | 64 / 21 |
| With any syringe / at least three / at least eight | 20 / 0 / 0 | 20 / 11 / 2 | 1 / 0 / 0 | 7 / 5 / 0 |
| Syringes held / per standing technician | 24 / 0.27 | 66 / 0.69 | 1 / 0.14 | 23 / 0.36 |
| Technician lab search AP / syringes found | 346 / 38 | 690 / 91 | 1 / 1 | 177 / 23 |
| Search AP per syringe found | 9.11 | 7.58 | 1.00 | 7.70 |
| Manufactured | 0 | 0 | 0 | 0 |
| Zero-stock technician hours / standing technician hours | 2,181.6 / 2,709.8 | 2,121.4 / 2,679.0 | 153.4 / 159.4 | 1,388.9 / 1,553.7 |
| Standing technician time at zero stock | 80.5% | 79.2% | 96.2% | 89.4% |
| Injections / human stands after injection | 14 / 14 | 24 / 24 | 0 / 0 | 0 / 0 |
| Human XP earned / human deaths | 162,402 / 355 | 164,891 / 403 | 90,843 / 103 | 105,287 / 120 |

The [observer](../tests/npc_behaviour_diagnostic.gd) tracks assistants by original job and ID. All purchases in these runs were by starting assistants before their first death. The budget row uses cumulative human earnings. Qualification requires the actual purchase. Mean wait includes only completed purchases. Death after purchase, revival and unfinished waits affect the other measures differently. Extractor retention counts identities with a scanner, including deceased assistants. Technicians are standing humans with Lab Experience. Inventory means include empty packs. Endpoint knowledge counts remembered clinic IDs and establishes no current access or safety.

Stockout exposure includes sleep and other waiting while a standing technician. It starts at qualification or a human stand and is settled at inventory changes, death and checkpoints. Divide simulation steps by 600 for game hours. The HYBRID share fell while absolute empty hours grew with the larger trained population. Search AP includes failed indoor lab searches and incidental loot while trained. The denominator counts actual syringes added by those searches. Travel, manufacture and gifts are separate. HYBRID B4's single successful roll provides no useful estimate of expected cost. The live loot probabilities are unchanged.

**Limits.** In LEGACY the same number of technicians carried more stock. In HYBRID 43 of 64 standing technicians remembered no clinic. Only five met the minimum and none reached eight. Sampling, travel, changed RNG consumption and contact all affect deaths. These paired runs cannot isolate a single cause. The higher losses in both modes and lack of HYBRID injections argue for keeping REVISED experimental. No proactive revive-point travel was added.

### B5 verification and reproduction

[Tests](../tests/npc_necrotech_test.gd) cover ID 2,000, a nearly full pack, capacity cleanup, essential equipment, acquisition limits, known and stale leads, damaged and unpowered labs, tag rejection, low AP, training, real repeated searches, manufacture eligibility, target attainment and split continuation. In the six-hour deferred-lab trials all 15 workers searched 9–18 times despite a future departure deadline. The ordinary strategic worker on seed 307 found no syringe. All 15 adjacent sample controls returned inside with four XP. No remembered-only patient led to a departure. The 42 ACTIVE cases matched LEGACY, and ORIGINAL reproduced 210 B0 trials after excluding the additive kit-shortage counter.

Run `node godot/tools/verify_npc_behaviour_b5.mjs` for the retained comparison. For fresh runs use the [B0 engine path](world-simulation-baseline.md#reproduction), PowerShell 7 and Node 24. Run the following from the root of each imported project. For B4 use revision `0fc5fba` with only the B5 observer changes in `tests/npc_behaviour_diagnostic.gd`. Keep the campaign directories beside the corresponding summary for the [verifier](../tools/verify_npc_behaviour_b5.mjs) to check save hashes, inventories and clinic memory.

```powershell
foreach ($mode in 'LEGACY','HYBRID') {
    ./godot/tools/world_simulation_baseline.ps1 -GodotPath $engine -SimulationMode $mode -BehaviourPolicy REVISED -Populations 4000 -Seeds 4815 -Cases day
}
$cases = foreach ($mode in 'LEGACY','HYBRID') {
    foreach ($seed in 4815,23) { "$mode $seed malton 4000 7" }
}
./godot/tools/world_simulation_campaign.ps1 -GodotPath $engine -Workers 4 -BehaviourDiagnostics -BehaviourPolicy REVISED -Cases $cases
```

On B5 run the B0 opportunity loop with a fresh log directory and the B5 suite. Supply summary paths in the order below to regenerate the daily counters, controls and timings.

```powershell
& $console --headless --path godot --audio-driver Dummy --script res://tests/npc_necrotech_test.gd
node godot/tools/verify_npc_behaviour_b5.mjs $b4Week $b5Week $originalLog $revisedLog $b4Legacy $b4Hybrid $b5Legacy $b5Hybrid
```

## B6 measurements

29 December 2026 · [Design](npc-behaviour-design.md#b6--revival-expeditions-under-revised) · [Campaigns](../reports/npc-behaviour-b6-campaigns.jsonl) · [Trials](../reports/npc-behaviour-b6-opportunities.jsonl) · [Regression](../reports/npc-behaviour-b6-regression.jsonl) · [CPU](world-simulation-baseline.md#b6-measurements) · [Verifier](../tools/verify_npc_behaviour_b6.mjs)

**B6 delivered 35 injections in LEGACY and 2 in HYBRID. Stage 10 recorded zero in both modes.** The new expeditions accounted for 17 and 2 injections respectively. All 37 patients stood. By day seven, 36 had reached observed safety and all 37 were still standing as humans. Only 16 had stood long enough for a full day of follow-up.

Each mode combines two seven-day Original Malton campaigns, seeds 4815 and 23, with 2,000 starting humans and 2,000 zombies per city. The player was a stationary Private. Runs used natural dormancy and the deadline clock. Stage 10 used ORIGINAL. B5 and B6 used REVISED with Whack n' FAK enabled. The B5 figures come from the retained B5 diagnostic runs. Both stages passed daily audits and final reloads.

### The revival funnel

| Seven-day measure | LEGACY Stage 10 | LEGACY B5 | LEGACY B6 | HYBRID Stage 10 | HYBRID B5 | HYBRID B6 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Starting assistants | 560 | 560 | 560 | 560 | 560 | 560 |
| Earned first skill price / bought Lab Experience | 32 / 32 | 106 / 106 | 114 / 114 | 31 / 15 | 68 / 64 | 69 / 65 |
| Standing technicians / carrying syringes on day seven | 32 / 3 | 96 / 20 | 109 / 23 | 6 / 0 | 64 / 7 | 65 / 7 |
| Trained searches at labs | 34 | 690 | 748 | 0 | 177 | 164 |
| Syringes found by all survivors / manufactured | 4 / 0 | 91 / 0 | 96 / 0 | 0 / 0 | 23 / 0 | 21 / 0 |
| Seeker arrivals at marked streets | 427 | 371 | 382 | 970 | 111 | 112 |
| Technician arrivals at marked streets | 0 | 41 | 79 | 0 | 0 | 5 |
| Injections / subsequent human stands | 0 / 0 | 24 / 24 | 35 / 35 | 0 / 0 | 0 / 0 | 2 / 2 |
| Reached observed safety | 0 | 24 | 34 | 0 | 0 | 2 |
| Standing seekers at day seven | 452 | 368 | 364 | 1,120 | 117 | 116 |
| Down undead / revivifying humans | 100 / 0 | 93 / 0 | 99 / 0 | 34 / 0 | 6 / 0 | 6 / 0 |
| Human deaths / standing humans | 477 / 3,523 | 403 / 3,621 | 418 / 3,617 | 1,148 / 2,852 | 120 / 3,880 | 121 / 3,881 |

On B6, all 560 assistants per mode retained an extractor by identity. All 114 / 65 purchases occurred before first death. Trained searches in labs found all 96 / 21 syringes. Only 29 / 7 technicians ever held a dose while standing. They spent 82.9% / 89.5% of standing technician time without a syringe. The day-seven stock was 58 / 19 doses. Only 12 / 3 workers carried at least three.

### Expedition service and patient outcomes

| Mode and seed | Trips started | Assigned street reached | Empty arrivals | Expedition injections | All injections | Stood | Reached safety | Still standing at end | Survived 24 h / observable |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| LEGACY 4815 | 15 | 9 | 2 | 6 | 20 | 20 | 19 | 20 | 8 / 8 |
| LEGACY 23 | 17 | 9 | 1 | 11 | 15 | 15 | 15 | 15 | 7 / 7 |
| HYBRID 4815 | 5 | 4 | 1 | 2 | 2 | 2 | 2 | 2 | 1 / 1 |
| HYBRID 23 | 1 | 1 | 1 | 0 | 0 | 0 | 0 | 0 | — |

**Service.** Across LEGACY / HYBRID, 23 / 4 distinct workers started trips. All 32 / 6 departures ended with an observed safe re-entry, including 14 / 1 trips that turned back before arrival. On arrival, technicians observed 27 / 4 potential patients and committed 20 / 3 extractions. Current samples could remove the need for extraction. Including local service, 18 / 2 distinct workers injected patients. Of the 35 / 2 injections, 34 / 2 occurred at marked locations. The rest of the funnel counts all patients.

**Waiting.** Of 418 / 121 new waits, 35 / 2 ended with an injection after a mean of 62.0 / 117.8 game hours. The other 383 / 119 waits had lasted a mean of 70.4 / 82.0 hours so far. Waits begin at a human death with a wish to revive. They include down time, travel and any further zombie deaths. Only the observer sees those private classifications. Counts of standing seekers exclude those still down.

**Recovery.** Mean injection-to-stand time was 4.57 / 5.00 minutes. Readiness uses the current whole minute plus five. A fractional-minute injection can leave less than five elapsed minutes. One LEGACY patient had yet to reach observed safety. No revived human died again during follow-up. All 15 / 1 stands with a full subsequent day survived that day. The 20 / 1 later stands have less than 24 hours of observation. B5 stopped tracking the patient at first safety, so this longer measure has no comparable B5 result.

**Interpretation.** A physical marker arrival counts any transition onto a marked street, including incidental travel. A service arrival requires reaching the assigned destination on an outbound expedition. Both can count repeat visits. Demand counts standing unscanned or currently human-trained profiles. Safety requires standing inside an intact building with no observed hostile in the same compartment after a patient action. Survival follows each episode until the next human death or the endpoint.

Compared with B5, LEGACY completed 11 more injections and recorded 15 more human deaths. HYBRID completed two more injections and recorded one more human death. Both HYBRID successes came from one seed. These results show that the service path works under natural conditions. They leave substantial uncertainty about coverage, longer survival and net population effects. Keep LEGACY and ORIGINAL as defaults.

The Stage 10 columns use the [survivor study](world-simulation-survivors.md) and [B0 replay](../reports/npc-behaviour-b0-campaigns.jsonl). B5 and B6 counts come from the [paired daily counters](../reports/npc-behaviour-b6-campaigns.jsonl). Steps in the [observer](../tests/npc_behaviour_diagnostic.gd) convert to minutes by dividing by ten. Missing counts mean zero.

### Verification and reproduction

The [B6 suite](../tests/npc_revival_expedition_test.gd) covers equivalent unseen streets, private preferences, multiple patients, a last syringe, insufficient AP, stale and negative profiles, Brain Rot, lost supplies and contacts, hostile interference, blocked routes, changed graffiti, expiry, death, ranking, fresh sightings, assignment exclusion, handoff, fallback and reload. A delayed patient waits for two AP boundaries, spends ten AP to stand, completes exhausted rest and seeks cover. The B2 cancellation assertion now checks that the former seeker job is gone and the next collective invitation belongs to the stand deadline.

The 26 headless suites and two additional REVISED repeats passed **11,265 checks**, including 270 B6 checks. The parallel planner matched 10,093 ordered actions and threaded recovery matched 13,434. The first isolated copy lacked historical saves and imported UI art. Restoring the original test inputs resolved those errors. Only the complete runs are retained.

All 210 ORIGINAL trials matched B0 after excluding the additive kit-shortage counter. All 42 REVISED active controls matched LEGACY. All 15 previously idle three-block controls delivered one injection, spent ten AP through entry and returned indoors. LEGACY and ACTIVE injected at minutes 19.1–20.2, neighbourhood at 30, strategic at 135 and the 60-minute strategic variant at 75. The harness holds its targets busy. Use the live fixtures and campaigns for standing.

Run `node godot/tools/verify_npc_behaviour_b6.mjs` to recheck the retained observations. To regenerate, use PowerShell 7, Node 24, the [engine and imported project](world-simulation-baseline.md#reproduction) and the [B5 command matrix](#b5-verification-and-reproduction). Use revision `6778d73` for B5 and `947433f` for the initial B6 sample. Keep each campaign summary beside its four run directories. Use the [B0 opportunity loop](#controls-and-replication) on B6. Supply the two campaign summaries, two opportunity logs and four timing summaries in this order.

```powershell
& $console --headless --path godot --audio-driver Dummy --script res://tests/npc_revival_expedition_test.gd
node godot/tools/verify_npc_behaviour_b6.mjs $b5Week $b6Week $originalLog $revisedLog $b5Legacy $b5Hybrid $b6Legacy $b6Hybrid
```

## B6 verification

29 December 2026 · [Verified endpoints](../reports/npc-behaviour-b6-verification-campaigns.jsonl) · [Regression](../reports/npc-behaviour-b6-verification-regression.jsonl) · [Timings](world-simulation-baseline.md#b6-verification)

**Marker memory.** Before correction, 16 assertions failed in the expanded fixture. The technician compared a new queue of one with the previous peak of one even after observing that nobody remained. A stationary technician could also miss a visible queue change until a reload cleared the landmark cache. [The corrected logic](npc-behaviour-design.md#b6--revival-expeditions-under-revised) passed both cases in LEGACY, active HYBRID and both collective levels, including a second departure after the 180-minute interval.

**Regression.** The 26 suites and two REVISED repeats passed 11,357 checks, including 362 [B6 checks](../tests/npc_revival_expedition_test.gd). Technicians kept their syringe if a sampled patient went down or moved indoors. An expired profile required another legal scan. Separate survival controls distinguished first shelter, partial follow-up and a death twelve hours after standing. The parallel planner and threaded recovery matched 10,093 and 13,434 ordered actions respectively. The search coverage test wrote its generated table to isolated user storage. All 210 ORIGINAL opportunities matched B0 after removing the later kit-shortage counter. All 210 REVISED opportunities matched B6, including 15 successful trips to remembered markers.

**Malton.** On revision `947433f`, the four ORIGINAL campaigns reproduced the Stage 10 day-seven saves byte for byte. The four REVISED campaigns reproduced the B6 saves. Repeating REVISED after the fixes delivered 20 and 15 LEGACY injections on seeds 4815 and 23, and 2 and 0 in HYBRID. All twelve final saves reloaded. The [expedition counts](#expedition-service-and-patient-outcomes) separate the 17 LEGACY and 2 HYBRID expedition injections from the 18 additional local injections in LEGACY. No additional revival can be attributed to the memory corrections on these seeds.

All 32 corrected daily observations matched the published B6 counters, including the [full funnel](#the-revival-funnel), action totals, route requests and RNG. Comparing the decoded REVISED saves before and after correction showed changes only in `service_memory` on 18 and 14 LEGACY actors and 6 and 6 HYBRID actors, in seed order. The full roster retained 61 / 19 syringes after 96 / 21 finds and 35 / 2 injections. Standing technicians held 58 / 19. There were no manufactured or discarded doses. All 38 trips ended with safe re-entry. Only 16 of 37 patients had a full day of follow-up after standing. Stockouts, 383 / 119 unresolved waits and the concentration of HYBRID results on seed 4815 limit conclusions about coverage.

**Reproduction.** Use the same four Malton cases and diagnostic runner as [B5](#b5-verification-and-reproduction) once per policy, then the [opportunity loop](#controls-and-replication). The following check compares each day with Stage 10 or the published B6 counters. It verifies the final save files, balances AP, XP and syringes, and writes the eight endpoints separately from the original reports.

```powershell
node godot/tools/verify_npc_behaviour_b6.mjs --replay $originalWeek $revisedWeek $originalLog $revisedLog
```

## B7 measurements

30 December 2026 · [Adaptive progression](npc-behaviour-design.md#b7--adaptive-progression-under-revised) · [Campaigns](../reports/npc-behaviour-b7-campaigns.jsonl) · [Opportunities](../reports/npc-behaviour-b7-opportunities.jsonl) · [Regression](../reports/npc-behaviour-b7-regression.jsonl) · [Timing](world-simulation-baseline.md#b7-measurements)

### B7 method and controls

Use the same 4,000-NPC Malton opening, stationary vulnerable player, seeds 4815 and 23 and seven days per seed. Each mode starts with 4,000 humans across its two cities. Stage 10 means ORIGINAL. B6 means the verified marker correction. Keep the B4 experiment enabled. The new [observer](../tests/npc_behaviour_diagnostic.gd) runs on all three versions. It records human purchases even if the buyer subsequently dies. Elapsed time starts at city creation. Only actual buyers enter the mean. Earlier purchase time can reflect a different mix of buyers. Unspent XP is the shared balance of standing survivors, including small balances below any unlock. A funded survivor has an affordable planner target at census. It can be unsafe to buy immediately.

Count Construction holders and occupied indoor blocks with a standing builder at census. A mobile builder also owns Free Running. The two counts distinguish training from coverage and travel. The first-skill distribution is one measure of role diversity. The verifier also groups first purchases by starting occupation from the ordered skills in each final save. These eight natural starting jobs each have one human skill. This reconstruction would need adjustment for experienced starts.

All 210 ORIGINAL opportunity results matched B0 after excluding the additive kit-shortage count. Of the 210 REVISED trials, 195 matched B6 exactly. The 15 funded Firefighters learned Construction and First Aid with 200 XP in a hospital. They spent all 200 and reached strength 9–10. The fixture offers a kit, an axe and an unstaffed entrance. The [B7 suite](../tests/npc_progression_test.gd) also changes occupation with identical gear, removes ammunition, adds a visible builder, hides a lab, introduces critical patients and repeats a service return across save and reload. A separate sequence buys skills as a human, a downed seeker and a revived human with a single 300 XP budget.

### Progression and coverage at day seven

| Mode | Stage | First buyers | Mean first day | First skills, distinct | XP held | Funded now | Builders | Also mobile | Covered / occupied |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| LEGACY | Stage 10 | 374 | 4.308 | 3 | 96,705 | 1 | 99 | 99 | 99 / 2,505 |
| LEGACY | B6 | 537 | 4.390 | 3 | 91,676 | 2 | 109 | 109 | 105 / 2,693 |
| LEGACY | B7 | 478 | 4.401 | 10 | 90,429 | 6 | 287 | 49 | 255 / 2,625 |
| HYBRID | Stage 10 | 41 | 4.676 | 2 | 23,771 | 1 | 1 | 1 | 1 / 2,013 |
| HYBRID | B6 | 180 | 5.029 | 3 | 84,330 | 3 | 12 | 12 | 11 / 3,058 |
| HYBRID | B7 | 180 | 5.057 | 10 | 82,690 | 1 | 91 | 1 | 88 / 3,076 |

**Purchases came sooner after funding but slightly later from opening.** Mean wait among completed funding episodes fell from 17.9 to 12.0 minutes in LEGACY and from 78.7 to 31.8 in HYBRID. A changed goal starts a new episode. Death with an outstanding goal ended 16 / 2 episodes against B6's 0 / 6. Workers can still die before reaching shelter. Human XP earned fell from 165,592 / 105,505 to 155,518 / 102,316. Smaller balances alone cannot establish better use of XP. The very low Stage 10 HYBRID balance accompanies 1,148 deaths and just 59,034 human XP.

**Paths broadened unevenly.** Of 309 / 104 Firefighter buyers, 296 / 96 opened with Construction. The others chose Free Running, Body Building or Employment. Unstaffed, weak shelter was a common opportunity. Builders covered 9.7% / 2.9% of occupied blocks, up from 3.9% / 0.36%. Few also had Free Running. Only 80 / 4 starting humans made multiple human purchases, down from 129 / 13. The ten openings in each mode include very small groups. All 80 / 58 assistant buyers chose Lab Experience and all 3 / 1 Doctor buyers chose First Aid. Privates split among pistol, shotgun, melee and mobility. These are purchases, without any guarantee of subsequent work.

### Survival and service by stage

Each cell gives LEGACY / HYBRID. Construction and Lab Experience count purchases, including buyers who subsequently died. Standing humans include successful returns. The earlier rows use [B0](../reports/npc-behaviour-b0-campaigns.jsonl), [B1](../reports/npc-behaviour-b1-campaigns.jsonl), [B2](../reports/npc-behaviour-b2-campaigns.jsonl), [B3](../reports/npc-behaviour-b3-campaigns.jsonl) and the [B4 and B5 week comparison](../reports/npc-behaviour-b5-campaigns.jsonl). Those runs did not retain all the new timing and stock fields.

| Stage | Construction | Lab Experience | Human deaths | Injections | Standing humans |
| --- | ---: | ---: | ---: | ---: | ---: |
| Stage 10 / B0 | 101 / 1 | 32 / 15 | 477 / 1,148 | 0 / 0 | 3,523 / 2,852 |
| B1 | 71 / 0 | 109 / 1 | 429 / 507 | 2 / 0 | 3,573 / 3,493 |
| B2 | 77 / 0 | 121 / 5 | 395 / 80 | 6 / 0 | 3,611 / 3,920 |
| B3 | 106 / 6 | 122 / 6 | 350 / 107 | 10 / 0 | 3,659 / 3,893 |
| B4 | 98 / 4 | 95 / 7 | 355 / 103 | 14 / 0 | 3,659 / 3,897 |
| B5 | 111 / 12 | 106 / 64 | 403 / 120 | 24 / 0 | 3,621 / 3,880 |
| B6 | 113 / 12 | 114 / 65 | 418 / 121 | 35 / 2 | 3,617 / 3,881 |
| B7 | 297 / 97 | 80 / 58 | 398 / 107 | 10 / 2 | 3,612 / 3,894 |

**Service regressed.** B7 had 79 / 56 standing technicians against 109 / 65 in B6. LEGACY lost 25 returns while avoiding 20 deaths, ending five humans lower. HYBRID gained 13 standing humans, with both injections again on 4815. By seed, standing humans changed by +11 / +14 on 4815 and −16 / −1 on 23. Early LEGACY losses at day two were 93 against 68 in B6. These pairs cannot isolate individual weights or establish that a specific purchase caused later survival. Retain the defaults.

### B7 verification and reproduction

The 27 headless suites and two REVISED repeats passed 11,545 checks including 188 B7 checks. The REVISED planner and threaded recovery comparisons reproduced 10,093 and 13,434 ordered actions respectively. The search coverage test wrote to isolated user storage. Early assertions incorrectly treated a Volunteer as untrained in Construction, ignored refills before strategic dispatch and asked the full action validator about a second command during cooldown. Corrected the fixtures and checked contextual barricade availability separately from the purchase cooldown.

All twelve campaign endpoints reloaded. The eight reference hashes matched the [B6 verification](../reports/npc-behaviour-b6-verification-campaigns.jsonl). The weeks began before the final guard for long service allowances. It only applies on funded collective service re-entry. No HYBRID technician in either B7 save made a further skill purchase and their maximum balances were 39 and 15 XP, below the 75 XP gate. LEGACY has no collective returns. The funded reload fixture exercises this case directly. Repeated opportunity logs matched both earlier B7 runs byte for byte.

Run `node godot/tools/verify_npc_behaviour_b7.mjs` to check the retained comparison. For new measurements use the [B5 matrix](#b5-verification-and-reproduction) with the [same engine](world-simulation-baseline.md#reproduction) and four campaigns per stage. On revision `5a52afc` copy only B7's observer into `tests/npc_behaviour_diagnostic.gd` and run both ORIGINAL and REVISED. Run REVISED on B7. Keep each summary beside its four run directories. Use the [B0 opportunity loop](#controls-and-replication) on B7 and the isolated day runner on both revisions. From repository root, supply the summaries and logs in this order.

```powershell
& $console --headless --path godot --audio-driver Dummy --script res://tests/npc_progression_test.gd
node godot/tools/verify_npc_behaviour_b7.mjs $originalWeek $b6Week $b7Week $originalLog $revisedLog $b6Legacy $b6Hybrid $b7Legacy $b7Hybrid
```

## B8 measurements

30 December 2026 · [Defence policy and definitions](npc-behaviour-design.md#b8--shelter-defence-and-recovery-under-revised) · [Daily measurements](../reports/npc-behaviour-b8-campaigns.jsonl) · [CPU and wall time](world-simulation-baseline.md#b8-measurements)

**More walls lasted a day, but fewer survivors were standing at the end of the week.** Both effects appeared in HYBRID on both seeds. Keep LEGACY and ORIGINAL as defaults. Compare B7 with B8 under REVISED on Original Malton, seeds 4815 and 23, 4,000 NPCs per city, natural dormancy and a stationary player. The 64 observations include day zero. All eight campaign saves reloaded and all four B7 hashes matched the prior run. Totals combine both seeds within one mode. The [Stage 10 investigation](world-simulation-survivors.md) supplies the earlier reference.

### Starts and retention

| Mode and stage | Day 1 pipes | Day 1 builders | Day 1 losses | Day 1 left | Week pipes | Week builders | Week losses | Day 7 left | Reinforcements |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| LEGACY Stage 10 | 204 | 0 | 16 | 188 | 1,330 | 217 | 403 | 1,144 | 3,106 |
| LEGACY B7 | 239 | 4 | 18 | 225 | 1,460 | 505 | 698 | 1,267 | 7,400 |
| LEGACY B8 | 501 | 6 | 37 | 470 | 2,030 | 760 | 1,112 | 1,678 | 10,134 |
| HYBRID Stage 10 | 118 | 0 | 47 | 71 | 566 | 4 | 559 | 11 | 194 |
| HYBRID B7 | 256 | 1 | 132 | 125 | 1,070 | 293 | 1,247 | 116 | 8,314 |
| HYBRID B8 | 517 | 1 | 247 | 271 | 1,620 | 409 | 1,869 | 160 | 7,552 |

Pipes and builders count starts from zero. A broken wall can be started again. The weekly counts include day one. Each census reconciled starts less losses to the number of positive-strength sites. On day one B8 recorded 24,747 / 27,187 searches whose explicit objective was a pipe in LEGACY / HYBRID. Incidental finds also contributed. The opening increase cannot be attributed to extra training alone.

| Week | Distinct sites started | Spells lasting ≥24 h | Mean hours to loss | Mean age still up, h | Wall site-days | Site-days above one | Above one at day 7 | Occupied walls at day 7 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| LEGACY B7 | 1,596 | 1,306 | 21.4 | 80.6 | 4,876 | 1,211 | 442 | 652 |
| LEGACY B8 | 2,269 | 1,809 | 25.3 | 79.6 | 6,742 | 1,706 | 700 | 926 |
| HYBRID B7 | 695 | 231 | 12.0 | 32.5 | 783 | 225 | 83 | 105 |
| HYBRID B8 | 1,273 | 398 | 14.3 | 26.5 | 1,288 | 324 | 112 | 129 |

The two means separate lost walls from unfinished observations. Neither estimates eventual lifetime. Both seeds in each mode gained occupied walls and more uninterrupted day-long defences. In HYBRID the share of starts observed to last a day rose from 16.9% to 19.6%, while in LEGACY it slipped from 66.5% to 64.8%. New starts near the end have less time to qualify. The HYBRID loss count still reached 92% of starts. Despite fewer successful reinforcements, more time was spent above strength one. Rebuilding churn remains substantial.

### Access, concentration and recovery

| Day 7 | Accessible | Held | VSB entries | Linked | Builders | With toolbox / runner | Builder suburbs | Staffed by builder / occupied | Sharing / indoors |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| LEGACY B7 | 5,469 | 2,085 | 278 | 24 | 287 | 211 / 49 | 155 | 255 / 2,625 | 1,177 / 3,293 |
| LEGACY B8 | 5,073 | 1,831 | 462 | 53 | 272 | 178 / 59 | 148 | 249 / 2,304 | 1,686 / 3,277 |
| HYBRID B7 | 8,654 | 2,589 | 6 | 0 | 91 | 18 / 1 | 68 | 88 / 3,076 | 1,383 / 3,832 |
| HYBRID B8 | 8,475 | 2,041 | 14 | 3 | 102 | 19 / 6 | 76 | 94 / 2,401 | 2,092 / 3,698 |

Accessible and held use the suburb assessment, which includes closed doors and excludes invaded rooms and unsafe approaches. Occupied walls and shared rooms can be contested. Builder suburbs count each city separately, out of 200. The two builder qualifications overlap. More people shared fewer rooms. B8 had 43 LEGACY blocks at EHB and none in HYBRID. A marked roof connection alone does not establish EHB protection.

| Week | Suburb losses / recoveries | Functional hospitals | Functional labs | Powered resources | Deaths / outside | Injections / stands | Standing humans |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| LEGACY B7 | 50 / 0 | 405 | 371 | 19 | 398 / 243 | 10 / 10 | 3,612 |
| LEGACY B8 | 43 / 0 | 407 | 362 | 40 | 462 / 33 | 49 / 49 | 3,587 |
| HYBRID B7 | 62 / 1 | 426 | 380 | 86 | 107 / 39 | 2 / 1 | 3,894 |
| HYBRID B8 | 69 / 1 | 421 | 374 | 100 | 217 / 121 | 7 / 7 | 3,790 |

Neither mode ended with a structural ruin. Both HYBRID recoveries across revisions occurred on seed 4815. Daily band changes cannot establish sustained territorial recovery. Controlled repair succeeded, while the city results show no gain in recovery count. In LEGACY fewer outdoor deaths coincided with many more indoor deaths. In HYBRID outdoor deaths accounted for 82 of the 110 additional losses. Day-seven standing humans changed by −27 / +2 on LEGACY seeds 4815 / 23 and −39 / −65 on HYBRID. Continued exposure, crowding, defence and service interact. These runs do not isolate one cause.

### AP trade-offs

| Week | Pipe-directed searches | Search AP | Travel AP | Build AP | Fight AP | All human AP | Human XP | Skills bought |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| LEGACY B7 | 0 | 473,897 | 559,142 | 10,937 | 141,993 | 1,212,117 | 155,518 | 564 |
| LEGACY B8 | 58,672 | 497,612 | 569,898 | 15,572 | 143,965 | 1,255,986 | 163,030 | 633 |
| HYBRID B7 | 0 | 302,749 | 222,459 | 11,453 | 109,499 | 663,764 | 102,316 | 184 |
| HYBRID B8 | 66,950 | 340,559 | 247,257 | 11,566 | 141,736 | 760,578 | 119,764 | 220 |

Search counts include repeated attempts and are distinct from actual AP spent. Total human AP includes other activities as well. Building cost under 2% of human AP in all four samples. Supply and travel costs are much larger. Total XP and purchases increased in both modes. More income did not offset mortality. Check later sieges, indoor losses, return routes, service continuity, independent seeds and moving-player exposure before considering any default change.

### B8 controls and reproduction

The [regression log](../reports/npc-behaviour-b8-regression.jsonl) covers 31 suites and two REVISED repeats. All 12,282 checks passed, including 309 [shelter checks](../tests/npc_shelter_test.gd). Ordered planner and threaded recovery comparisons matched 10,596 and 14,115 actions. Search coverage used isolated user storage. ORIGINAL reproduced the 210 B0 controls after excluding the later kit-shortage count. Of 210 [REVISED trials](../reports/npc-behaviour-b8-opportunities.jsonl), only 12 funded and six builder trials differed from B7. Active and LEGACY workers agreed. All 15 supplied pipe trials ended at one. All 30 funded or trained trials reached ten.

The [shelter scenarios](../reports/npc-behaviour-b8-shelters.jsonl) use the normal resolver and seeded search rolls. With an office next to a factory, 2 / 2 / 1 / 2 of 16 Firefighters per schedule started a wall at home within six hours in LEGACY / active / neighbourhood / strategic play. Each trial uses the same fixture with a different search seed. Other supplies and repeated trips can contribute to the recorded search totals. These small counts describe complete trips. The search table determines item probabilities.

* In both collective schedules the linked hospital and entrance reached a combined 31 strength with two held sites and one VSB entry. A real roof trip also restored subsequent damage. A separate five-person garrison held a powered hospital against one attacker. The wounded lone defender facing five attackers died after the breach. Generator destruction, five ransacks and ruin followed.
* Reclamation moved a real worker across a suburb boundary and paid four AP for a hospital and three for a lab. Both resources became functional and the hospital gained power. In a separate test all four schedules avoided a visible threat, then restored a lab at five AP repair cost, supplied power and reached strength ten. Exterior observations could not reveal a threat beyond sight.
* The first implementation used the travel health threshold for work indoors. Inspection of a preliminary HYBRID endpoint found injured builders with ample AP inside bare rooms. The final version lets them reinforce after triage and checks the approaches before an optional pipe trip. The comparison above uses the final policy throughout.

To reproduce, use the [headless environment](world-simulation-baseline.md#reproduction). At B7 revision `eb0a74c` use B8's `tests/npc_behaviour_diagnostic.gd` and `tests/world_simulation_campaign.gd` with B7 runtime scripts. Repeat at B8. Keep each campaign summary beside its four raw run directories. Run the opening days sequentially without other campaigns running. Use the [B0 opportunities loop](#controls-and-replication) at B8 for both policies. From repository root, run the following campaign and timing commands on each revision.

```powershell
$cases = 'LEGACY 4815 malton 4000 7','LEGACY 23 malton 4000 7','HYBRID 4815 malton 4000 7','HYBRID 23 malton 4000 7'
& godot/tools/world_simulation_campaign.ps1 -GodotPath $engine -BehaviourDiagnostics -BehaviourPolicy REVISED -Workers 4 -Cases $cases
foreach ($mode in 'LEGACY','HYBRID') {
    & godot/tools/world_simulation_baseline.ps1 -GodotPath $engine -Populations 4000 -Cases day -Seeds 4815 -SimulationMode $mode -BehaviourPolicy REVISED
}
```

At B8, run the shelter tests and pass the resulting paths to the [verifier](../tools/verify_npc_behaviour_b8.mjs). Running the verifier without arguments checks the retained reports. Fresh reduction additionally checks ORIGINAL, the AP and XP ledgers and the final save contents.

```powershell
& $console --headless --path godot --audio-driver Dummy --script res://tests/npc_shelter_test.gd |
    Where-Object { $_ -match '^\{' } | Set-Content -Encoding utf8 godot/reports/npc-behaviour-b8-shelters.jsonl
node godot/tools/verify_npc_behaviour_b8.mjs $b7Week $b8Week $originalLog $revisedLog $b7Legacy $b7Hybrid $b8Legacy $b8Hybrid
```

## B8 balance measurements

30 December 2026 · [Design](npc-behaviour-design.md#b8-balance--survivor-cooperation-under-revised) · [Paired daily results](../reports/npc-behaviour-b8-balance-campaigns.jsonl) · [Pressure trials](../reports/npc-behaviour-b8-balance-trials.jsonl) · [Checks](../reports/npc-behaviour-b8-balance-regression.jsonl) · [Isolated timings](../reports/npc-behaviour-b8-balance-performance.jsonl)

Two Medium Original Malton cities per mode and revision, seeds 4815 and 23, 4,000 NPCs per city, 2,000 starting humans each. REVISED, deadline clock, stationary player, seven simulated days. Both revisions are Stage B8. The before rows use commit `4caf4d8`, and the after rows include the balance fixes. Totals combine seeds within a mode. These are tuning runs. Neither held-out seed was used. The reference run used the same new observer and matched all 32 archived daily save hashes, command counts and RNG states. Changes in the world can diverge after the first different decision. The campaign comparison estimates the effect of the combined policy.

### Where survivors died

| Mode | Losses by seed | Indoors / outdoors | Offline indoors | Alone indoors | Outnumbered outdoors | Returns | Humans standing |
| --- | --- | --- | --- | --- | --- | --- | --- |
| LEGACY before | 240 / 222 | 429 / 33 | 427 | 369 | 33 | 49 | 3,587 |
| LEGACY after | 30 / 33 | 63 / 0 | 61 | 55 | 0 | 11 | 3,948 |
| HYBRID before | 96 / 121 | 96 / 121 | 88 | 62 | 115 | 7 | 3,790 |
| HYBRID after | 12 / 10 | 18 / 4 | 13 | 14 | 3 | 1 | 3,979 |

Before the fixes in LEGACY, the last command before 394 indoor deaths was entry. A survivor with AP still regenerating toward the sleep threshold can have substantial AP and be offline. The fix intervenes **before recovery**. In the HYBRID reference runs, 119 outdoor deaths occurred in strategic areas, 105 followed an attack as the last action and 109 victims had at least ten AP. Only 20 were offline. For 91 victims the most recent departure was labelled return. These observations overlap. They argue for checking the way back and withdrawing from unfavourable contact even above the low-AP threshold. They cannot identify what killed a particular actor. All four remaining outdoor HYBRID losses were strategic, with a return departure. Fewer revivals accompanied fewer deaths. Returns alone do not measure service quality.

### What survivors gained and spent

| Mode | Transfers | Ally treatments / urgent | Sharing a room / indoors | Builders / equipped / runners | Rooms with a builder / occupied | XP / purchases |
| --- | --- | --- | --- | --- | --- | --- |
| LEGACY before | 1,499 | 2,111 / 533 | 1,686 / 3,277 | 272 / 178 / 59 | 249 / 2,304 | 163,030 / 633 |
| LEGACY after | 3,908 | 2,050 / 260 | 1,815 / 3,582 | 323 / 242 / 63 | 286 / 2,526 | 182,004 / 797 |
| HYBRID before | 3 | 1,787 / 674 | 2,092 / 3,698 | 102 / 19 / 6 | 94 / 2,401 | 119,764 / 220 |
| HYBRID after | 2,349 | 1,798 / 277 | 2,375 / 3,909 | 74 / 49 / 4 | 65 / 2,413 | 106,688 / 186 |

In LEGACY total shared occupancy grew, although the proportion indoors sharing a room slipped from 51.4% to 50.7%. After the changes, 2,204 HYBRID handoffs occurred in strategic areas, up from zero. Fewer urgent patients treated could reflect lower injury exposure. Tools reached a larger share of builders. Access to equipment did not solve the shortage of trained builders. Even with the one-hour local notice, HYBRID pipe departures rose from 6,801 to 7,519. The controlled test demonstrates suppression of a duplicate run, with no evidence for a net citywide reduction in that activity.

| Mode | Starts / losses | Reinforcements | Retained / occupied walls | Site-days above one | Accessible / held | Suburb losses / recoveries | Functional hospitals / labs | Powered resources |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| LEGACY before | 2,790 / 1,112 | 10,134 | 1,678 / 926 | 1,706 | 5,073 / 1,831 | 43 / 0 | 407 / 362 | 40 |
| LEGACY after | 3,294 / 1,229 | 12,401 | 2,065 / 1,072 | 2,208 | 5,566 / 2,068 | 27 / 0 | 412 / 348 | 70 |
| HYBRID before | 2,029 / 1,869 | 7,552 | 160 / 129 | 324 | 8,475 / 2,041 | 69 / 1 | 421 / 374 | 100 |
| HYBRID after | 2,435 / 2,273 | 5,135 | 162 / 121 | 236 | 8,505 / 2,052 | 58 / 2 | 436 / 370 | 199 |

Use B8 definitions. Closed doors alone can qualify for access. A new wall at a previously breached site counts again. LEGACY gained occupied walls but lost 14 functional lab blocks. HYBRID retained 6.7% of starts versus 7.9% before the fixes. Safehouse counts hide this fragility. Daily suburb transitions can miss short reversals. Powered buildings can also attract attackers.

### Why distant defence still fails

Standing time includes recovery. Idle at cap excludes time on cooldown. Rates divide cumulative totals by actor-days within the indicated level and form. Zombies here exclude standing revival seekers. Hit percentages describe the mix of actual attempts, equipment and skills. All actors still use ordinary action resolution.

| Revision and level | Form | Idle at cap | AP spent per day | XP per day | Hit rate |
| --- | --- | --- | --- | --- | --- |
| Before LEGACY | Survivor | 45.56% | 47.18 | 6.12 | 22.47% |
| Before LEGACY | Zombie | 0.01% | 53.82 | 5.63 | 33.27% |
| Before strategic | Survivor | 63.98% | 27.40 | 4.33 | 18.01% |
| Before strategic | Zombie | 0.96% | 52.81 | 6.99 | 34.83% |
| After LEGACY | Survivor | 41.91% | 51.59 | 6.54 | 22.90% |
| After LEGACY | Zombie | 0.01% | 54.21 | 3.50 | 33.74% |
| After strategic | Survivor | 58.30% | 31.51 | 3.75 | 22.26% |
| After strategic | Zombie | 0.86% | 52.91 | 3.69 | 34.61% |

* **Opportunity and follow-through.** [Strategic work](../scripts/strategic.gd) normally assesses each district every 120 minutes with a 15-minute local work window. [Neighbourhood work](../scripts/neighbourhood.gd) assesses every 15 minutes. A move alone cannot schedule a full destination round. Mutual attacks can bring [contact](../scripts/collective_actions.gd) forward to one minute. Other continuing work normally takes three. B2 invitations are finite, with their own travel, expiry and free-action limits. After the changes, strategic survivors still had 44.08 eligible decisions per standing day versus 33.59 for zombies. The difference in AP spent cannot be explained by counting turns alone.
* **What can be done on those turns.** A pack can pursue light or visible walls and repeat break actions without sourcing ammo, tools or a return route. [World events](../scripts/world_event_manager.gd) can prompt rounds every 15 minutes at real participants' sites. Anyone eligible there can act. The same mechanism also supports survivor parties. A survivor needs a compatible sequence of preparation, search, travel, contact, return and training. In HYBRID, search and travel took 770,958 of 889,882 survivor AP after the changes. Fighting fell from 141,736 to 84,829 AP and attack XP from 89,622 to 73,800. A smaller supply of new builders leaves more rooms dependent on single-use pipes. HYBRID recorded 38,302 break attempts against 2,435 starts. Attempts include failures and repeated hits on strong walls.
* **Different outcomes.** HYBRID lost fewer humans than LEGACY in both revisions. The strongest evidence for a zombie advantage is sustained pressure against infrastructure and the relative difficulty of progressing as a builder. Even zombie XP per strategic day fell substantially after the reduction in exposure. The campaign does not establish a universal zombie bonus or isolate cadence from contact, skills and geography.

### Controlled checks and sensitivity

[Cooperation tests](../tests/npc_cooperation_test.gd) cover item identity, donor reserve, room and capacity checks, direct treatment, replacement after an announcement expires, reloading, supported trips and AP-funded contact. B8's defence, lawful collapse, repair debt, access and recovery cases also passed.

[Pressure trials](../tests/npc_cooperation_trials.gd) use eight seeds per opening, 12 simulated hours, four normal schedules and a fixture-only 60-minute strategic interval. ACTIVE matched LEGACY in every paired trial. The scenario harness checked prices, cooldowns, roster integrity and absence of detailed turns in collective runs. The first command and AP fields follow the opening cohort by identity even if an actor changes form.

| Opening and endpoint | LEGACY | Neighbourhood | Strategic 120 | Strategic 60 |
| --- | --- | --- | --- | --- |
| Bare lit hospital, alive in alternative office, before → after | 0 → 8 | 5 → 5 | 6 → 6 | 0 → 0 |
| Two zombies already inside, alive in office, before → after | 8 → 8 | 2 → 2 | 6 → 6 | 2 → 2 |
| Strength six and two attackers outside, wall up, before → after | 8 → 8 | 1 → 1 | 7 → 7 | 4 → 4 |
| Attackers approaching light, wall up, before → after | 2 → 3 | 0 → 0 | 7 → 7 | 6 → 6 |

The lone firefighter started with 24 HP and four AP. In the bare LEGACY room the firefighter’s first command before the fix was standing after death. With the fix, the firefighter moved at minute one. With a Volunteer and Medic defending against two attackers, strategic 120 produced 961 break and 271 barricade commands across the eight immediate sieges. At 60 minutes these became 785 and 212. Changing the interval changes both sides' arrivals and site-step RNG. An earlier assessment did not reliably help defence. In the LEGACY approach test, the revised behaviour retained one more wall but ended with 15 of 16 humans standing versus 16 before the fix. These small tests demonstrate mechanisms and variation. They cannot predict citywide effect sizes.

### Proposed experiments, in priority order

1. **Follow the last steps of a job.** Trace how often an armed contact, reload, return, training purchase or reinforcement is delayed by an expired invitation, movement or a cold destination. Replay one change at a time, first reserving a remaining B2 invitation for a legal arrival action. Use the same eligibility and cooldown rules for both sides. Measure attacks per trip, safe returns, purchases, wall time and CPU.
2. **Coordinate local relief.** Test a short-lived request from a witnessed breach or an existing call to one reachable, equipped builder. Compare against the same room with no responder, a lone non-runner entrance, and an overwhelming pack. Require ordinary travel, access, AP and local revalidation. Count empty posts left behind, repeated rebuilds, recovery and displacement of medical work.
3. **Test the cost of progression.** Compare shared searches and ammunition delivery with an escort who covers one funded exchange before withdrawing. Measure XP per living day, time to Construction and Free Running, healing displaced, deaths and site-days above one. Reject a change that only shifts deaths onto escorts.

These proposals are unimplemented. Test against fixed openings, reserve seeds 10973 and 84239 for independent validation, then check late cities, moving-player boundaries and peak dispatch time. Avoid a global cadence change based on these two cities.

### Verification and reproduction

[Regression output](../reports/npc-behaviour-b8-balance-regression.jsonl) covers 34 runs and 12,369 checks, including 87 B8 balance checks and 309 B8 shelter checks. REVISED verified 9,783 parallel planner actions and 441 routes and 12,829 ordered sleep actions. The 210 ORIGINAL opportunities matched B0 after excluding B4's extra kit-shortage counter. All 210 REVISED rows matched [B8](../reports/npc-behaviour-b8-opportunities.jsonl), so the same file serves as the reference. Both revisions also passed 256 checks each across the 320 pressure trials. The trial player was placed at the far corner after a wandering zombie reached the original active tile in a preliminary neighbourhood run.

Use the [headless setup](world-simulation-baseline.md#reproduction) and [B8 campaign and day commands](#b8-controls-and-reproduction) on B8 revision `4caf4d8` and the working tree with the B8 fixes. Copy the updated observer and `tests/npc_cooperation_trials.gd` into the reference test tree. Keep the summaries beside their raw run directories. Capture trial stdout at both revisions, run the [B0 opportunities loop](#controls-and-replication) for ORIGINAL and REVISED on the updated B8 build, and time each day separately. From the repository root run the following commands with the resulting paths.

```powershell
& $console --headless --path godot --audio-driver Dummy --script res://tests/npc_cooperation_trials.gd
& $console --headless --path godot --audio-driver Dummy --script res://tests/npc_cooperation_test.gd
node godot/tools/verify_npc_behaviour_b8_balance.mjs $b8Week $afterWeek $originalLog $revisedLog $b8Legacy $b8Hybrid $afterLegacy $afterHybrid $b8Trials $afterTrials
node godot/tools/verify_npc_behaviour_b8_balance.mjs
```

The [verifier](../tools/verify_npc_behaviour_b8_balance.mjs) checks the archived summaries without arguments. Fresh reduction also checks actor time, AP and XP accounting, both opportunity matrices and the final save contents. Both B8 revisions reproduce the workload of each corresponding timed day.

On the same Windows i5-13400F host, Godot 4.7.2 headless [isolated opening-day CPU](world-simulation-baseline.md#b8-balance-measurements) changed from 37.47 to 38.91 seconds in LEGACY and from 20.39 to 20.67 in HYBRID. One sample per workload cannot establish a small cost difference or predict a late city.

## B9 measurements

30 December 2026 · [Decisions](npc-behaviour-design.md#b9--zombie-sessions-and-strategic-follow-up-under-revised) · [Daily campaign data](../reports/npc-behaviour-b9-campaigns.jsonl) · [Timings](../reports/npc-behaviour-b9-performance.jsonl) · [Opportunity trials](../reports/npc-behaviour-b9-opportunities.jsonl) · [Regression](../reports/npc-behaviour-b9-regression.jsonl)

**Keep REVISED experimental.** B9 hunters found more work in Malton. On both small LEGACY maps, the last standing human NPC was gone by day 51. The two HYBRID results moved in opposite directions. The comparison provides no basis for assuming a stable population split.

### What changed through B8

First compare Stage 10 ORIGINAL with the combined B1–B8 REVISED policy including cooperation at `52eee7d`. B9 uses the same openings. Each policy ran LEGACY and HYBRID on Original Malton with 4,000 NPCs for seven days on seed 4815, plus 60 days on Medium 30×20 random maps with 180 NPCs each on seeds 307 and 4815. The stationary Private was present and vulnerable. No holdout seeds, replacement actors, forced wakes or extra training. Compare policies within each mode and map. The three arms do not isolate individual B1–B8 contributions.

| Malton week | Humans / standing zombies | Human losses / returns | Survivor XP / attacks | Human / zombie purchases | Hunter XP / AP spent | XP per AP |
| --- | --- | --- | --- | --- | --- | --- |
| LEGACY ORIGINAL | 1,766 / 1,834 | 234 / 0 | 75,549 / 101,262 | 216 / 21 | 50,576 / 418,753 | .1208 |
| LEGACY B8 | 1,974 / 1,632 | 30 / 4 | 88,058 / 75,420 | 375 / 4 | 25,716 / 415,547 | .0619 |
| LEGACY B9 | 1,940 / 1,667 | 69 / 9 | 89,203 / 79,063 | 372 / 8 | 36,760 / 415,688 | .0884 |
| HYBRID ORIGINAL | 1,438 / 2,173 | 562 / 0 | 28,787 / 45,909 | 18 / 44 | 59,293 / 401,372 | .1477 |
| HYBRID B8 | 1,988 / 1,633 | 12 / 0 | 52,036 / 41,658 | 89 / 3 | 26,822 / 408,907 | .0656 |
| HYBRID B9 | 1,993 / 1,626 | 7 / 0 | 54,850 / 44,351 | 112 / 2 | 32,077 / 412,233 | .0778 |

The earlier [two-seed ORIGINAL](#behaviour-on-matched-campaigns) and [B8 balance](#b8-balance-measurements) results gave 477 → 63 human deaths in LEGACY and 1,148 → 22 in HYBRID. In the common 4815 replay above, B8 reduced hunter XP per AP by about half while total hunter AP changed by less than 2%. Both modes produced more human XP and fewer zombie purchases. B9 recovered part of the lost zombie income. Malton hunter hit rates were 34.9%, 33.8%, 33.7% in LEGACY and 34.7%, 34.4%, 34.8% in HYBRID in table order. Action mix and skills can change realized rates.

### Zombie work in Malton

| Week | Stands / stand AP | Ground moves / AP | Productive arrivals | Attacks | Wall attempts / breaches | Seekers / marker arrivals |
| --- | --- | --- | --- | --- | --- | --- |
| LEGACY ORIGINAL | 1,863 / 18,630 | 163,171 / 326,342 | 10,830 | 68,639 | 3,349 / 220 | 221 / 210 |
| LEGACY B8 | 2,010 / 20,100 | 172,830 / 345,660 | 5,901 | 35,916 | 11,747 / 634 | 26 / 29 |
| LEGACY B9 | 2,036 / 20,360 | 125,506 / 251,012 | 12,340 | 43,411 | 98,642 / 2,469 | 56 / 59 |
| HYBRID ORIGINAL | 1,402 / 14,020 | 137,363 / 274,726 | 25,177 | 76,788 | 2,979 / 307 | 553 / 480 |
| HYBRID B8 | 1,579 / 15,790 | 145,532 / 291,064 | 15,993 | 36,327 | 20,443 / 1,125 | 11 / 11 |
| HYBRID B9 | 1,599 / 15,990 | 137,699 / 275,398 | 18,695 | 43,156 | 24,265 / 1,179 | 7 / 7 |

The [observer](../tests/npc_behaviour_diagnostic.gd) counts NPCs by current form and goal. Hunter totals include their own stands and exclude revival seekers. XP is earned before purchases. Ground moves exclude entry and exit. A productive arrival means one or more walks followed by contact, wall work or sabotage before recovery, death or injection. Count only the first such action until another walk. Attempts count even on a miss. This proxy cannot determine the actor's intended destination. Breach means the final hit to zero, including repeat breaches after rebuilding. B9 recorded 17,199 / 4,187 successful structural hits in LEGACY / HYBRID. No Malton arm reached ruin in week one.

B9 raised productive arrivals per hundred moves from 3.4 to 9.8 in LEGACY and 11.0 to 13.6 in HYBRID. LEGACY hunters spent much more AP on visible walls. Net retained wall starts fell from 1,034 to 322. HYBRID fell from 90 to 68. Standing zombie counts include seekers. The last column pairs the final seeker census with cumulative marker arrivals, including standing on a marker. B9 seekers walked 221 / 22 times. A marked street promises no service. No seeker attacked. Downed, dormant and revivifying actors are separate in every daily row.

### Strategic opportunity audit

Malton seed 4815, strategic work only. Each rate uses standing time including recovery. The last five columns give the percentage of strategic actions with positive AP remaining followed by another eligible decision within three game minutes, at any level. Count a recovery boundary, death, injection or censored end without an observed resumption as a miss. A prompt decision can change plans or decline work. It need not spend AP.

| Side | Eligible per day | AP per day | Idle at cap | Attack | Move | Enter | Barricade or break | Heal |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| ORIGINAL survivor | 28.87 | 16.35 | 72.5% | 81.6% | 8.2% | 91.8% | 68.8% | 73.9% |
| ORIGINAL hunter | 33.78 | 51.76 | 2.2% | 65.8% | 10.7% | 96.5% | 63.4% | — |
| B8 survivor | 44.18 | 31.52 | 58.2% | 90.1% | 99.0% | 50.9% | 91.9% | 57.3% |
| B8 hunter | 33.65 | 52.81 | 1.0% | 68.2% | 69.9% | 99.5% | 46.0% | — |
| B9 survivor | 46.41 | 32.92 | 56.7% | 92.0% | 96.0% | 51.1% | 93.2% | 95.9% |
| B9 hunter | 42.46 | 53.35 | 0.7% | 87.7% | 63.6% | 98.9% | 71.9% | — |

* **Scheduling.** B8's extra arrivals admitted only invited workers, leaving ready opponents as passive targets. Mutual attacks can wake the block after one minute. Reload and other work use three and may miss the phase cutoff. B9 offers a bounded local continuation and reciprocal contact. Survivor reload rose from 89.9% to 92.4%, equip from 66.4% to 68.5%. Search slipped from 99.9% to 99.5%. B9 counted 259,932 survivor and 102,328 hunter opportunities on supplementary passes, including responders. The [cold-contact controls](../tests/npc_zombie_session_test.gd) verify both initiators, a loaded shot, cooldown exclusion, no self-renewal and identical continuation after reload. The rates provide no evidence of a general zombie preference in attack dispatch. They do show a substantial entry gap.
* **Behaviour.** A survivor's return often ends the job deliberately. Quiet melee preparation can also finish work. A hunting zombie entering a building is beginning an inspection. The entry statistic mixes these cases. The lower movement rates and high survivor cap time remain concerns. LEGACY uses no strategic follow-ups at all, so its B9 increase in breaches and long-run collapses cannot be caused by those follow-ups. Individual hunters now recognize visible walls and can spend their last AP on contact.
* **Mechanics.** Every wall hit, strike, stand and walk uses ordinary prices and probabilities. Survivors must source tools and ammunition, survive recovery, qualify and reach patients. Hunters can use claws repeatedly. Sleeping actors remain targets. Earned XP, group concentration, AP availability and contact geography interact. These runs cannot separate their individual causal effects.

### Day 60 on smaller maps

Values in each cell are seed 307 / seed 4815. Each map starts with 90 humans and 90 zombie NPCs. Ruin commands count completions across rebuilds. The terminal stock counts buildings still ruined.

| Policy | Humans | Standing zombies | Seeking | Human returns | Hunter XP/AP | Ransacks | Ruin commands | Ruins remaining |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| LEGACY ORIGINAL | 22 / 8 | 158 / 172 | 68 / 82 | 1 / 5 | .0278 / .0289 | 850 / 875 | 170 / 175 | 161 / 170 |
| LEGACY B8 | 74 / 64 | 106 / 116 | 16 / 26 | 20 / 18 | .0218 / .0223 | 450 / 617 | 89 / 123 | 67 / 114 |
| LEGACY B9 | 0 / 0 | 180 / 180 | 90 / 90 | 10 / 14 | .0543 / .0382 | 1,135 / 1,125 | 227 / 225 | 220 / 225 |
| HYBRID ORIGINAL | 48 / 14 | 131 / 166 | 42 / 76 | 0 / 0 | .0144 / .0223 | 425 / 935 | 85 / 187 | 85 / 187 |
| HYBRID B8 | 40 / 11 | 139 / 169 | 50 / 79 | 4 / 7 | .0349 / .0305 | 590 / 930 | 118 / 185 | 116 / 185 |
| HYBRID B9 | 15 / 27 | 165 / 151 | 75 / 61 | 1 / 5 | .0358 / .0331 | 930 / 871 | 186 / 174 | 186 / 173 |

B9 LEGACY first recorded zero standing humans on days 51 / 45. All 90 deceased survivors per city still sought revival at the end. B9 HYBRID lost 25 standing humans on one seed relative to B8 and gained 16 on the other. Two NPCs were down on the second seed. The random maps recorded no seeker marker arrivals. Do not infer marker coverage or universal service failure from this. B9 recorded 5 / 6 Feeding Groans in the HYBRID long runs and no Bellow in any campaign. Controlled calls exercise both skills. Smaller maps have different geography and more active territory. Long-run Malton, moving-player exposure, independent seeds, peak stalls and recovery after collapse remain open.

### Verification and reproduction for B9

[35 regression runs](../reports/npc-behaviour-b9-regression.jsonl) passed 12,493 checks, including 124 B9 checks. REVISED parallel planning matched 9,783 ordered actions and 441 routes. Threaded sleep matched 13,066 actions. All 210 ORIGINAL trials reproduced B0 after excluding the later kit-shortage counter. REVISED active and LEGACY trials matched. Compared with B8, 35 trials changed across contact and live-threat openings. All 18 terminal saves reloaded. ORIGINAL matched the 260 corresponding Stage 10 daily observations and six hashes. B8 matched both archived Malton endpoints. [Sequential opening-day CPU](world-simulation-baseline.md#b9-measurements) was 39.59 / 22.11 seconds.

Use the [headless setup](world-simulation-baseline.md#reproduction) and PowerShell 7 from repository root. Run the matrix below with the B9 observer on `52eee7d` for ORIGINAL and B8 REVISED, then on B9 for REVISED. Keep the three JSONL summaries beside their case directories. On B9 run the [B0 opportunity loop](#controls-and-replication) for both policies and concatenate the two [isolated day](#b8-controls-and-reproduction) JSONL results in mode order. Pass the six file paths to the [verifier](../tools/verify_npc_behaviour_b9.mjs). Without arguments it checks the retained reports.

```powershell
$cases = foreach ($map in '4815 malton 4000 7','307 random medium 60','4815 random medium 60') {
    foreach ($mode in 'LEGACY','HYBRID') { "$mode $map" }
}
& godot/tools/world_simulation_campaign.ps1 -GodotPath $engine -BehaviourDiagnostics -BehaviourPolicy $policy -Workers 6 -Cases $cases
& $console --headless --path godot --audio-driver Dummy --script res://tests/npc_zombie_session_test.gd
node godot/tools/verify_npc_behaviour_b9.mjs $original $b8 $b9 $times $originalTrials $revisedTrials
node godot/tools/verify_npc_behaviour_b9.mjs
```

## B9 follow-up

30 December 2026 · [Daily observations](../reports/npc-behaviour-b9-followup-campaigns.jsonl) · [Tests](../reports/npc-behaviour-b9-followup-regression.jsonl) · [CPU](world-simulation-baseline.md#b9-follow-up) · [Decision](npc-behaviour-design.md#b9-follow-up--withdrawal-before-recovery)

### Paired design

Eight runs per mode and seed. Each started with the same Medium 30×20 layout, 90 human NPCs, 90 zombie NPCs, stationary Private and opening random state. Use random seeds 307 and 4815 in LEGACY and HYBRID for 60 days. The controls replay [B9](#b9-measurements) with passive recovery observations. Each opening experiment changes one aspect of B9 or adds to the preceding experiment. The behaviour comparisons use the normal opening. No intervention compensates for deaths. Shared starting seeds cannot keep later random draws aligned after different actions or skipped stir rolls.

| Arm | Opening and subsequent eligibility |
| --- | --- |
| control | Standard B9 with 14 standing and 76 dormant. Every dormant corpse gets the usual 20% daily chance to stir. |
| labs | Replace every seventh non-assistant human job with a standard Lab Assistant before setup. The two cities start with 20 and 24 assistants instead of 9 and 13. Other occupations lose those slots. |
| cold | Four standing and 86 dormant. Ordinary daily draws from the first midnight. |
| xp | Same four standing. Each midnight make a cumulative fraction of the other 86 eligible in roster order, rounded down. Use human-form XP earned by the starting human cohort divided by 9,000, capped at one. Spending XP or dying never reverses progress. |
| skills | Also cap the fraction at the number of distinct starting humans who bought at least one human skill divided by 45. The two thresholds test 100 mean XP and half the starters buying a skill. They are exploratory assumptions. |
| escape | Standard opening plus the REVISED withdrawal change alone. |
| cover | Add a final pass at the barricade before sleep, reserving three AP and preserving ground access. |
| repair | Also let equipped builders consider local repairs from a secure room before discretionary outings. With a clear doorway and at least 20 AP beyond the repair price, tolerate one visible zombie on a neighbouring street. |

Eligibility in the last two opening experiments merely permits the ordinary stir draw. Standing still costs AP. These experiments do not change slain survivors, revival, Brain Rot or the ongoing strength of any actor. Neither gate knows whether a particular street has a defender. Both can stall when contact is rare or income concentrates among a few actors.

### How the controls failed

Across both LEGACY cities, 189 of 204 human deaths were indoors. In 127 cases the actor began the fatal recovery with a standing non-seeker already in the room. A decision trace on 4815 showed defenders stopping after an attack with eight AP and no adjacent intact refuge. The same branch ran before the existing fallback for unarmed medical workers. The [regression scene](../tests/npc_collapse_test.gd) separates the missing exit decision from cases where there is nowhere quiet to go.

| LEGACY controls combined | Humans | Held safehouses | Ruins | Memories / Ransack purchases | Builders | Technicians / carrying syringes | Deaths / returns |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Day 10 | 169 | 95 | 0 | 4 / 0 | 16 | 16 / 3 | 13 / 2 |
| Day 20 | 148 | 83 | 29 | 13 / 4 | 14 | 18 / 3 | 38 / 6 |
| Day 30 | 130 | 56 | 106 | 41 / 6 | 18 | 15 / 3 | 70 / 20 |
| Day 40 | 60 | 15 | 288 | 86 / 21 | 6 | 6 / 2 | 144 / 24 |
| Day 50 | 3 | 1 | 423 | 94 / 26 | 0 | 1 / 0 | 201 / 24 |

The early losses preceded ruin. Later the pool of intact shelter shrank as hunters learned door and ruin skills. Only five technicians ever held syringes, four actually injected and returns stopped by day 40. Counts of skills are cumulative purchases. Builders, technicians and carriers are standing census counts and may overlap. Repeated deaths and breaches are events. The parallel loss of buildings and specialists is evidence of a reinforcing problem, with no separate causal estimate for each skill.

LEGACY has no strategic follow-up. HYBRID accumulated just 552 breaches and 17 ruins by day 30 against 1,127 and 106 in LEGACY. It also had only 45 first human buyers against 66. Cadence affects work and exposure on both sides. No scheduling adjustment is required to reproduce the collapse.

### Opening experiments

Pairs within cells are the two seeds in order. The last two columns aggregate the two cities at day 20. XP is total human-form earnings divided by 180 and rounded. Buyers count distinct members of the starting human cohorts with a human skill purchase. A hunter-day is 14,400 steps in the standing non-seeking zombie state.

| Mode and opening | Humans day 60 | Dormant day 60 | Hunter-days through day 60 | Mean XP day 20 | Buyers day 20 |
| --- | --- | --- | --- | --- | --- |
| LEGACY control | 0 / 0 | 0 / 0 | 10,019 | 80 | 59 |
| LEGACY labs | 0 / 0 | 0 / 0 | 10,012 | 85 | 63 |
| LEGACY cold | 0 / 0 | 0 / 0 | 9,913 | 93 | 66 |
| LEGACY xp | 3 / 0 | 0 / 0 | 7,415 | 78 | 48 |
| LEGACY skills | 0 / 13 | 0 / 23 | 5,276 | 61 | 34 |
| HYBRID control | 15 / 27 | 0 / 0 | 10,020 | 50 | 39 |
| HYBRID labs | 49 / 36 | 0 / 0 | 10,038 | 55 | 41 |
| HYBRID cold | 25 / 80 | 0 / 0 | 9,932 | 50 | 40 |
| HYBRID xp | 38 / 65 | 3 / 38 | 3,840 | 23 | 11 |
| HYBRID skills | 90 / 33 | 65 / 35 | 2,171 | 20 | 11 |

* **More assistants** improved HYBRID endpoints. In LEGACY, 11 injectors instead of four produced 38 returns instead of 24, alongside 218 deaths instead of 204. The cities actually accumulated fewer standing survivor-days, 4,965 against 5,948. A job swap also displaces combat and other professions. It cannot guarantee reachable supplies, patients or shelter.
* **Fewer starters** bought at most one extra day before half the original dead had stirred. Both cold LEGACY cities lost everyone. HYBRID varied widely despite similar total hunter exposure.
* **XP pacing** gave a real training lead relative to exposure. At the first daily census with 45 or fewer dormant corpses, LEGACY had 24 and 17 first buyers on days 17 and 21, against three and one on day two in the controls. Both cities then faced full activation and had just three humans left between them at day 60. The lead did not translate to faster training per calendar day.
* **Adding the purchase gate** slowed both sides. HYBRID 307 retained all 90 humans while 65 zombies were still dormant and only 13 humans had bought skills by day 60. The same gate left HYBRID 4815 with 33 humans. Skills and XP are unevenly distributed, and combat, sampling and treatment opportunities themselves depend on contact. Keep the existing opening and daily mechanics. These tests give no reliable rule for how much pressure a population can handle.

### Survivor decisions with standard openings

Pairs are seed 307 / 4815. Remaining columns combine the two cities. Survivor-days sum time standing as a human, including time after revival. Contact deaths here mean deaths while offline following recovery begun with a standing hunter in the room. The repair row is the shipped REVISED experiment.

| Mode and decision | Humans day 40 | Humans day 60 | Survivor-days | Contact deaths | Repairs | Ruins day 60 | Hunter attacks | Breaches | Hunter XP/AP |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| LEGACY B9 | 38 / 22 | 0 / 0 | 5,948 | 127 | 7 | 445 | 21,662 | 1,435 | .0462 |
| LEGACY escape | 65 / 49 | 1 / 0 | 7,211 | 1 | 5 | 461 | 20,456 | 1,559 | .0479 |
| LEGACY cover | 67 / 61 | 1 / 1 | 7,708 | 0 | 13 | 455 | 22,023 | 1,807 | .0516 |
| LEGACY repair | 74 / 61 | 0 / 1 | 7,810 | 0 | 8 | 439 | 22,377 | 1,815 | .0517 |
| HYBRID B9 | 72 / 80 | 15 / 27 | 8,716 | 70 | 2 | 359 | 16,326 | 975 | .0344 |
| HYBRID escape | 72 / 85 | 33 / 61 | 9,628 | 0 | 2 | 245 | 13,239 | 1,331 | .0329 |
| HYBRID cover | 84 / 87 | 63 / 87 | 10,332 | 0 | 0 | 49 | 9,488 | 1,164 | .0247 |
| HYBRID repair | 84 / 87 | 63 / 87 | 10,332 | 0 | 0 | 49 | 9,488 | 1,164 | .0247 |

**Keep REVISED experimental.** The escape decision addresses a specific fatal recovery pattern. It transfers some risk to the street. Deaths during street recovery increased from 15 to 28 in LEGACY and from zero to seven in HYBRID. Barricading before recovery added survivor-days in both modes. The additional repair option worked in controlled scenes, with mixed campaign evidence. Compared with cover alone, LEGACY gained 102 survivor-days and finished with 16 fewer ruins but completed five fewer repairs and lost one additional standing survivor at the endpoint. HYBRID saw no additional benefit. Retain the option for its local utility. Do not infer a general repair throughput gain.

**The remaining LEGACY failure is late and severe.** On day 40 the two cities still held 58 safehouses, with 16 builders, eight equipped, 22 kits and 13 syringes on technicians. By day 50 this fell to 13 safehouses, two builders, one equipped, no kits and no stocked technicians. Repairs and returns stopped by day 45. By day 60 there were 439 ruins among 496 buildings, no held safehouses and 179 seekers. The ordinary costs of aging ruins, required tools, lights in dark buildings and the need to clear standing zombies all constrain rebuilding. A viable decision in one room cannot guarantee a staffed repair and revival network.

Hunter decisions and combat rules stayed fixed throughout the follow-up. The final cities accumulated 9,988 / 10,047 hunter-days in LEGACY / HYBRID against 10,019 / 10,020 in the controls. Hunter income rose in LEGACY. HYBRID hunters attacked less and earned less per AP despite more breaches. Reduced contact also left HYBRID with 58 first human buyers against 60. These paths reflect different work and encounter opportunities. Two development seeds cannot establish equilibrium or isolate every scheduling effect. Longer Malton runs, moving players, independent validation and the loss of stocked specialists remain open.

### Reproducing the study

Use the [headless setup](world-simulation-baseline.md#reproduction), PowerShell 7 and separate project copies to keep the runtime variants isolated. Start with the follow-up tree including its tests and runner. In a disposable copy, the four files below from `52eee7d` give the B9 control because B9 itself left those files unchanged. Retain all B9 zombie and scheduling code in every copy. Run the five opening cases on that control copy. For the last three batches use `-CollapseStudy control` so that runtime behaviour is the only variable.

| Batch | Files under `godot/scripts/` |
| --- | --- |
| control, labs, cold, xp, skills | Use `npc_ai.gd`, `shelter_work.gd`, `npc_utility/field_work.gd` and `npc_utility/cooperation.gd` from `52eee7d` |
| escape | Use both follow-up utility files with the overnight barricade block in `cooperation.gd` omitted |
| cover | Use both complete follow-up utility files with the original two repair files |
| repair | Complete follow-up tree |

```powershell
$cases = foreach ($seed in 307,4815) {
    foreach ($mode in 'LEGACY','HYBRID') { "$mode $seed random medium 60" }
}
& godot/tools/world_simulation_campaign.ps1 -GodotPath $engine -Workers 4 -Cases $cases -BehaviourPolicy REVISED -CollapseStudy $arm
& $console --headless --path godot --audio-driver Dummy --script res://tests/npc_collapse_test.gd
node godot/tools/verify_npc_collapse.mjs $control $labs $cold $xp $skills $escape $cover $repair
node godot/tools/verify_npc_collapse.mjs
```

Keep each summary beside its four case directories for terminal save hash checks. The [verifier](../tools/verify_npc_collapse.mjs) checks the reduced archive without arguments. The engine harness audits individual ledgers, clocks and save round trips. The reducer also checks AP flows, XP, actor time, opening conditions and exact B9 replay including all four final save hashes. Observed campaigns ran concurrently and do not provide CPU timings.

## B9 strategic-only campaigns

30 December 2026 · [Daily city and district data](../reports/npc-behaviour-b9-strategic.csv) · [Daily purchases by skill](../reports/npc-behaviour-b9-strategic-skills.csv) · [Test harness](../tests/npc_strategic_study.gd) · [Verification](../tools/verify_npc_strategic.mjs)

**Three of four skill-linked cities lost at least 85 of 90 standing humans by the 50-hour mark.** The fourth retained everyone and bought only one human skill. Where the game became dangerous it usually stayed red. The danger arrived at very different times.

### Translating play time

The [clock](../scripts/simulation.gd) advances one game minute per real second at normal speed. The player gains one AP per 30 simulated minutes, including during sleep. Only sleeping NPCs get the double gain. At the [default 32× sleep speed](../scripts/catalog.gd), 180 seconds of continuous play spends the assumed 50 AP and normally earns six back. Assume the player starts spending before the first refill and starts sleep at six AP. Repaying 44 AP takes 1,320 game minutes or 41.25 real seconds. This gives 16.27 cycles per hour, 813 complete cycles plus part of the next over 50 hours, and 846.96 game days including the partial cycle. Use **day 847**.

If the session instead ends at zero AP, full sleep costs 46.875 seconds. That gives 15.87 cycles per hour and about 925 game days. At day 925 all four skill-linked cities had the same human counts, losses, returns and purchase totals as at day 847. Human XP on 911 had risen from 7,635 to 7,683. These estimates exclude menus, sleep interruptions, AP debt, capped refills and CPU slowdown. The player clock sets the observation window only. No player took actions in these cities.

### Experiment

Run REVISED with the strategic scheduler for every block on 30×20 Medium random maps. Each map has six 10×10 districts, 248 buildings, 90 human NPCs and 90 initial zombie NPCs. The existing B9 **skills** experiment starts four standing. At midnight the fraction of the other 86 eligible to stir is the least of one, cumulative human-form earnings of starting humans divided by 9,000, and the number of distinct first human skill buyers divided by 45. Round the additional eligible count down. The normal daily 20% roll and paid stand still apply. The **control** uses 14 standing with all remaining corpses eligible immediately. Compare within seed. This pairing measures the combined opening and release rule. No job changes, new NPCs, adaptive quota or changes to gameplay.

### Human population over time

| Opening and seed | Day 60 | Day 120 | Day 180 | Day 360 | Day 450 | Day 600 | Day 847 | First day at 45 or fewer |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Skills 307 | 87 | 74 | 2 | 2 | 2 | 2 | 2 | 133 |
| Skills 4815 | 90 | 90 | 90 | 90 | 90 | 90 | 90 | Never observed |
| Skills 23 | 80 | 1 | 1 | 1 | 1 | 1 | 1 | 83 |
| Skills 911 | 90 | 90 | 90 | 90 | 50 | 5 | 5 | 453 |
| Control 307 | 79 | 11 | 10 | 6 | 6 | 2 | 2 | 88 |
| Control 4815 | 57 | 0 | 0 | 0 | 0 | 0 | 0 | 65 |
| Control 23 | 71 | 1 | 0 | 0 | 0 | 0 | 0 | 84 |
| Control 911 | 51 | 5 | 4 | 4 | 4 | 4 | 4 | 63 |

The three skill-linked crossings were roughly 7.8, 4.9 and 26.7 hours of play. Seed 911 had no human death until day 400, then fell to eight survivors by day 480. Judging it after 60 days would miss that reversal. The mean endpoint of 24.5 humans is strongly influenced by 4815. The median was 3.5. The controls all reached half population within 88 days.

### Death, revival and progression through day 847

Losses and returns count events, including repeat deaths. Returns are paid human stands after injection. All injections had completed by this census. XP is cumulative before purchases by acting form. Buyers count distinct starting humans purchasing a human skill, including buyers who later died. Living buyers are the standing subset. Starting skills are excluded.

| Opening and seed | Deaths | Returns | Human XP | Human XP/AP | Purchases | Buyers / living | Zombie XP | Zombie purchases |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Skills 307 | 96 | 8 | 10,857 | .1510 | 66 | 36 / 1 | 8,904 | 67 |
| Skills 4815 | 0 | 0 | 600 | .0151 | 1 | 1 / 1 | 427 | 2 |
| Skills 23 | 89 | 0 | 7,812 | .1232 | 43 | 28 / 1 | 7,194 | 54 |
| Skills 911 | 85 | 0 | 7,635 | .0700 | 43 | 24 / 3 | 9,025 | 71 |
| Control 307 | 103 | 15 | 10,739 | .0772 | 67 | 34 / 1 | 11,479 | 80 |
| Control 4815 | 95 | 5 | 6,804 | .1191 | 32 | 20 / 0 | 7,467 | 37 |
| Control 23 | 94 | 4 | 7,402 | .1157 | 46 | 29 / 0 | 9,360 | 44 |
| Control 911 | 87 | 1 | 6,801 | .1251 | 37 | 22 / 2 | 8,536 | 35 |

The four experimental cities recorded 270 human deaths and eight returns. Two injectors on 307 made all eight. Seven returns lasted at least a day, but every revived patient died again before the endpoint. On 23 and 911, ten and eight Lab Experience purchases respectively failed to translate into a single injection. Across the four cities 89 humans bought skills and only six buyers were still standing as humans. On 4815 the sole purchase was Construction on day eight. That city stopped earning human XP after day 60.

### How dangerous was the endgame?

| Skills seed | Humans | Hunters | Seeking revival | Dormant | Ruins | Held shelters | Districts at day 847 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| 307 | 2 | 72 | 88 | 18 | 226 | 2 | 6 red |
| 4815 | 90 | 5 | 0 | 85 | 7 | 66 | 1 green, 5 yellow |
| 23 | 1 | 57 | 89 | 33 | 231 | 1 | 6 red |
| 911 | 5 | 49 | 85 | 41 | 230 | 1 | 5 red, 1 grey |

Deaths did add to the visible undead population. Every former human standing as a zombie at every daily census was a revival seeker. The [death rule](../scripts/simulation.gd) assigns that goal to original human NPCs. The [district assessment](../scripts/suburb_index.gd) subtracts seekers from zombie pressure. For example, 160 standing undead on 307 meant 72 hunters. Dormancy alone is a poor danger measure.

Count each seed once per day on days 1–847. A three-way mix requires green, yellow or orange, and red or grey **at the same census**. It occurred on 307 during days 114–118 and on 911 during days 430–433, 436 and 438–440. That is 13 of 3,388 city-days (0.38%). Seed 23 passed from mixed intermediate and dangerous conditions to near-total loss without a simultaneous green district. Seed 4815 never recorded red or grey. All six districts were red or grey on 703, 0, 753 and 362 days respectively in table order. No district recorded a return from an observed red/grey loss to green/yellow under the existing campaign recovery measure. Daily sampling can miss shorter changes.

**High danger and sustained action diverged.** Over days 601–847, the four cities together recorded just one additional hunter attack. Most potential victims were dead or unreachable in practice. In the quiet outlier 4815, days 61–847 added exactly 47,213 moves, 47,213 entries and 47,213 exits without a single hunter attack. The counts warrant tracing repetitive travel and entry choices before changing reanimation. They cannot prove an individual repeated the same path. Skills gate future contact while contact supplies most XP. An uneventful opening can therefore persist for hundreds of days. A player could disturb those patterns. These experiments measure background strategic play only.

### Reproduction and validation

From the project root with PowerShell 7 and the [headless setup](world-simulation-baseline.md#reproduction), use the following for each opening. Keep the case directories beside the runner's printed output prefix. The verifier reads the daily logs and terminal saves directly.

```powershell
$cases = foreach ($seed in 307,4815,23,911) { "HYBRID $seed random medium 935" }
foreach ($arm in 'skills','control') {
    & godot/tools/world_simulation_campaign.ps1 -GodotPath $engine -StrategicOnly -CollapseStudy $arm -BehaviourPolicy REVISED -Cases $cases -Workers 4
}
node godot/tools/verify_npc_strategic.mjs $skillsPath $controlPath
node godot/tools/verify_npc_strategic.mjs
```

The archive covers the common 0–934 window, 7,480 daily rows plus the day-935 save hashes. The original control 911 terminal check loaded with standard player radii. A travelling horde changed to detailed mode, preventing emission of that final row. The [reload factory](../tests/world_simulation_campaign.gd) now preserves all-strategic membership for this harness. Independently reloaded all eight original terminal files and verified population integrity, clock, RNG, metrics and world events. Retained the uninterrupted daily observations without extrapolating the missing row. No result at either 50-hour horizon depends on that row.

## B9 strategic balance

30 December 2026 · [Daily censuses](../reports/npc-behaviour-b9-balance.csv) · [Skill purchases by day](../reports/npc-behaviour-b9-balance-skills.csv) · [Earlier comparison](../reports/npc-behaviour-b9-strategic.csv) · [Decision rules](npc-behaviour-design.md#b9-strategic-balance-follow-up)

### Protocol

Reuse the four skill-linked starts in seed order 307, 4815, 23 and 911. Each 30 × 20 medium city has six districts, 90 human starters and 90 dedicated zombies, four initially standing. All 600 blocks stay strategic. The player is absent. The verifier matches opening RNG states, counts purchases and checks population, exposure, earnings, collapse days and terminal hashes. Paired starts do not keep later random draws aligned after behaviour changes. These are tuning seeds, with no independent holdout.

At midnight the existing study permits 4 + floor(86 × min(1, human-form XP / (90 × release XP), distinct human buyers / 45)) dedicated zombies. Eligibility still requires an ordinary stir and paid stand. The reference denominator is 100 XP per starter. Raising it delays pressure, even after most actors learn useful skills. It does not delay human deaths or change the rules for returning from death. These are test settings only.

The horizon remains 935 days, covering the earlier 847 and 925 day estimates. Sample daily before stopping. Stop at zero standing humans and no pending injection, or after three days with at most nine standing and no pending injection or return. From bal4 onward another stop covers seven days with at most 18 standing, no green or yellow district and no pending injection or return. These are measurement cutoffs. No NPC sees them. A stop does not prove extinction. Negative limits are retained common prefixes of superseded experiments. They have no final save claim. Missing measurements are −1. Terminal old_ruins counts ruins at least 50 days old. Their base repair cost is at least 51 AP before any applicable discount.

### What the trials isolated

* The old 4815 run alternated moves, entries and exits for hundreds of days with no attack. Seeded door choices and completing exploration helped expose real targets. Another failure appeared during the slower screens. Builders could restore the same wall between attacks, while each hit looked productive. A six-hour memory could expire during an ordinary ten-hour recovery for 20 AP. Counting net progress across rest allowed a new search.
* The random maps had no advertised revive points in the earlier terminal saves. Specialist coverage and access to hospitals and labs varied by district. Scanners, a common public meeting place and cross-district supply trips let trained workers find real patients. Deaths and returns are events, including repeated conversions. High turnover alone does not demonstrate durable rescue.
* A dead survivor can still be infected after revival. In bal7slow, seed 4815 reached 52 deaths from infected actions by day 121. This differs from simply being infected when killed. A kit can cure the infection before the AP charge takes HP. The later trials also count survivors waiting at 1 HP. They remain in the human total.
* An eligible hunter can stand again repeatedly after a kill. Humans need a sample, syringe, route and living rescuer. Ruins gain one base repair AP per full day. The same strategic schedule allows progress on both sides, but cannot compensate for loss of tools, services or medical reach. No population feedback or change to prices, rolls, starting equipment, Brain Rot, XP or combat resolution was used.

| Trial | Full release XP | Main decision tested |
| --- | ---: | --- |
| bal1 | 100 | Axe acquisition and training, gun-specific training gate, meeting points, door choice |
| bal2 | 100 | Basic Firearms threshold, office surveys and longer supply trips |
| bal3 / bal3slow | 100 / 1,000 | Share axes, limit weak outings, hold kits and coordinate on a central churchyard |
| bal4 | 100 | Cross-district leads and six-hour siege memory |
| bal5 / bal5slow | 100 / 2,000 | Inspection patrols and broader training |
| bal6 / bal6slow / bal6long | 100 / 2,000 / 5,000 | Remember rebuilt walls across recovery |
| bal7 / bal7slow | 100 / 2,000 | Kit reserves, infection triage and earlier withdrawal |
| bal8 / bal8slow / bal8long | 100 / 2,000 / 5,000 | Avoid lethal spending, help infected patients and hold when armed without safe cover |
| bal9 / bal9slow / bal9mid / bal9long | 100 / 2,000 / 3,500 / 5,000 | Up to nine funded strikes per isolated target, only Doctors and Medics deliberately heal zombies for XP |
| trail1 / trail2 / trail35 / trail5 | 100 / 2,000 / 3,500 / 5,000 | Retain a scent source without renewing a failed siege on an unchanged address |

### Matched day 40 at the original pace

Totals across the same four maps, 360 starting humans. Earlier runs did not count kills. An attack is an attempt. A kill is a knockdown, so the same opponent can be killed again.

| Decisions | Standing | Deaths | Returns | Human XP | Purchases | Buyers | Kills | Repairs | Ruins | Red/grey recoveries |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Earlier skills | 357 | 3 | 0 | 5,985 | 24 | 19 | — | 0 | 22 | 0 |
| bal8 | 185 | 225 | 50 | 81,676 | 704 | 250 | 999 | 112 | 548 | 2 |
| bal9 | 204 | 207 | 51 | 92,246 | 838 | 276 | 1,173 | 116 | 538 | 5 |

In bal9, combat earned 75,169 XP, extraction 7,944, healing 8,510 and revival 510. Survivors used axes for 91,290 of 117,298 strikes and guns for 1,807. They healed other survivors 1,673 times and performed 31,383 barricade actions. Hunter attacks rose from 3,251 to 52,904, breaches from 103 to 1,264 and hunter XP/AP from 0.050 to 0.137. This includes the feedback from faster release. It is not a test with fixed exposure.

On seed 4815 at day 40, one buyer and 541 hunter attacks became 70 buyers and 12,124 hunter attacks. Across all four maps, purchases included 144 Hand-to-Hand, 100 Axe Proficiency, 133 Construction, 73 First Aid and 74 Lab Experience. All four bal9 cities made every initial zombie eligible by days 23 / 29 / 24 / 30. Half-population days were 49 / 41 / 36 / 43. By the four stops, 293 of 329 standing seekers were at potential meeting sites, and 64 of 397 deaths were repeat deaths. Services could not keep up once the network failed. There were no deaths directly from infection at this pace. The slower trials are needed to observe longer-term infection pressure.

### Later stalls and trade-offs

The 2,000-XP comparison illustrates a trade-off. At day 100, bal6slow had 241 standing humans, 254 kits and 438 ruins. After changes to care and retreat, bal8slow had 348 standing, 648 kits and 210 ruins. Longer attacks in bal9slow yielded 1,424 kills against 1,198 in bal8slow but only 314 standing humans and 263 ruins. Earlier earnings also advanced release. Longer fights help progression and carry a survival cost.

The first three bal9slow saves had 51 former technicians carrying syringes on the wrong side of the revival queue and zero stocked living technicians. Seed 911 had 20 humans but no functional lab, available syringe, repair, return, kill or skill purchase throughout days 220–250. Only extraction earned XP. The run was stopped manually. In bal8long, seed 23 was stopped after days 390–450 passed with no kills, repairs, returns or green/yellow districts. Negative limits record the retained windows. Some earlier short screens were superseded for all four seeds.

A high headcount could also hide deadlock. In bal9long, seed 23 held 81 humans through days 550–600 with 19,197 wall strikes and 4,800 moves, zero productive arrivals and zero attacks on humans. Seed 911 had 20 people, no functioning lab, 25,887 wall strikes and zero attacks on humans over days 480–530. Retained those manual endpoints. The code treated a persistent Scent Trail like fresh sight even when the address stayed behind the same rebuilt wall. A controlled test reproduced this bypass. The correction keeps the actual trail and allows dispersal. A new location and a visibly weakened wall still warrant pursuit.

At 5,000 XP and day 200, changing trail handling increased human kills from 1,344 to 1,916, returns from 109 to 286 and purchases from 951 to 1,404, while standing humans fell from 302 to 270. The previous quiet city on seed 23 reached 314 returns and 583 purchases by its day-371 stop. It again became dangerous. All four final 100-XP save hashes matched bal9, where nobody had purchased Scent Trail.

### Final release comparison

A recovery requires an observed transition into red or grey followed by yellow or green, possibly through orange. Repeated red entries can occur before one recovery. A mixed day requires green, yellow or orange, and red or grey together in the same city. Queue clears count city-wide positive-to-zero changes in the proxy with at least one return that day. Movement also affects the proxy. These counts are conservative indicators of service, not verified individual wait times. See the [per-seed results](../reports/npc-behaviour-b9-balance-summary.csv).

The following are cumulative outcomes at each run's own stop. Longer runs have more opportunities. Compare fixed days above for rates and progression.

| XP for full release | Stop days in seed order | Deaths | Returns | Human XP | Purchases | Kills | Mixed days / observed days | Returns from red or grey / losses |
| ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 100 | 58 / 53 / 48 / 56 | 397 | 68 | 108,403 | 959 | 1,388 | 3 / 215 | 6 / 70 |
| 2,000 | 173 / 142 / 190 / 178 | 781 | 441 | 223,221 | 1,796 | 2,618 | 17 / 683 | 3 / 48 |
| 3,500 | 204 / 193 / 245 / 280 | 806 | 484 | 213,692 | 1,664 | 2,432 | 83 / 922 | 0 / 70 |
| 5,000 | 310 / 210 / 371 / 262 | 944 | 609 | 256,284 | 1,964 | 2,798 | 46 / 1,153 | 3 / 65 |

**None of the four settings sustained a 50-hour game.** Every final run met a collapse criterion before day 847. The 3,500-XP setting produced the most mixed days, with 10 / 17 / 40 / 16 per city and 227 orange-to-yellow/green transitions. No district on that setting recovered to yellow or green after entering red or grey. The 5,000-XP setting kept every city going longest relative to the original 100-XP pace. By the stops 297 of the 360 original zombies were still dormant. Stretching the opening alone failed to create sustainable pressure and recovery.

| Full release XP | Humans on day 100 | Human XP | Purchases | Living generalists | Kills | Returns | Repairs | Ruins |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 2,000 | 319 | 108,885 | 954 | 34 | 1,377 | 85 | 363 | 242 |
| 3,500 | 328 | 83,423 | 720 | 25 | 1,046 | 66 | 292 | 193 |
| 5,000 | 356 | 66,963 | 598 | 21 | 834 | 21 | 231 | 76 |

At 2,000 XP on seed 23, 77 humans were standing on day 170 and four on day 190 despite 215 cumulative returns. Across the four cities at that pace, 101 converted workers carried syringes and knew Lab Experience at the stops. Only one living worker met both conditions. The queue proxy cleared with returns on 19 days, yet 248 of 340 remaining seekers were at meeting sites at the end. Survivors healed others 4,151 times, placed or reinforced barricades 74,919 times and completed 855 repairs. Of 856 final ruins, 266 were at least 50 days old. Infection killed nobody through their own AP spending in the final experiments. Up to eight people in one census were waiting at critical HP. They are still counted as standing.

### Hunter work and scheduling

| XP | Hunter XP/AP | Standing AP | Walking AP | Productive arrivals / moves | Attacks | Breaches | Ransacks | Ruin actions |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 100 | 0.110 | 16,748 | 229,627 | 18,045 / 119,174 | 65,469 | 1,547 | 4,920 | 981 |
| 2,000 | 0.202 | 21,894 | 95,831 | 20,775 / 69,529 | 78,305 | 1,557 | 8,461 | 1,673 |
| 3,500 | 0.216 | 19,063 | 77,964 | 17,603 / 63,706 | 66,091 | 1,444 | 8,620 | 1,706 |
| 5,000 | 0.218 | 20,705 | 97,759 | 20,211 / 81,670 | 68,973 | 1,496 | 8,754 | 1,732 |

A prompt follow-up means another opportunity within three simulated minutes of a strategic action that left AP and a standing actor. Across the four final settings, survivor attack opportunities resumed promptly 90.2–92.2% of the time, barricading 86.8–87.7%, search 99.0–99.2%, repair 98.2–99.4%, revival 93.1–98.5% and reload 85.3–91.3%. Hunter attacks resumed promptly 85.8–88.6%, bites 80.2–85.0% and wall strikes 72.7–74.6%. These are opportunities, not guaranteed completions. The audit does not show systematic priority for hunter combat over survivor work. It does not isolate every effect of cadence.

The evidence points to faster XP accelerating the experimental opening, followed by repeated exposure, loss of staffed services and increasingly expensive repairs. Hunters pay to stand and act again. An infected returnee needs a functioning chain of care. More combat and more revivals did not protect that chain. Keep the production defaults and test further changes on independent seeds, larger maps and Malton before recommending a release rule.

### Reproducing the balance study

Use PowerShell 7, Node 24 and the existing headless setup. The archived comparison includes superseded tuning screens without separate source snapshots. The current checkout implements the final four arms. The [verifier](../tools/verify_npc_strategic.mjs) without input files checks the stored daily, skill and summary tables. Supplying trial paths regenerates those three balance files with just the supplied trials. Use a separate working copy to preserve the historical screens during regeneration.

```powershell
node godot/tools/verify_npc_strategic.mjs --balance
$cases = foreach ($seed in 307,4815,23,911) { "HYBRID $seed random medium 935" }
$trials = foreach ($xp in 100,2000,3500,5000) {
    $run = & godot/tools/world_simulation_campaign.ps1 -GodotPath $engine -StrategicOnly -CollapseStudy skills -FullReleaseXP $xp -StopOnCollapse -BehaviourPolicy REVISED -Cases $cases -Workers 4
    $label = @{100='trail1';2000='trail2';3500='trail35';5000='trail5'}[$xp]
    "$label,935,$xp,$($run[0].Substring(11))"
}
node godot/tools/verify_npc_strategic.mjs --balance @trials
```

The [archive](../reports/npc-behaviour-b9-balance-summary.csv) covers 92 starts, including 24 partial observations and 68 terminal save checks. The 16 final runs all verified their saves. No human fist attack or injection of a dedicated zombie was recorded across 682,489 final human attacks and 1,602 completed returns. See [performance and regression evidence](world-simulation-baseline.md#b9-strategic-balance-follow-up).

## B10 measurements

31 December 2026. [Decisions](npc-behaviour-design.md#b10-preferences-and-local-coordination) · [Paired observations](../reports/npc-behaviour-b10-campaigns.jsonl) · [Opportunities](../reports/npc-behaviour-b10-opportunities.jsonl) · [CPU](world-simulation-baseline.md#b10-measurements) · [Regression](../reports/npc-behaviour-b10-regression.jsonl)

Replayed B9 at `1e05173` and B10 under REVISED on generated Medium 30×20 maps, seeds 4815 and 307, stationary Private, seven days, 90 human and 90 zombie NPCs per start. Each column sums two campaigns. Counts are cumulative except held safehouses, which use the day-seven census. All eight saves reloaded. The [verifier](../tools/verify_npc_behaviour_b10.mjs) checked matching opening RNG, population, elapsed actor time, AP and XP accounting over 64 observations. No changes to starting conditions or release settings.

| Measure | LEGACY B9 → B10 | HYBRID B9 → B10 |
| --- | ---: | ---: |
| Human deaths | 3 → 4 | 0 → 2 |
| Held safehouses | 84 → 85 | 73 → 84 |
| Gifts | 104 → 134 | 92 → 133 |
| Care for other human NPCs | 141 → 171 | 135 → 129 |
| Human searches | 19,119 → 20,681 | 19,453 → 19,345 |
| Generator trips | 170 → 159 | 58 → 55 |
| Fuel trips | 22 → 36 | 9 → 6 |
| Service departures | 115 → 100 | 105 → 106 |
| Empty service arrivals / arrivals | 88/94 → 77/82 | 77/85 → 71/75 |
| Human AP spent | 80,695 → 84,799 | 65,508 → 70,051 |
| Human sessions | 5,235 → 5,634 | 4,306 → 4,554 |
| Human XP | 13,653 → 13,999 | 10,099 → 10,545 |
| Human XP per AP | 0.1692 → 0.1651 | 0.1542 → 0.1505 |
| Human skills bought | 74 → 71 | 44 → 49 |

Sharing increased and both modes held more refuges. XP rose with spending, while XP efficiency declined. LEGACY losses changed from 3 to 1 on 4815 and 0 to 3 on 307. HYBRID lost one survivor per map. No week saw an injection or return. Fewer empty arrivals came with fewer total arrivals and a slightly higher empty fraction. Generator departures fell, but overall LEGACY search volume rose. These totals do not identify duplicate trips or isolate the effect of one preference.

The [focused tests](../tests/npc_preferences_test.gd) check all four levels of each preference among 256 same-occupation identities, save and ownership continuity, the RNG stream, strike counts, elective exposure, Whack n' FAK, paid gifts, dispatch expiry and invalid saves. In LEGACY, ACTIVE, NEIGHBOURHOOD and STRATEGIC two technicians left once for one visible patient and twice for two different patients. Each treatment used a real sample and injection. Distant cases recorded no detailed turns. The 210 ORIGINAL opportunity records matched B0 after removing the later kit shortage counter. All 42 ACTIVE cases matched LEGACY in the 210 REVISED trials.

**Reproduction.** Use the [Windows setup](world-simulation-baseline.md#reproduction) for each revision. Pass the following cases to [the campaign runner](../tools/world_simulation_campaign.ps1) in each checkout. Keep the two summary paths. Repeat the [opportunity commands](#controls-and-replication) on B10. Run the verifier without arguments to check the published archive or with the four files to repeat the full accounting and refresh the two behaviour reports.

```powershell
$cases = foreach ($mode in 'LEGACY','HYBRID') {
    foreach ($seed in 4815,307) { "$mode $seed random medium 7" }
}
./godot/tools/world_simulation_campaign.ps1 -GodotPath $engine -Workers 4 -BehaviourDiagnostics -BehaviourPolicy REVISED -Cases $cases
node godot/tools/verify_npc_behaviour_b10.mjs $b9 $b10 "$dir/ORIGINAL.log" "$dir/REVISED.log"
```

Short paired weeks cannot establish long-term viability or benefits to a moving player. Unobserved trips from other rooms can overlap and stale notices can delay replacement. Leave the independent holdouts, longer player intervention studies and rendered timing for later work.

## B11 measurements

31 December 2026 · [Four-way findings](npc-behaviour-comparison.md) · [Metric definitions](npc-behaviour-design.md#b11-comparison) · [Timing](world-simulation-baseline.md#b11-measurements)

Use Windows PowerShell 7 with Python 3.13 and the imported Godot 4.7.2 .NET Debug project at `7cf203d` plus these diagnostic files. From the repository root set `$engine` as in [Stage 0](world-simulation-baseline.md#reproduction). Run the timing section serially before starting concurrent diagnostics. Each call creates a separate result directory. Leave the project settings unchanged.

```powershell
$ErrorActionPreference = 'Stop'
$runner = './godot/tools/world_simulation_baseline.ps1'
$paths = foreach ($seed in 4815,23) {
    $arms = 'LEGACY ORIGINAL','HYBRID REVISED','HYBRID ORIGINAL','LEGACY REVISED'
    $cases = 'play','ui-play','sleep','ui-sleep','day'
    if ($seed -eq 23) { [array]::Reverse($arms); $cases = @('day') }
    foreach ($arm in $arms) {
        $mode,$policy = $arm.Split(' ')
        & $runner -GodotPath $engine -Populations 4000 -Seeds $seed -Cases $cases -SimulationMode $mode -BehaviourPolicy $policy |
            Where-Object { $_ -like 'Results in *' } | ForEach-Object { $_.Substring(11) }
    }
}
python -B godot/tools/run_npc_comparison.py $engine --timings @paths
python -B godot/tools/run_npc_comparison.py $engine --regression
$batch = 'b11_' + [guid]::NewGuid().ToString('N').Substring(0,10)
python -B godot/tools/run_npc_comparison.py $engine --workers 10 --batch $batch
$late = foreach ($seed in 4815,10973) {
    $arms = 'LEGACY ORIGINAL','HYBRID REVISED','HYBRID ORIGINAL','LEGACY REVISED'
    if ($seed -eq 10973) { [array]::Reverse($arms) }
    foreach ($arm in $arms) {
        $mode,$policy = $arm.Split(' ')
        & $runner -GodotPath $engine -Populations 4000 -Seeds $seed -Cases late -SimulationMode $mode -BehaviourPolicy $policy -ComparisonBatch $batch |
            Where-Object { $_ -like 'Results in *' } | ForEach-Object { $_.Substring(11) }
    }
}
Get-Content -LiteralPath $late | Set-Content -Encoding utf8 godot/reports/npc-behaviour-b11-late.jsonl
python -B godot/tools/verify_npc_comparison.py
```

The [runner](../tools/run_npc_comparison.py) uses disposable projects for tests that write fixture files. The other runs use an isolated user directory for each process. Reduce the worker count on shared machines. The [verifier](../tools/verify_npc_comparison.py) runs independently against the archived evidence and regenerates the [per-seed checkpoints](../reports/npc-behaviour-b11-checkpoints.csv) and [daily trend chart](../reports/npc-behaviour-b11-trends.svg). The [daily archive](../reports/npc-behaviour-b11-campaigns.jsonl.gz) contains the complete Godot JSONL compressed with gzip, including terminal save fingerprints. The [timing log](../reports/npc-behaviour-b11-performance.jsonl) embeds ordered microsecond intervals. Separate [ORIGINAL](../reports/npc-behaviour-b11-original.jsonl) and [REVISED](../reports/npc-behaviour-b11-revised.jsonl) controls permit comparisons to B0 and B10. Keep the [current replay](../reports/npc-behaviour-b11-replay.jsonl) distinct from the [regression and migration logs](../reports/npc-behaviour-b11-regression.jsonl).

### B11 evidence and interpretation

Final archive verification on 1 January 2027 covered 23 matched openings in four configurations, 4,016 daily observations, 92 terminal reloads, 576 selected checkpoints, 420 opportunity controls, 102 regression processes, eight continuations and 32 timing records. The [late timing log](../reports/npc-behaviour-b11-late.jsonl) links to the campaign saves by hash. The new comparison runner uses only the saved cities from its named batch for this final measurement. Reuse a batch name only for the same code and inputs.

For the two 30-day Malton openings, human XP per survivor-day rose from 3.84 to 17.15 in LEGACY and 1.49 to 9.44 in HYBRID. Seven-day survival after standing reached 183 / 195 under LEGACY / REVISED and 104 / 250 under HYBRID / REVISED. In the smaller Medium cities the aggregate day-30 advantage of each revised policy vanished by day 60. Retain the defaults. See the [comparison](npc-behaviour-comparison.md) for the movement trials, outliers and recovery evidence.

## Statistical feasibility measurements

1 January 2027 · [Study and reproduction](statistical-simulation-study.md) · [Per-campaign forecasts](../reports/npc-statistical-forecasts.csv) · [Planning targets](statistical-simulation-plan.md#proposed-decision-gates)

The 23,440 district-day forecast checks use B11 stationary Private observations with seeds 10973 and 84239 excluded from fitting. Using standing human, hunter and held-site counts improved average directional prediction over colour in each run. Unconstrained joint draws retained a 7.56% risk of impossible local stocks. In 36 [isolated trials](../reports/npc-statistical-trials.jsonl) the largest total variation distance from the target distribution was .0101. Neither experiment tests sustained balance in a new engine.

## S0 reference observations

1 January 2027 · [Work and outcome records](../reports/statistical-s0-profile.jsonl) · [Campaign observations](../reports/statistical-s0-campaigns.jsonl.gz) · [Protocol](statistical-simulation-s0-protocol.md) · [Reproduction](statistical-simulation-progress.md#reproduce-s0)

The counts below sum two matched 4,000-NPC seeds in each workload and describe strategic dispatches only. A participant can be eligible or meet an opponent more than once. Rejections count unsuccessful `_try` calls before a command executes. Executed outcomes count actual effects. A search with no item still spends AP. A trip starts at the first observed move towards a recorded goal and ends at physical arrival. Open or abandoned goals are separately right-censored. The profile records the first 12 completed examples per origin level, compartment and form. Idle counts below include standing actors who ended the window at a strategic site and had no logged AP-spending command. The B11 ledgers separately account for paid purchases and time at the AP cap.

| Window and HYBRID policy | Eligible worker observations | Contacts | Rejected attempts | Observed trip arrivals | Searches / finds | Breaches | Standing without paid command |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Opening ORIGINAL | 154,820 | 55,779 | 827 | 14,936 | 23,591 / 4,253 | 46 | 116 |
| Opening REVISED | 304,242 | 69,476 | 1,212 | 26,246 | 98,298 / 17,698 | 198 | 8 |
| Mature ORIGINAL, quiet | 12,867 | 220 | 1,065 | 1,521 | 141 / 18 | 1 | 4,772 |
| Mature REVISED, busy | 22,747 | 2,897 | 267 | 992 | 926 / 154 | 23 | 3,784 |

The mature REVISED pair had more opportunities, contacts and searches but fewer completed recorded trips. The fixed 120-minute window can end mid-trip and the mature populations have different compositions. Counts establish workload and service exposure. They cannot establish that a statistical policy would improve recovery.

### Matched player presence and movement

Standing survivor NPCs in HYBRID on the two 180-NPC Medium maps. The profiles use the same generator and ordinary release rules. The absent profile is all strategic, with an untargetable player slot outside occupancy. The moving profiles attempt a paid action each hour. Comparison uses their starting side even when future actions change it.

| Seed and observation | Policy | Absent | Stationary Private | Moving Private | Stationary Corpse | Moving Corpse |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| 10973, day 30 | ORIGINAL | 24 | 54 | 14 | 34 | 23 |
| 10973, day 30 | REVISED | 52 | 86 | 78 | 69 | 82 |
| 84239, day 7 | ORIGINAL | 59 | 67 | 60 | 75 | 58 |
| 84239, day 7 | REVISED | 85 | 90 | 87 | 90 | 90 |

For example, the day-30 ORIGINAL census on 10973 had 19 / 118 / 43 NPCs at active, neighbourhood and strategic sites with the stationary Private, 9 / 42 / 129 with the moving Private and 0 / 0 / 180 with the isolated player. Detailed planner calls were 14,098, 31,083 and zero respectively. The closing population split is a snapshot. The full record also counts commands by level and compartment at the time of execution. These profiles vary encounter and promotion exposure as well as player presence. Their differences cannot establish intervention effects.

The day-one 4,000-NPC Malton trial on 4815 retained 1,987–1,993 standing survivors across ORIGINAL profiles, with 1,993 in the absent city. All five REVISED profiles retained 1,998. The four present-player profiles had 815–2,434 detailed planner calls across the two policies. The absent profiles had zero and kept all 4,000 NPCs strategic. Every profiled city matched its own observer-free control.
