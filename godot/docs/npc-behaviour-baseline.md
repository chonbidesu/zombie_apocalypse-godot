# NPC behaviour baseline · B0

28 December 2026 · [Definitions](npc-behaviour-design.md) · [Progress](npc-behaviour-progress.md) · [Stage 10 comparison](world-simulation-comparison.md)

**HYBRID survivors earned more XP per AP spent and much less XP per day alive.** They spent 74% of their standing time idle at the AP cap and made far fewer armed contacts. A useful change must be judged against exposure, income, survival and treatment together. B0 introduces no gameplay improvement or regression.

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
