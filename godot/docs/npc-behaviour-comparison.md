# B11 · NPC behaviour and simulation mode

Measured 31 December 2026 · Verified 1 January 2027 · [Timing and frames](world-simulation-baseline.md#b11-measurements) · [Per-seed checkpoints](../reports/npc-behaviour-b11-checkpoints.csv) · [Daily records](../reports/npc-behaviour-b11-campaigns.jsonl.gz) · [Reproduction](npc-behaviour-baseline.md#b11-measurements)

**Keep LEGACY with ORIGINAL as the default.** REVISED made survivors more productive in both modes and kept them alive longer in the opening. By day 60 on Hard, LEGACY with REVISED had just one standing human NPC across four cities. On those same maps HYBRID with REVISED fell from 119 on day 30 to 38 on day 60. The extra time for a player to intervene is promising. These reversals and the processing cost of established cities argue against changing the default.

| Configuration | Mean opening CPU per day | Mean CPU for two game hours after day 30 | Assessment |
| --- | ---: | ---: | --- |
| LEGACY / ORIGINAL | 31.99 s | 3.78 s | Keep as the reproducible reference. Progression and revival remain weak. |
| HYBRID / ORIGINAL | 7.93 s | 0.80 s | Lowest CPU, but little training and no Malton injections. |
| LEGACY / REVISED | 41.26 s | 7.34 s | Best 30-day Malton recovery. High late cost and severe losses on the smaller Hard maps. |
| HYBRID / REVISED | 25.66 s | 2.21 s | Preferred experimental combination for further testing. Lower opening CPU than the default, with better progression but fragile late service. |

Each mean uses two sequential observations. Opening seeds are 4815 and 23. The late samples use 4815 and 10973 with naturally different populations. In [rendered play and sleep](world-simulation-baseline.md#play-and-sleep-on-4815), four full sleeps took 46.95–47.80 seconds. All four worst frames occurred at wake, peaking at 77 ms this time. Earlier samples exceeded 100 ms. Keep the deadline clock, 32× sleep, 8× rest and optional 64× acceleration. Leave the HYBRID radii at 3/5/10 blocks and intervals at 15/120 minutes. No cadence, supply, Whack n' FAK or population setting changed. B11 did not optimize these settings.

## What was compared

Each opening uses the same map, seed, difficulty, clock and player profile in all four configurations. LO and HO denote LEGACY and HYBRID with ORIGINAL decisions. LR and HR denote LEGACY and HYBRID with the complete REVISED policy at B10. Read LO against LR and HO against HR for behaviour. Read LO against HO and LR against HR for simulation mode. Once choices diverge, subsequent draws can differ. No change was tuned against the holdouts.

| Opening | Development seeds | Previously reserved seeds | Days per configuration |
| --- | --- | --- | --- |
| Original Malton, 4,000 NPCs, stationary Private | 4815, 23 | 10973, 84239 | 30 for 4815 and 10973, 7 for 23 and 84239 |
| Original Malton, 4,000 NPCs, travelling Corpse | — | 84239 | 7 |
| Random 30×20, Easy, Medium and Hard, stationary Private | 307, 4815 | 10973, 84239 | 60 |
| Same Medium generator, travelling Private, stationary and travelling Corpse | — | 10973, 84239 | 30 |

Day zero is 08:00. Observe every 24 game hours, retaining the opening and days 1, 3, 7, 14, 30 and 60 where reached in the CSV. Natural dormancy is included in the starting zombie count. Original Malton begins with 2,000 of each side. The one-mall, six-suburb maps start with 43 / 54, 90 / 90 and 32 / 144 respectively. Players remain present and vulnerable. Travellers attempt one paid move or stand per hour. Side labels describe their start. No forced stand, rescue, supply grant, replacement, special release rule or population target. These tests measure exposure to player presence and movement. They do not measure a skilled player's defensive or medical contribution.

![Daily standing human NPCs as a percentage of the opening count for two Malton cities and four cities per random preset](../reports/npc-behaviour-b11-trends.svg)

## First week in Malton

These are **sums across four stationary cities per arm**, starting with 8,000 survivors. XP follows form at action time. Spending and XP per survivor-day use integrated standing human time. Builders hold Construction and are standing. Deaths and returns count NPC episodes.

| Arm | Humans | Human deaths | Stood after revival | Builders | Human XP | Zombie XP | Human AP/day | Human XP/day |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| LO | 6,999 | 1,001 | 0 | 191 | 316,417 | 208,573 | 47.16 | 5.96 |
| HO | 5,731 | 2,269 | 0 | 2 | 118,966 | 239,549 | 15.97 | 2.39 |
| LR | 7,951 | 75 | 26 | 929 | 640,844 | 193,726 | 66.35 | 11.49 |
| HR | 7,953 | 52 | 5 | 625 | 407,943 | 263,269 | 49.91 | 7.30 |

The direction repeated on each holdout. For 10973 / 84239, LO retained 1,749 / 1,727 humans and LR 1,980 / 1,990. HO retained 1,433 / 1,446 and HR 1,987 / 1,989. The corresponding paired holdout builder totals were 92 → 481 in LEGACY and 1 → 325 in HYBRID. The same change raised zombie XP in HYBRID and lowered it in LEGACY. In HYBRID, XP per human command actually fell from 0.148 to 0.145. More actions per day explain the increase in income there.

Early construction was costly to maintain. Across all four cities LR lost 10,697 of 12,593 starts, leaving 1,896 sites defended despite 87,892 reinforcements. LO retained 2,207 sites from only 3,070 starts. HR retained 1,022 of 6,024 against 25 of 1,127 in HO. Repeated starts and successful repairs can conceal frequent breaches.

## What lasted in Malton

The remaining Malton tables use **the same two cities per arm at every checkpoint**, 4815 and holdout 10973. Each arm begins with 4,000 survivors and 4,000 undead across 200 suburbs. The day-seven totals here cover half the cities in the first-week table.

| Arm | Humans D1 | D3 | D7 | D14 | D30 | D30 by seed | D30 standing zombies (seekers) | Dormant / down / revivifying |
| --- | ---: | ---: | ---: | ---: | ---: | --- | ---: | ---: |
| LO | 3,989 | 3,858 | 3,515 | 2,851 | 1,740 | 866 / 874 | 6,227 (2,243) | 4 / 29 / 0 |
| HO | 3,991 | 3,695 | 2,871 | 1,810 | 1,140 | 578 / 562 | 6,858 (2,860) | 0 / 2 / 0 |
| LR | 3,997 | 3,979 | 3,970 | 3,971 | 3,949 | 1,966 / 1,983 | 3,779 (49) | 2 / 270 / 0 |
| HR | 3,998 | 3,992 | 3,976 | 3,834 | 1,834 | 911 / 923 | 6,073 (2,147) | 0 / 93 / 0 |

**Revised decisions sustained recovery in LEGACY through day 30.** In days 15–30 LR recorded 285 human deaths and 263 returns. HR recorded 2,312 and 312. HR ended only 94 humans ahead of LO despite 983 more at day 14. Its human XP per survivor-day rose from 7.59 during days 8–14 to 11.86 during days 15–30. The problem persisted even as earnings per surviving day improved. LR rose from 16.61 to 19.92, LO fell from 4.40 to 1.97 and HO fell from 1.29 to 0.66. The calendar intervals, cumulative rates and survivor composition differ.

### AP and training through day 30

Values use standing human time. Lost AP is the refill rejected at the cap. Idle time excludes the ordinary action cooldown. Banked AP can still be used. Repeated searches, travel and unsuccessful strikes can be rational attempts, so the rejected refill is the directly observable loss. The [CSV](../reports/npc-behaviour-b11-checkpoints.csv) separates spending by purpose, readiness and opportunity. AP follows the same identity through changes of side.

| Arm | Human AP spent | Refill lost (% offered) | Idle at cap | AP / survivor-day | Hunter AP spent / lost |
| --- | ---: | ---: | ---: | ---: | ---: |
| LO | 3,857,253 | 2,220,773 (37.0%) | 55.4% | 45.64 | 5,033,488 / 0 |
| HO | 661,080 | 2,529,574 (80.2%) | 82.6% | 10.49 | 5,038,370 / 40,762 |
| LR | 7,470,606 | 1,893,916 (20.3%) | 29.9% | 62.76 | 4,848,850 / 0 |
| HR | 4,327,890 | 2,514,939 (37.0%) | 42.5% | 42.62 | 4,914,513 / 31,503 |

XP and purchases are paired **human / zombie**. XP per action counts executed commands, including zero-cost commands. Purchases are tracked separately. First purchase times are means among buyers measured from opening. Human first purchases follow starting survivors. Zombie first purchases follow any buyer of a zombie skill. A faster mean among a small minority can hide many people who never bought anything.

| Arm | XP earned | XP/action | XP/survivor-day | Purchases | First buyers | Mean first day |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| LO | 324,540 / 278,573 | .083 / .101 | 3.84 | 1,741 / 888 | 1,073 / 708 | 9.85 / 16.18 |
| HO | 94,235 / 233,641 | .139 / .080 | 1.49 | 97 / 567 | 80 / 533 | 10.61 / 13.34 |
| LR | 2,041,982 / 542,956 | .270 / .132 | 17.15 | 20,192 / 3,519 | 3,890 / 3,069 | 9.60 / 21.24 |
| HR | 958,177 / 580,097 | .219 / .162 | 9.44 | 8,856 / 3,883 | 3,236 / 3,069 | 12.64 / 19.03 |

### Combat, healing and supplies

Opportunities are repeated pre-decision or pre-round observations. A different worker can act first. Contact means a hostile in the same compartment. Heal opportunities use the shared first-aid check. Whack n' FAK columns show deliberate strikes / wounds / follow-up kits. Ordinary healing includes self-care and zombie care. These comparisons leave the Whack n' FAK switch enabled and cannot isolate the value of the technique.

| Arm | Armed / unready contacts | Hunter contacts | Human strikes / hits | Legal heal opportunities / heals | Whack n' FAK |
| --- | ---: | ---: | ---: | ---: | ---: |
| LO | 783,664 / 112,245 | 362,397 | 435,600 / 73,543 | 70,313 / 16,775 | 0 / 0 / 0 |
| HO | 152,353 / 101,431 | 384,135 | 157,053 / 23,151 | 9,185 / 8,594 | 0 / 0 / 0 |
| LR | 2,974,116 / 23,030 | 542,795 | 2,130,507 / 487,215 | 424,276 / 56,746 | 17,443 / 1,927 / 1,745 |
| HR | 1,634,558 / 16,856 | 899,329 | 1,172,565 / 206,976 | 115,449 / 57,972 | 3,121 / 323 / 270 |

| Arm | Ready survivors | Weapons | Loaded rounds / clips / shells | Kits | Other-survivor heals | Need without a kit / need |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| LO | 1,729 | 30,384 | 1,280 / 729 / 405 | 414 | 7,697 | 6,564,687 / 6,635,000 |
| HO | 735 | 10,109 | 2,020 / 572 / 301 | 823 | 2,211 | 755,402 / 764,587 |
| LR | 3,909 | 46,033 | 2,201 / 536 / 727 | 7,943 | 19,730 | 1,319,398 / 1,743,674 |
| HR | 1,810 | 22,563 | 1,246 / 411 / 540 | 2,181 | 23,958 | 3,015,598 / 3,131,047 |

Ready requires an equipped damaging weapon with ammunition where necessary. The other inventory columns count items held by standing survivors, including unequipped weapons. Stock can be concentrated away from need. HR combined high weapon readiness with kit shortages on 96% of observed needs. The same untreated injury can generate many observations.

### Defence and revival

| Arm | Builders | Starts (pipe) | Reinforcements | Losses | Walls left | Held safehouses | Ruins |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| LO | 279 | 3,934 (1,699) | 38,474 | 971 | 2,963 | 860 | 3,450 |
| HO | 4 | 840 (658) | 4,135 | 836 | 4 | 836 | 893 |
| LR | 2,615 | 35,414 (5,472) | 499,837 | 30,032 | 5,382 | 1,642 | 202 |
| HR | 716 | 15,561 (3,078) | 203,916 | 14,283 | 1,278 | 611 | 5,193 |

The early LR wall deficit reversed. HR made many more reinforcements than HO yet finished with fewer held safehouses and more ruins. Starts count zero-to-positive spells and losses count breaks back to zero. Held safehouses require an occupant and usable shelter. A closed door alone can qualify. An empty wall cannot.

| Arm | Starting assistants retaining extractor / 546 | Standing assistants | Technicians | Syringes held / by technicians | Technician marker visits | Eligible / at marker | Doses used = injections |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| LO | 175 | 204 | 104 | 36 / 36 | 247 | 2,243 / 2,142 | 62 |
| HO | 433 | 54 | 1 | 0 / 0 | 0 | 2,860 / 2,692 | 0 |
| LR | 546 | 532 | 2,007 | 7,368 / 7,118 | 12,561 | 49 / 34 | 330 |
| HR | 546 | 267 | 429 | 1,523 / 1,441 | 1,598 | 2,147 / 1,898 | 373 |

Extractor retention counts starting assistants in any form. Technician visits count physical arrivals, including repeat visits. Among deliberate service arrivals 1,432 / 1,662 in LR and 383 / 474 in HR found no standing zombie. At the final census **zero** eligible patients in any arm were immediately injectable by a present NPC under the full validator. Eligibility counts standing seekers susceptible at their location regardless of staff. Open waits including down time were 2,260 / 2,860 / 51 / 2,166 in LO / HO / LR / HR. Stock and demand can coexist without contact.

| Arm | NPCs standing after injection | Reached observed safety | Alive at 24 h / observed | Alive at 7 d / observed | Still alive at D30 | Died again |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| LO | 62 | 59 | 52 / 60 | 22 / 45 | 28 | 34 |
| HO | 0 | 0 | — | — | 0 | 0 |
| LR | 330 | 325 | 307 / 315 | 183 / 195 | 291 | 39 |
| HR | 373 | 334 | 273 / 353 | 104 / 250 | 87 | 286 |

Each injection here was an NPC patient. The unit is a return episode, so repeat deaths and treatments can involve the same individual. Exclude episodes too recent for the entire follow-up window, even when a death is already known. Reaching cover once did not ensure lasting survival. HR delivered more injections than LR, yet only 42% of sufficiently early returns lasted seven days against 94% in LR.

### Can either side reclaim a suburb?

Both sides did so without artificial assistance, often briefly. The [definitions](npc-behaviour-design.md#b11-comparison) require a prior local loss. Human recovery means reaching green or yellow after collapse. Zombie recapture requires red with a hunter, subsequent green or yellow and then red with a hunter again. Grey can mean abandonment. A hold requires three consecutive daily samples including the return. These observations can miss short reversals or censor a late return.

| Arm | Green | Contested (yellow / orange) | Red | Grey | Collapses | Human recoveries / held | Zombie recaptures / held |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| LO | 0 | 0 / 35 | 165 | 0 | 517 | 7 / 0 | 4 / 2 |
| HO | 0 | 40 / 26 | 134 | 0 | 397 | 53 / 2 | 38 / 8 |
| LR | 1 | 13 / 130 | 56 | 0 | 401 | 28 / 4 | 12 / 1 |
| HR | 8 | 32 / 50 | 110 | 0 | 373 | 30 / 4 | 20 / 8 |

On holdout 10973, HR Shore Hills (district 53) was red on day 7 with 12 humans, 15 hunters and five held safehouses. By day 9 it was yellow with 15 humans, six hunters and eight held safehouses. It stayed yellow through day 11 and turned red again on day 26. On 4815, HR Stanbury Village (55) went from red on day 14 through yellow on days 19–20 and back to red on days 25–30. HO had the most recovery events, but only two lasted three observations. LR retained the most humans with just one green suburb. Neither population counts nor colours alone establish a stable balance.

## Random maps through day 60

Standing human NPCs, stationary Private, summed over four maps per preset and arm. The last column keeps the individual outcomes in order **307 / 4815 / 10973 / 84239**. The last two are holdouts. The geography is smaller and the player influences a larger share of blocks than in Malton.

| Preset | Arm | Start | D1 | D3 | D7 | D14 | D30 | D60 | D60 by seed |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| Easy | LO | 172 | 172 | 165 | 156 | 137 | 105 | 71 | 12 / 16 / 21 / 22 |
| Easy | HO | 172 | 171 | 163 | 152 | 142 | 131 | 122 | 33 / 33 / 38 / 18 |
| Easy | LR | 172 | 172 | 172 | 169 | 166 | 161 | 112 | 42 / 2 / 39 / 29 |
| Easy | HR | 172 | 172 | 172 | 171 | 171 | 162 | 96 | 28 / 31 / 37 / 0 |
| Medium | LO | 360 | 358 | 345 | 305 | 238 | 118 | 60 | 22 / 8 / 8 / 22 |
| Medium | HO | 360 | 350 | 334 | 300 | 256 | 204 | 91 | 48 / 14 / 4 / 25 |
| Medium | LR | 360 | 360 | 360 | 356 | 356 | 332 | 60 | 22 / 10 / 27 / 1 |
| Medium | HR | 360 | 360 | 360 | 357 | 352 | 302 | 77 | 12 / 5 / 57 / 3 |
| Hard | LO | 128 | 127 | 112 | 90 | 60 | 38 | 23 | 4 / 6 / 3 / 10 |
| Hard | HO | 128 | 123 | 105 | 81 | 69 | 63 | 57 | 15 / 15 / 19 / 8 |
| Hard | LR | 128 | 128 | 126 | 120 | 108 | 74 | 1 | 0 / 0 / 0 / 1 |
| Hard | HR | 128 | 128 | 125 | 122 | 121 | 119 | 38 | 8 / 3 / 24 / 3 |

**The day-30 advantage reversed on all three HYBRID presets.** Ten of twelve individual HYBRID pairs ended with fewer humans under REVISED. The exceptions were Medium 10973 and Hard 10973. Even Easy 84239 lost every standing human in HR. Hard LR lost all on three seeds. The same policy delayed severe losses in the first month. That extra time could matter to a player who acts, but these runs cannot quantify it.

On Medium day 60, the two LEGACY policies tied at 60 humans by different paths. LO lost 310 humans and returned 10. LR lost 549 and returned 249. Of 220 LR returns with seven days of follow-up, 90 survived that week. Only 15 of all 249 episodes were still alive at the census. HR recorded 395 losses, 112 returns, 59 / 103 seven-day survivors and 31 still alive. HO lost 269 without a return. Count 252 LR and 115 HR injections, including three player injections each. No NPC remained revivifying in those final samples.

Progression was sustained even on failing maps. Medium human / zombie purchases were 147 / 100 in LO, 12 / 60 in HO, 2,608 / 987 in LR and 1,383 / 606 in HR. Human XP per survivor-day was 2.94, 0.80, 16.49 and 9.93 respectively. The corresponding structural ruin counts were 655, 484, 805 and 903. Hard ended with all 24 districts per arm red. HO retained 57 humans there with only two human purchases and zero zombie purchases. The persistent survivors in quiet cities and the activity in collapsing cities each tell only part of the story.

## Player movement and starting side

Medium day 30, summed over the two holdouts per profile. All profiles began with 180 human NPCs in total. The last two columns count **individual** utility calls. Each HYBRID pair also performed 4,320 strategic assessments.

| Player start | LO humans | HO humans | LR humans | HR humans | HO planners | HR planners |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Stationary Private | 67 | 91 | 159 | 152 | 25,148 | 14,421 |
| Travelling Private | 75 | 34 | 176 | 145 | 63,541 | 87,152 |
| Stationary Corpse | 76 | 97 | 160 | 119 | 29,316 | 108,196 |
| Travelling Corpse | 73 | 49 | 162 | 162 | 69,677 | 85,355 |

The HR travelling Private pair crossed 168 suburb boundaries. Only 320 of 1,401 walks occurred in human form. NPCs injected the player nine times and 16 NPCs stood following revival. LR travellers starting as Privates took 403 of 1,385 walks in human form. The higher HR planner count for a stationary Corpse than a travelling one warns against estimating load from speed alone. Occupation changes the opening, and the population around a stationary player can also change.

On Malton 84239 the travelling Corpse made 164–166 walks and 31 crossings per arm in seven days. All walks were undead. LO / HO / LR / HR retained 1,744 / 1,399 / 1,983 / 1,993 humans. For stationary Privates the same seed gave 1,727 / 1,446 / 1,990 / 1,989. Both occupation and mobility differ here. Use the matched Medium profiles to separate those factors. No estimate of rendered travel cost follows from these concurrent campaigns.

## Integrity and compatibility

[Regression log](../reports/npc-behaviour-b11-regression.jsonl) · [Eight continuation traces](../reports/npc-behaviour-b11-replay.jsonl) · [ORIGINAL controls](../reports/npc-behaviour-b11-original.jsonl) · [REVISED controls](../reports/npc-behaviour-b11-revised.jsonl)

* The 92 campaigns passed 4,016 daily audits including openings and 92 terminal save/load checks. The observer reconciled the finite roster, stable IDs and identity fields, spatial and population indexes, individual tickets, event references, carried item IDs, AP, rewards, actions, suburb counts and clock. No missing or duplicated NPC, duplicate reward or ownership failure appeared in those checks. They sample at daily boundaries and cannot exclude every transient defect.
* All 764 Stage 10 campaign records, 72 archived survivor observations and 32 B10 Medium observations matched on shared gameplay fields. All 14 comparable Stage 10 terminal save hashes agreed. The two Malton 4815 runs continued to day 30 without an intermediate save on day seven. Compare their day-seven observations directly. The verifier distinguishes later observer fields, such as XP retained by the standing cohort, from the historical schema.
* All 102 processes passed with no script or engine errors. The set includes 79 existing test scripts, the Stage 10 neighbourhood comparison, 19 additional HYBRID runs and REVISED repeats of parallel planning, threaded sleep and Stage 10 validation. Twelve ran rendered. Some suites override mode or policy internally. This is not a full cross-product of every script. Both validation runs passed 835 checks. The threaded runs matched 11,053 / 13,332 ordered actions for ORIGINAL / REVISED. Planner runs matched 8,993 / 10,077. The 210 ORIGINAL opportunities reproduced B0 after excluding the later kit shortage field. The 210 REVISED results matched B10, including all 42 active versus LEGACY pairs.
* [Continuations](../tests/npc_comparison_replay.gd) on Medium 307 matched all 18,998 commands and purchases over twelve game hours across four arms and both player starts. RNG, events, clock and metrics agreed. Loading populated descriptions on 599 of 600 blocks. Applying the same deterministic description generation to detached copies reconciled all differences. Tiny speech or think time rounding differences were below one simulated nanosecond apart from one rescheduled check.
* At minute 1,201 in LR with a Private, downed NPC 91 had two AP and an exhausted rest. Live play had a check due at 1,211. The loader scheduled the calculated recovery at 1,740. The [readiness path](../scripts/simulation.gd) defers offline actors at their next check. The discrepancy was gone at 1,561, and the replay through 1,921 agreed. This is a real intermediate scheduling difference. An interruption between the checks has not been exhaustively tested.
* Both policies and modes loaded the two genuine v3 fixtures and reconstructed v1 and v2 variants, then matched 90-minute continuations after upgrading. The existing pre-sex normalization changed **22 of 32 NPC names per file**, including established names. IDs, jobs, locations, form, health, skills, inventory, AP and XP passed the fixture checks. Authentic v1 and v2 saves remain unavailable. Do not claim full historical identity preservation. B11 makes no save or migration change.

## Limits and next decision

The independent unit is a seeded city. Repeated days, treatments and encounters are correlated, and the same seed appears in several profiles. Only one independent Malton seed reached day 30, and no Malton city reached day 60. Two holdouts cannot establish a typical collapse date. The Hard and Medium reversals, the Easy 84239 wipeout and the different outcomes on Medium 10973 and 84239 are reasons to preserve the per-seed evidence. These results show local reversals in both directions. They give no basis for enforcing a human-to-zombie ratio.

Before reconsidering defaults, investigate when stocked workers fail to reach eligible patients, what happens to people between standing and the next breach, and why higher reinforcement volume can coexist with loss of occupied shelters. Measure rendered recovery in mature cities and repeat with active player intervention on new seeds. Keep 10973 and 84239 as recorded validation cases. They are no longer unseen. Resolve the historical naming policy and check original v1/v2 saves if available. These are follow-up questions. B11 changes diagnostics and documentation only.
