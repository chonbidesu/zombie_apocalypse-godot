# Why distant survivors fall behind

27 December 2026 · Stage 10 follow-up · [Comparison](world-simulation-comparison.md) · [Progress](world-simulation-progress.md) · [Earlier experiments](world-simulation-balance.md)

**Keep LEGACY as the default.** HYBRID loses most of its survivor progression before the first skill purchase. Distant fighters miss opportunities to use their weapons. Assistants can leave protection to take a sample and then stay in a fight they are poorly equipped to win. That combination limits the supply of builders and trained revivers. Defenses also fail before anyone learns Construction, and treatment requires both supplies and contact. Each failure needs its own test.

This investigation changed only diagnostics and documentation. The plan below is proposed. Both game modes, skill costs, AP, clocks, saves and defaults are unchanged.

## What the city replays show

Each Malton column combines seeds 4815 and 23, each with a stationary Private, 2,000 original survivors and 2,000 original zombies. XP and commands follow the NPC's form **at the start of the action**, even if the actor died later. The threshold counts track original survivors' cumulative XP earned as humans. Nobody was revived here, so there is no contribution from former zombies spending banked XP in a second human life.

### 1. Skills depend on access to productive work

**Combat accounts for 91,431 of the 97,137 missing human XP (94.1%).** HYBRID survivors made fewer attacks, and a larger share were unarmed. Both seeds show the same pattern. Attack XP fell from 61,235 to 17,240 on 4815 and from 67,663 to 20,227 on 23. Total DNA XP was slightly higher in HYBRID.

| Cumulative through day seven | LEGACY | HYBRID |
| --- | ---: | ---: |
| Human XP, all commands | 156,171 | 59,034 |
| Attack / extraction / healing / reading XP | 128,898 / 14,636 / 12,580 / 57 | 37,467 / 14,712 / 6,855 / 0 |
| Attacks / average XP per attack | 203,282 / 0.63 | 92,370 / 0.41 |
| Unarmed attacks | 42,949 (21%) | 45,149 (49%) |
| Fire axe / pistol attacks | 70,582 / 22,502 | 17,028 / 7,497 |
| Searches / reloads | 439,160 / 3,559 | 221,280 / 628 |
| People earning any XP / at least 100 XP | 3,632 / 330 | 2,304 / 49 |
| People earning their first target's price / making a purchase | 375 / 374 | 69 / 41 |
| Total human skills bought | 484 | 42 |
| People earning the full opening path to Construction / buying it | 101 / 101 | 1 / 1 |

There are two losses before the first purchase. Across the two cities 306 fewer people earned the required amount, then 28 HYBRID earners and one LEGACY earner never bought a skill as a human. Both modes converted every fully funded Construction path. **The opening priority amplifies the income gap.** All 99 standing LEGACY builders and the single HYBRID builder were Firefighters. Few HYBRID survivors had enough safe, repeated contacts to accumulate a second purchase. The attack mix is evidence of exposure and equipment differences. It does not tell us how often each missed shot or absent clip cost a purchase.

The [priority list](../scripts/npc_utility/progression.gd) selects Lab Experience first for starting assistants, pistol skills for Privates and Police Officers, then Free Running and Construction for the general human path. Construction itself has no Free Running prerequisite. A Firefighter normally needs 200 cumulative XP to get both. A Scout starts with Free Running and needs 100. An assistant needs 75 for Lab Experience. [Prices and legal purchases](../scripts/simulation.gd) are shared.

The [individual planner](../scripts/npc_utility/planner.gd) can ready a weapon indoors and send a rested, armed survivor after an isolated nearby hostile. The [collective routine](../scripts/collective_actions.gd) chooses a combat target in the same compartment, equips in contact, then tries attacking, reloading or punching. In safety it prioritizes maintenance, trips and recovery. It has no equivalent general lone-target outing or quiet reload. At low AP, under siege or badly outnumbered it can retreat. While a threat remains it can keep fighting before trying to train. These decisions apply at both distant levels.

**Timing magnifies the difference.** In Malton, 89,167 of 92,370 HYBRID survivor attacks occurred at strategic level. [Strategic assessments](../scripts/strategic.gd) normally come every 120 minutes per suburb. Ordinary follow-ups fit inside the first 15 minutes, typically every three minutes or every minute during mutual attacks. A move alone requests no continuation at the destination. Events and other work can wake a site sooner. A shorter interval helps an existing task, but cannot choose a missing one.

### 2. Barricades fail at two distinct points

On **day one**, neither mode had bought Construction. LEGACY made 50,387 searches and HYBRID made 23,862. No one started with a pipe. The entire difference in defended sites can be counted directly.

