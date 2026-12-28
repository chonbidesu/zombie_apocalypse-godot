# World simulation balance work still open

27 December 2026 · Stage 7 handoff · [Progress](world-simulation-progress.md) · [Design](world-simulation-design.md) · [Measurements](world-simulation-baseline.md#stage-7-measurements)

**Stage 10 update.** Start with the [current diagnosis and staged plan](world-simulation-survivors.md). It adds matched city replays and task controls, including the risk of fighting after a DNA sample. The original evidence and experiment checklist below remain useful. None of the proposed gameplay changes has been adopted.

**Goal.** In an ordinary city, either side should be able to gain ground, hold it and lose it again. A survivor far from the player should be able to find and use a weapon, earn and spend XP, maintain a shelter or complete a revival. Zombies should be able to gather, breach, occupy and ruin a defended area, then disperse when leads disappear. These opportunities must exist even if the player never visits the suburb.

**Status.** Stage 7 implements local actions and condition reporting. The work below is proposed for later overhaul stages or post-overhaul tuning. LEGACY remains the default and the detailed comparison. All experimental openings and behaviour changes remain in headless trials. No balance policy should set population ratios, impose colours, create supplies or residents, or guarantee recovery. A stubborn stronghold, lasting ruin or failed rescue is a valid outcome.

## Evidence that should guide the next changes

The [starting XP study](starting-xp-balance.md) and [staggered experience study](experienced-city-balance.md) compare the same three seeds, with 2,000 starting survivors and 2,000 starting zombies per city. Figures below combine three cities per condition over ten days unless stated otherwise. Overlapping controls replicate the earlier runs. They are not additional independent seeds.

| Finding | Consequence for tuning |
| --- | --- |
| Only 24 HYBRID survivors earned at least 100 XP, versus 763 in LEGACY. All three HYBRID Construction buyers were still standing. Combat accounted for 85% of the XP difference. | Measure opportunities, equipment and earnings before changing prices. Buying Construction first left only one of nine standing builders with Free Running. |
| Fresh HYBRID recorded 92,367 attacks and 596 reloads versus 402,181 and 7,673 in LEGACY. Unarmed attacks accounted for 47% versus 17%. | Trace the whole trip from observing a source to returning with a usable weapon. Counts alone cannot tell whether stock, route selection, readiness or combat exposure failed. |
| Strategic pursuit raised attack XP from 36,153 to 74,995 while human deaths rose by 297. Whack and FAK consumed 198 kits for 990 XP in fresh cities and yielded no additional standing builders. | Test safer contact and withdrawal. Keep healing zombies experimental and measure care displaced by kit use. |
| In the stocked specialist control, all 401 stocked technicians remembered a marker, 54 had one nearby and only 182 retained an extractor. Just 1.4% of stocked service checks saw a waiting seeker. | Preserve essential equipment and test how workers travel to known markers. A remembered location conveys no live patient information. |
| Keeping extractors cut the queue from 1,405 to 1,381. Combining retention and marker visits raised injections from 97 to 271 but added 225 deaths and left 1,461 waiting. | Measure patient recovery and worker safety together. An injection, a return to standing and a safe return to work are three separate outcomes. |
| With zero, three or eight additional purchases split 50/25/25 on both sides, HYBRID ended with 8,217 ruined building blocks out of 16,407. Training just the same humans left zero ruins. Both experienced zombie groups bought Ransack. | Keep both extremes as stress cases. Isolate zombie mobility, coordinated attacks, damage and survivor recovery before choosing a starting distribution. |

## During later overhaul stages

Work through these in dependency order when the relevant scheduler or behaviour work is in scope. Each item includes a way to demonstrate the result without moving the player into range.

### 1. Trace strategic work from decision to outcome

The [strategic scheduler](../scripts/strategic.gd) normally assesses a suburb every 120 game minutes. Follow-ups are confined to a 15-minute window and a walk alone schedules no new round. A traveller can lose a target, miss an extraction window or be exposed for most of a period. The existing city trials mix levels, so their totals cannot isolate this timing effect.

* Add headless counters by level and original cohort for eligible turns, selected goals, rejections, AP spent, time to next opportunity, abandoned trips and completed returns. Record the level at each action and whether promotion occurred. Distinguish missing information, missing equipment, inadequate AP, cooldown, blocked routes, stale leads and unavailable staff.
* Replay matched encounters entirely in STRATEGIC, entirely in NEIGHBOURHOOD and under detailed utility AI. Assert that distant cases stayed distant. Then repeat with a boundary crossing, interruption, save and reload between actions.
* Test a bounded continuation for an actual trip or contact against the existing cadence. Recheck location, observations, costs, danger and the intended next step on every dispatch. Cancel stale work on death, a changed route or promotion. Avoid a citywide planner sweep. Verify that neither side gets duplicate turns or loses a due response.

### 2. Make weapon and supply trips useful

Use [supply planning](../scripts/npc_utility/supplies.gd), [collective work](../scripts/collective_actions.gd) and the existing [action resolver](../scripts/simulation.gd). Test whether survivors can remember a credible source, travel there, enter, search, manage encumbrance, retain compatible ammunition, equip or reload, and return through a usable entrance. Keep toolboxes, medical equipment and fuel in the same inventory trade-offs.

* Start a distant unarmed NPC near a known source. Test melee and firearm paths, unavailable ammo, failed searches, darkness, a blocked return, a lost entrance and a threatened home. Verify actual inventory transfers, search rolls, AP and elapsed travel. A failed trip should leave an intelligible reason and permit a later retry or retreat.
* Report time to first usable weapon, armed survivor-days, trips completed per attempt, shots per reload, unarmed share, damage per AP and losses away from shelter. Distinguish carrying a gun from being able to fire it.

### 3. Balance contact, progression and shelter work

* Compare limited outings against defensive contact. Consider strength and number of visible threats, weapon readiness, injury, available help and AP needed to reach cover. Include low-risk medical XP from legal sampling and healing. Record XP by source and occupation, first purchase times, survival to each purchase and losses after training.
* In the same distant scenarios, measure zombie target acquisition, convergence, AP spent pounding, breach time, defenders lost, occupation, ransacking, ruin and time to disperse after contact ends. Test quiet streets, stale signals, active resistance and renewed pressure. Keep targeting within perception and separate hostile zombies from seekers.
* Pair each siege with a recovery attempt using [shelter work](../scripts/shelter_work.gd). Check VSB access for non-runners, occupied linked refuges, hospital and lab functionality, repairs at the current ruin age, subsequent occupancy and repeat breaches. Count successes and failures. A repaired but empty hospital is weak evidence of recovery.

### 4. Complete the revival cycle

* Start with the small extractor retention experiment. Then test syringe resupply, visiting a remembered marker, checking the correct compartment, sampling, injection, standing and returning to shelter. Use the [existing medical decisions](../scripts/npc_utility/planner.gd). Preserve stale DNA, sample limits, Brain Rot, the powered lab exception, inventory, AP and stand costs. Never use hidden revive intent to select a patient.
* Run an unseen occupied marker and an unseen empty marker with identical worker knowledge. The initial travel choice should match. Also test an unsafe marker, a syringe shortage, a blocked exit, eligibility expiring between assessments and an interrupted return. A worker should be able to abort and retry without teleporting or spending the same syringe twice.
* Track new seekers, injections, patients standing again, time until revived, unresolved cases, repeat deaths, stockouts and technician returns. Include people still waiting at the end. Report downed and revivifying actors separately. The existing `lost_3d` measures time undead since the last human death, including downed time. It cannot measure uninterrupted time at a marker.

## Before changing defaults or after the overhaul

1. Reproduce the [fresh and XP controls](world-simulation-baseline.md#stage-7-starting-xp-study) and [mixed and medical controls](world-simulation-baseline.md#staggered-experience-study) on seeds 23, 307 and 4815. Change one factor at a time. Separate training both sides from changing only one side. Keep earned XP distinct from opening grants and historical purchases.
2. Extend to independent seeds and longer campaigns. Suggested checkpoints are days 1, 5, 10, 30 and 60. Include Original Malton, random maps, ordinary and extreme presets, quiet and contested starts, and stationary and travelling players. Preserve the intended differences between difficulty settings. Compare per-seed trajectories and ranges.
3. Look for persistent one-sided drift after the opening. Compare standing populations, hostile pressure, deaths, returns to life, usable shelters, service uptime, ruin debt and the duration of both territorial gains and losses. Check whether remote suburbs systematically stall, or change direction only on player approach. A roughly even population can still hide a growing queue or an unrecoverable map.
4. Recommend a default only when the evidence supports both sides across campaigns, including failed attacks and failed reclamations. Investigate a higher activity count accompanied by worse survival, longer waits, or permanent control by one side. Keep seeded replay, population accounting, save continuation and single-writer ordering intact. Repeat the [CPU and pacing benchmarks](world-simulation-baseline.md#reproduction) separately from instrumentation.

Record each experiment, comparison, remaining uncertainty and decision in the [progress log](world-simulation-progress.md). Keep omniscient diagnostics out of the player interface and NPC decision inputs.
