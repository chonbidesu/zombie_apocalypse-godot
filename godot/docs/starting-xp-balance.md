# Why Malton had one standing builder

26 December 2026 · Stage 7 balance investigation · [Daily data](../reports/starting-xp-daily.csv) · [Occupation data](../reports/starting-xp-occupations.csv) · [Reclamation data](../reports/starting-xp-reclamation.jsonl) · [Reproduction](world-simulation-baseline.md#stage-7-starting-xp-study)

**HYBRID survivors earn too little XP to develop safehouse networks reliably in the first ten days.** Skill order raises the cost for the few high earners. Mortality compounds the problem, especially for medical staff. Starting XP gives both modes working entry routes early. Revive queues and abandoned buildings still require separate attention.

## The original case

In the HYBRID control for seed 4815, 1,142 of 2,000 survivor NPCs earned zero human XP and just nine earned 100 or more. They were five Firefighters and four NecroTech Lab Assistants. Only one earned enough for the skills their current planner selects through Construction. Firefighter #591 earned 195 XP by day nine and 239 by day ten. After buying Free Running for 100, this NPC bought Construction for 100 on day ten. The builder was still standing with a toolbox. No previously trained builder had died. The original Stage 7 census accurately counted the purchases in this case.

Construction costs 100 XP and has no Free Running prerequisite. The [planner](../scripts/npc_utility/progression.gd) reserves the next preferred skill before checking its [price](../scripts/simulation.gd). The following totals include Construction.

| Starting job | Earlier purchases | XP through Construction |
| --- | --- | ---: |
| Scout | Already has Free Running | 100 |
| Medic | Free Running | 175 |
| Consumer, Firefighter | Free Running | 200 |
| Doctor | Free Running | 250 |
| Private | Pistol Training, Advanced Pistol Training, Free Running | 325 |
| NecroTech Lab Assistant | Lab Experience, Free Running | 325 |
| Police Officer | Pistol Training, Advanced Pistol Training, Free Running | 400 |

## Comparing ordinary openings

Each seed starts with the same 2,000 survivors in both modes. Earned XP counts human actions only. The path column counts starters who earned the full occupation total before their first death or the end of observation. Purchases count everyone who acquired Construction, including those subsequently lost. The last column counts standing builders on day ten.

| Mode | Seed | Earned zero | Earned ≥100 | Reached path cost | Bought | Standing |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| HYBRID | 23 | 1,165 | 7 | 0 | 0 | 0 |
| HYBRID | 307 | 1,207 | 8 | 2 | 2 | 2 |
| HYBRID | 4815 | 1,142 | 9 | 1 | 1 | 1 |
| LEGACY | 23 | 102 | 293 | 107 | 106 | 102 |
| LEGACY | 307 | 88 | 234 | 71 | 71 | 68 |
| LEGACY | 4815 | 110 | 236 | 65 | 65 | 65 |

* **XP is the main constraint.** Among starters who survived all ten days, only 18 of 4,567 in HYBRID earned 100 XP (0.4%). LEGACY had 706 of 4,877 (14.5%). Median human earnings were zero in each HYBRID city and 33 in each LEGACY city.
* **Skill order narrows the field.** Of the 24 HYBRID starters earning 100 XP, 18 were Firefighters and six lab assistants. No Scout reached 100. Three starters met the full path cost and all three bought Construction. LEGACY had 243 at the path cost and 242 purchases, including 238 Firefighters. The planner usually completes the purchase once the budget exists.
* **Deaths remove opportunities but explain little of the gap after purchase.** HYBRID lost none of its three trained builders by day ten. LEGACY had seven fewer standing than trained. Restricting the XP comparison to uninterrupted survivors still leaves a large gap. The surviving cohorts are selected by outcomes, so this does not estimate what each dead NPC would have earned.

| Three ordinary cities | Total human XP | Attacks | Attack XP | DNA XP | Healing XP | Searches |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| HYBRID | 57,183 | 92,367 | 36,153 | 13,904 | 7,125 | 395,988 |
| LEGACY | 305,793 | 402,181 | 247,004 | 27,948 | 30,585 | 838,830 |

Attack XP explains 85% of the 248,610 XP difference. LEGACY made 4.35 times as many attacks and earned 0.61 XP per attempt versus 0.39 in HYBRID. Total XP includes smaller sources such as reading and revivals.

The [individual planner](../scripts/npc_utility/planner.gd) lets rested armed survivors pursue a lone nearby zombie and sends suitable staff to nearby medical targets. [Collective work](../scripts/collective_actions.gd) prioritizes local contact, retreat, maintenance and resupply. It lacks that general hunting trip. Both use the same XP awards. A search or barricade attempt earns no XP, a real structural repair earns one, a DNA sample four, healing someone else five and an injection ten. Much of the XP gap comes from combat. The comparison measures the combined policies and schedules. It cannot assign the entire difference to any single decision.

**Changing priorities alone had little effect.** In three additional HYBRID runs every starting job except lab assistant targeted Construction first with zero bonus XP. Twenty reached their path cost, 15 bought Construction and nine remained standing. Only one of those nine could Free Run. No daily observation showed a qualifying pair. This isolates the risk of promoting Construction ahead of mobility.

## Starting experience and safehouse access

The main intervention gave 200 XP to exactly 500 of the 2,000 starting survivors in each world. All purchases remained voluntary and used ordinary prices. A **pair** requires a standing occupant in a clear, undamaged refuge above VSB, a legal adjacent Free Running connection and a designated, clear street entrance at exactly VSB (strength 10). This excludes vacant buildings, blocked entrances, single isolated strongholds and weak entry walls. Repeats are day-ten pairs also present on day nine. They may have been breached between observations.

| Mode | Seed | Standing builders, normal → +200 | Pairs, normal → +200 | Repeats with +200 | Seekers, normal → +200 | Injections, normal → +200 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| HYBRID | 23 | 0 → 246 | 0 → 38 | 23 | 455 → 434 | 0 → 3 |
| HYBRID | 307 | 2 → 234 | 1 → 38 | 22 | 472 → 414 | 0 → 0 |
| HYBRID | 4815 | 1 → 223 | 0 → 38 | 27 | 497 → 407 | 0 → 1 |
| LEGACY | 23 | 102 → 311 | 25 → 107 | 48 | 338 → 227 | 6 → 15 |
| LEGACY | 307 | 68 → 298 | 20 → 114 | 55 | 379 → 252 | 6 → 8 |
| LEGACY | 4815 | 65 → 280 | 16 → 99 | 53 | 341 → 222 | 4 → 5 |

The same grant produced similar opening workforces, 709 HYBRID and 725 LEGACY builders on day one across the three seeds. Their networks diverged. LEGACY pairs rose from 244 on day one to 320 on day ten across 193 suburb observations. HYBRID pairs fell from 266 to 114. Across days five to ten, 664 of 1,347 LEGACY pairs reappeared at the next checkpoint (49%). A growing total can therefore mask substantial turnover. LEGACY held safehouses on day ten fell from 2,945 in controls to 2,770 with the grant.

The next two tables **sum three cities per row**. The HYBRID dose comparison gave the same 500 people per city either 100 or 200 XP. The specialist alternative paid all Scouts 100 XP and all starting lab assistants 75 XP. That covered 1,574 of 6,000 people across the three cities. The syringe diagnostic added one syringe to each of the selected lab assistants. No other city trial added equipment.

| HYBRID opening | XP granted | Standing builders | With tools | Pairs day 1 | Pairs day 10 | Suburbs with pairs day 10 | All held safehouses day 10 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Normal | 0 | 3 | 2 | 0 | 1 | 1 | 3,392 |
| Random +100 | 150,000 | 191 | 48 | 55 | 28 | 26 | 3,336 |
| Random +200 | 300,000 | 703 | 208 | 266 | 114 | 84 | 3,192 |
| Specialists | 137,300 | 751 | 250 | 279 | 123 | 96 | 3,140 |
| Specialists and syringe | 137,300 | 753 | 250 | 275 | 124 | 98 | 2,992 |

All 703 standing builders in the +200 HYBRID runs had Free Running. Each city ended with 38 pairs covering 26–29 of its 100 suburbs. Across the five transitions from day five through day ten, 312 of 540 pair observations were present the next day (58%). For specialist XP the figure was 359 of 557 (64%). Both policies established routes in every seed, then lost much of the initial coverage. Overall held safehouses fell even as the number of well-protected pairs rose. A held site can be as simple as an occupied building with closed doors. These counts alone cannot determine why occupants moved.

## The queue is a separate problem

A seeker is a standing former survivor requesting revival. The marker count covers those physically at a marked site. The three-day column counts original survivors still undead at least 72 hours after their latest human death, including downed bodies. This measures time lost. A seeker may have moved between markers. Deaths include repeated losses after revival. Lab staff and stocked staff are day-ten standing survivors with Lab Experience and the subset carrying a syringe.

| HYBRID opening | Human deaths | Injections | Seekers | At marker | Undead ≥3 days | Lab staff | Stocked |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Normal | 1,433 | 0 | 1,424 | 1,327 | 1,135 | 7 | 0 |
| Random +100 | 1,396 | 1 | 1,387 | 1,275 | 1,094 | 109 | 8 |
| Random +200 | 1,272 | 4 | 1,255 | 1,158 | 891 | 137 | 12 |
| Specialists | 1,350 | 19 | 1,319 | 1,237 | 939 | 502 | 50 |
| Specialists and syringe | 1,514 | 97 | 1,405 | 1,286 | 927 | 432 | 401 |

The HYBRID +200 opening had 169 fewer seekers, 161 fewer human deaths and four injections. The remaining difference is the change in downed bodies. All three queues grew from day five to day ten. The smaller +100 grant even increased the queue on seed 23 from 455 to 497.

In LEGACY the +200 grant also reduced the queue mainly through fewer losses. Deaths fell from 1,126 to 754, while injections rose from 16 to 28. Standing seekers fell from 1,058 to 701 and the three-day count fell from 718 to 490. Of 247 standing LEGACY technicians with the grant, 58 held a syringe.

Giving specialists a syringe increased injections from 19 to 97, including 55 at markers. It also coincided with 164 more human deaths than specialist XP alone. Of 795 trained staff, 432 were standing on day ten and 401 of those still had stock. The [controlled marker test](../tests/starting_xp_test.gd) held an assistant and a former human together. In both modes a revival occurred only with both the 75 XP and a syringe. In full cities, having qualified staff and stock somewhere still leaves local contact, shared DNA evidence, timing, travel and survival unresolved. These trials cannot separate the effects of each of those factors.

## Reclaiming hospitals and labs

No full-city trial saw a structural repair. The controls first showed ruins on day nine and produced only 11 ruined blocks in HYBRID and 19 in LEGACY. With +200 those totals were three and 16. To give constructors comparable opportunities, each [five-day fixture](../tests/starting_xp_reclamation.gd) began with 80 survivors, no zombies and 40 three-day-old structural ruins on a 20×20 map. All 20 hospitals and 20 labs were ruined. The opening grant went to 20 survivors per map. A separate diagnostic added one toolbox to each of those same people. Each row combines three maps, or 120 damaged sites. Occupancy and strength are separate day-five checks on repaired sites.

| Mode | Opening | Repairs | AP spent on repairs | Strength ≥10 | Occupied |
| --- | --- | ---: | ---: | ---: | ---: |
| HYBRID | Normal | 0 | 0 | 0 | 0 |
| HYBRID | Random +200 | 14 | 66 | 13 | 5 |
| HYBRID | Random +200 and tools | 27 | 119 | 25 | 9 |
| LEGACY | Normal | 0 | 0 | 0 | 0 |
| LEGACY | Random +200 | 3 | 13 | 2 | 0 |
| LEGACY | Random +200 and tools | 12 | 49 | 2 | 8 |

Even in the absence of hostiles, most ruins remained. Equipment helped independently of XP. A repaired room did not guarantee a staffed service or a defensible network. These fixtures test the period after dispersal and give no estimate of survival against renewed attacks.

## Recommendation and limits

Keep normal openings unchanged for now. If the priority is early connected shelter, the specialist grant is the most XP-efficient HYBRID candidate tested. Random +200 gave the smallest HYBRID queue and the strongest evidence across both modes. It also injects 100,000 XP per city, over five times the ten-day human earnings in the HYBRID controls. It changes combat and mobility as well as construction. Neither option sustained citywide coverage or cleared the backlog. The next balance tests should measure safer opportunities for collective actors to earn XP, and how often stocked staff actually reach eligible patients and return to shelter.

These are 24 ten-day Original Malton trials using seeds 23, 307 and 4815, 2,000 survivors and 2,000 zombies, natural dormancy and a stationary targetable Private. Each policy starts from the same seeded roster. A separate random stream selects recipients without changing the opening world RNG. Actions and later RNG use can diverge after a purchase. Each seed is one paired comparison. NPCs within a city interact and share outcomes. There is no live player intervention. The study gives no long-term equilibrium or difficulty-preset estimate. All interventions are confined to the test harness.