| Cumulative through | Pipe starts | Builder starts | Losses | Sites still barricaded |
| --- | ---: | ---: | ---: | ---: |
| LEGACY day 1 | 204 | 0 | 16 | 188 |
| HYBRID day 1 | 118 | 0 | 47 | 71 |
| LEGACY day 7 | 1,330 | 217 | 403 | 1,144 |
| HYBRID day 7 | 566 | 4 | 559 | 11 |

The day-one gap is already 117 sites, from 86 fewer pipe starts and 31 more losses. By day seven LEGACY had 3,323 successful builder actions. HYBRID lost more walls despite facing fewer break attempts (4,431 versus 6,950).

A pipe can start a defense at strength one. It is consumed on success. Reinforcement needs Construction. Building and searching themselves earned no XP. HYBRID made 198 successful Construction actions, all from a single builder on seed 4815. Only four started a new wall. Rebuilding the same few positions can generate many actions without increasing coverage. All 11 remaining HYBRID barricades were strength one. The [shelter target](../scripts/npc_utility/planner.gd) and [entry maintenance](../scripts/shelter_work.gd) still matter once builders exist.

“Starts” count changes from zero to positive strength, and “losses” count breaks back to zero. A site can appear repeatedly. The difference matches the number of barricaded sites at each census. These observations establish fewer starts and poor persistence. They do not isolate the relative effects of site choice, staffing, repeated attacks and reinforcement timing.

### 3. Medical service breaks before injection

| Malton through day seven | LEGACY | HYBRID |
| --- | ---: | ---: |
| Original assistants / still standing as humans | 560 / 469 | 560 / 200 |
| Assistants earning at least 75 XP / buying Lab Experience | 32 / 32 | 31 / 15 |
| Trained staff still standing / carrying a syringe | 32 / 3 | 6 / 0 |
| Trained worker searches / those on lab blocks | 368 / 34 | 96 / 0 |
| Trained staff within one block of a lab | 8 | 0 |
| Seekers / on marked blocks | 452 / 427 | 1,120 / 970 |

The two modes produced nearly equal numbers of assistants who could afford training. In HYBRID **15 of the 31 died without buying it, nine died after buying it, one was alive and untrained, and six were alive and trained**. We can reconstruct that split because there were no revivals, assistants target Lab Experience first, and the final saves show just one standing untrained assistant with at least 75 XP. The aggregate counters cannot tell how much safe time each worker had between reaching the threshold and death.

Assistants were 14% of starters but accounted for 360 of HYBRID's 1,148 human losses (31%). Two of the six surviving technicians remembered a clinic. All six still had extractors and remembered markers. **Neither mode delivered an injection in week one.** No technician shared a compartment with a seeker at either mode's final census.

Three separate obstacles explain why a queue can grow even when seekers find a marker.

* **Getting experience safely.** The detailed planner can seek a visible sample nearby. Distant assistants can leave for an untagged zombie on the same block with at most one available attacker outside. After sampling, the ordinary threat branch can hold an unarmed worker in combat. The live trials below demonstrate this exposure. City totals cannot assign individual deaths to that decision.
* **Finding and keeping supplies.** A trained individual has a direct lab search choice. Distant workers rely on general supply logic. Starting a trip requires quiet conditions, at least 13 AP, available carrying capacity, the trip deadline and a viable known source. The initial deadline is minute 500 plus three times the actor ID, against a start at 480. For ID 2,000 that is over four simulated days unless changed. Both modes use this deadline for general trips. It cannot by itself explain the weekly gap. [Supply trips](../scripts/npc_utility/supplies.gd) can discard an extractor to make room because [item retention](../scripts/simulation.gd) protects a trained user's syringe but omits the scanner. That risk matters earlier in training even though all six remaining trained workers had one.
* **Meeting the patient.** Seekers can travel to a remembered marker. The planner's `service_target` with local awareness needs Lab Experience, a syringe, at least 12 AP and a visible candidate within one block. [Event recruitment](../scripts/world_event_plans.gd) uses the same test for marker service. A remembered destination alone does not initiate this service trip. Identity must still be confirmed by the normal DNA rules. The same restriction affects LEGACY. On HYBRID day seven, 970 of 1,120 seekers were on marked blocks. Sending more seekers there would leave the staffing and supply problems in place.

**Custom-map check.** Two 30×20 Medium maps, seeds 4815 and 307, started with 90 humans each. At day 60 LEGACY had bought 12 Lab Experience skills, performed 35 lab searches by trained workers and returned six patients to standing. HYBRID recorded zero for all three. Only one HYBRID assistant earned the first skill's price as a human. HYBRID had five human skill purchases against 80, yet retained 14 versus eight standing humans on 4815 and 48 versus 22 on 307. There were no markers in these four endpoint saves. The [full six pairs](world-simulation-comparison.md#custom-maps-through-day-60) recorded eight injections in LEGACY and none in HYBRID. Population alone misses the service failure.

## Controlled tests

The [fixture](../tests/survivor_opportunities.gd) ran 14 cases × three seeds × five schedules for six simulated hours each. LEGACY and fully active HYBRID matched on every recorded outcome, including time to first command. The last column varies only the strategic interval setting. Random draws can differ between schedules. Counts below sum three trials per cell unless a time or range is shown.

| Matched opportunity | LEGACY or active HYBRID | Neighbourhood | Strategic 120 min | Strategic 60 min |
| --- | ---: | ---: | ---: | ---: |
| Firefighter and stationary hostile in same room, attacks / XP | 117 / 180 | 117 / 180 | 33 / 57 | 74 / 129 |
| Same enemy outside closed door, attacks / XP | 117 / 180 | 0 / 0 | 0 / 0 | 0 / 0 |
| Quiet room, empty pistol and spare clip, reloads | 3 | 0 | 0 | 0 |
| Pipe only, final strength per shelter | 1 | 1 | 1 | 1 |
| Firefighter given 200 XP, purchases / total final strength | 6 / 30 | 6 / 30 | 6 / 27 | 6 / 30 |
| Trained builder, total final strength | 30 | 30 | 30 | 30 |
| Untrained assistant, visible adjacent sample, extractions | 3 | 0 | 0 | 0 |
| Trained inside lab, trip deferred, searches / workers stocked | 40 / 3 | 0 / 0 | 0 / 0 | 0 / 0 |
| Same worker, trip due, searches / workers stocked | 40 / 3 | 10 / 3 | 20 / 2 | 37 / 2 |
| Supplied, same compartment, minutes to injection | 7.6–9.5 | 18 | 123 | 63 |
| Supplied, adjacent marker, minutes to injection | 13.8–14.7 | 33 | 243 | 123 |
| Supplied, remembered marker three blocks away, injections | 0 | 0 | 0 | 0 |

The stationary targets could neither move nor attack during the test. Each close or adjacent patient received exactly one injection in every run. These are access and latency controls. They say little about survival under fire. The funded Firefighter and supplied assistant exist only in the fixture.

**Live threat control.** An unarmed assistant started inside a strength-10 lab with a lone attacking zombie outside. With an untagged target, all three strategic workers left, sampled and made 19–25 attacks each. They ended at 22–24 HP, two still outside. With a current sample they stayed inside at 50 HP. LEGACY and active HYBRID took two samples in three untagged cases, made no attacks and finished inside at 48–50 HP. The detailed planner treats a lone exposed survivor with poor expected damage as an emergency. The collective danger check allows a healthy one-on-one fight. No worker died in these six-hour trials.

## Proposed sequence before any default change

Run each change against unchanged HYBRID with LEGACY as a reference. Keep the current radii, 120-minute interval, fresh starts and difficulty presets fixed except when testing cadence itself. Separate each experiment before combining successful changes. The following are proposed decision criteria, not new game rules.

| Order | Change to test | Evidence needed to advance |
| --- | --- | --- |
| 1. Protect the worker | Share the exposed, poorly armed retreat check with collective work. Check the return entrance, route and AP before leaving, then reassess immediately after a sample or reload. Allow the next legal safe training opportunity after contact. | In the live case, a safe sample and withdrawal or a justified refusal. No prolonged unarmed duel with a usable exit. Log funded actors' time to purchase, death or interruption. Reduce assistant losses without shutting down sampling. |
| 2. Restore readiness and supply | Try quiet equip and reload, then direct legal searches in the current lab. Separately test retaining a usable extractor, choosing a known source and budgeting the trip home. Measure abandoned work, including delays from initial trip deadlines, inventory limits and full recovery. | A spare clip works before contact. A worker in a safe lab can search even with a future travel deadline. Verify stock, AP costs, consumption, access and safe returns. Compare ammo use, repeat stockouts, usable scanners and pipe finds by job. |
| 3. Restore safe XP opportunities | Test nearby sampling and armed lone-target responses separately. Require local evidence, suitable weapons, adequate AP and HP, an exit and a retreat rule. Test a bounded arrival or disengagement follow-up before changing global frequency. | Improve combat XP per attack and per living survivor-day, first purchases, Construction budgets and surviving builders on paired seeds. Reject gains paid for by extra deaths, stalled recovery or a growing queue. Track firearm, axe, unarmed, healing and sample XP separately. |
| 4. Keep shelters usable | With actual builders available, test reinforcement timing under siege, entry maintenance and repair. Distinguish pipe replacements, first starts, new sites, repeat breaks and time above strength one. Keep Free Running, normal AP and legal entry limits. | Show more sustained accessible shelters and working resource sites across seeds. Check overbarricaded routes, response to breaches and player arrival. Zombies must still be able to concentrate, breach and ruin sites. |
| 5. Complete medical service | Test cautious visits by equipped workers to remembered markers with a return budget and retry delay. Require a fresh local assessment. Include unmarked maps, stale samples, Brain Rot, powered labs, no staff, blocked return and interrupted trips. | With identical memory, unseen empty and occupied markers must yield identical initial choices. Only legal patients receive one injection. Count subsequent stands, both parties' survival, restocking, repeat deaths and unresolved wait times. Require shorter waits and more durable returns in naturally staffed cities. |
| 6. Recheck the default | Repeat the [Stage 10 matrix](world-simulation-comparison.md#reproduction) and isolated performance runs. Extend Malton through days 30 and 60 where feasible. Add independent seeds, stationary and moving players, quiet and contested regions, repeated transitions and late sieges. | Review trajectories by seed and preset. Require a reproducible narrowing of progression, sustained defense and service gaps without systematic collapse or a permanent lock for either side. Keep the CPU advantage and resolve wake stalls. All regression, conservation, replay, information-boundary and save checks must pass. |

**Stop conditions.** Any duplication, hidden information used in decisions, repeated reward, invalid action, save divergence in an unchanged replay or loss of player-facing fidelity blocks promotion. Compare distributions across seeds and count people still waiting at the end. A zero-revival LEGACY week is insufficient as a medical target. Include positive controls and evidence of repeated service in longer runs. The [historical save and wake issues](world-simulation-comparison.md) remain separate default blockers. Keep the original implementation available throughout.

**Why this order.** In [earlier ten-day experiments](experienced-city-balance.md), isolated pursuit more than doubled combat XP but added 297 human deaths. Extractor retention plus marker trips under a stocked opening raised injections from 97 to 271 while adding 225 deaths and 56 waiting seekers. Those experiments predate this replay and use different conditions. [Opening grants and priority changes](starting-xp-balance.md) can obscure the missing work. Leave XP awards, prerequisites, starting equipment, NPC creation and skill prices alone while testing these causes.

## Evidence and reproduction

Use the imported Godot 4.7.2 .NET Debug project, PowerShell 7 and Node 24. The [campaign observer](../tests/survivor_diagnostic.gd) runs the normal checks in the [campaign harness](../tests/world_simulation_campaign.gd). [Selected counters](../reports/world-simulation-stage-10-survivors.jsonl) join to the [original daily results](../reports/world-simulation-stage-10-campaigns.jsonl) by mode, map, preset, seed and day. Counts accumulate from launch except standing inventory and the final staff census. Missing counter keys mean zero. The three entries in `by_level` are active, neighbourhood and strategic. LEGACY uses the first slot. The [controlled results](../reports/world-simulation-stage-10-opportunities.jsonl) report commands by the worker, elapsed game minutes and final state.

From the repository root, set `$engine` as in [Stage 0](world-simulation-baseline.md#reproduction). Use a separate output directory per worker. No timing comparisons should be made from parallel diagnostic runs.

```powershell
$runner = './godot/tools/world_simulation_campaign.ps1'
$malton = foreach ($mode in 'LEGACY','HYBRID') {
    foreach ($seed in 4815,23) { "$mode $seed malton 4000 7" }
}
$medium = foreach ($mode in 'LEGACY','HYBRID') {
    foreach ($seed in 4815,307) { "$mode $seed random medium 60" }
}
$m = & $runner -GodotPath $engine -SurvivorDiagnostics -Cases $malton
$c = & $runner -GodotPath $engine -SurvivorDiagnostics -Cases $medium
$paths = (@($m) + @($c) | Where-Object { $_ -like 'Results in *' }) -replace '^Results in ', ''
$dir = (New-Item -ItemType Directory -Force godot/.runtime/opportunities).FullName
$console = $engine.Replace('.exe','_console.exe')
& $console --headless --path godot --audio-driver Dummy --log-file "$dir/log.txt" --script res://tests/survivor_opportunities.gd
if ($LASTEXITCODE -or (Select-String -Path "$dir/log.txt" -Pattern 'SCRIPT ERROR|^ERROR:')) { throw 'Trial failed' }
node godot/tools/verify_survivor_diagnostic.mjs $paths[0] $paths[1] "$dir/log.txt"
```

The [verifier](../tools/verify_survivor_diagnostic.mjs) compares all 276 daily observations against the original matrix, including the opening and all eight final save hashes. It checks per-level command and XP totals, wall accounting and active controls before writing the two reports. These are repeat measurements on the same seeds. The controlled cases establish which decisions occur given an opportunity. They cannot quantify each decision's independent contribution to citywide losses. Only paired changes can establish that.
