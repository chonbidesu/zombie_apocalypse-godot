# Staggered starting experience, combat and revivals

27 December 2026 · Stage 7 follow-up · [Daily results](../reports/experienced-city-daily.csv) · [Starting cohorts](../reports/experienced-city-cohorts.csv) · [Weapons](../reports/experienced-city-weapons.csv) · [Reproduction](world-simulation-baseline.md#staggered-experience-study)

**Training both sides creates real sieges and reclamations, but it puts the city into rapid decline.** Training survivors alone produced the opposite extreme. Keep this setup as a stress test. There is insufficient evidence to make it the normal opening.

## Opening and controls

The [trial](../tests/experienced_city_trial.gd) follows 2,000 NPC survivors and 2,000 NPC zombies in each Original Malton city. It uses seeds 23, 307 and 4815, a stationary, targetable Private and natural dormancy. All results below sum three cities unless a seed is shown. The 36 distinct ten-day runs comprise ten HYBRID settings and two LEGACY settings across the same seeds. These are three paired comparisons per setting. Changes in action order also change later rolls.

A separate seeded shuffle splits each side in the mixed opening into 1,000 newcomers, 500 NPCs with three purchases and 500 with eight. The [game's level calculation](../scripts/simulation.gd) includes the free starting skill, giving displayed levels 1, 4 and 9. Eight purchases is the lower bound requested for veterans. Each purchase receives the exact [preferred skill](../scripts/npc_utility/progression.gd) price, then passes through ordinary eligibility and spending. The simulated history costs 553,350–557,200 XP per city for humans and 550,000 for zombies. It leaves no spare XP. Historical purchases stay out of gameplay action and earnings counts.

No one moves, wakes or gains gear, AP or health during this setup. Body Building can therefore raise maximum HP above current HP. The mixed opening represents past **training** only. It has fresh equipment, population positions and undamaged geography. It does not simulate weeks of prior looting, fortification, infection or organized service.

## Day ten

A pair is an occupied, undamaged refuge barricaded above VSB with a clear, adjacent, legal Free Running connection to its designated strength-10 street entrance. A queue counts standing former survivors seeking a revive. Ruins count building blocks. Repairs count distinct structural sites repaired at least once, including any ruined again.

| Mode and opening | Standing humans | Builders | Pairs | Ruins | Repaired sites | Queue | Injections |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| HYBRID fresh | 4,567 | 3 | 1 | 11 | 0 | 1,424 | 0 |
| HYBRID mixed | 2,999 | 1,577 | 435 | 8,217 | 1,039 | 2,945 | 43 |
| HYBRID mixed humans only | 5,654 | 2,607 | 779 | 0 | 0 | 341 | 2 |
| LEGACY fresh | 4,890 | 235 | 61 | 19 | 0 | 1,058 | 16 |
| LEGACY mixed | 3,051 | 1,674 | 381 | 9,471 | 1,461 | 2,822 | 68 |

| Mixed opening | Seed | Standing humans | Builders | Pairs | Ruins | Repaired sites | Queue | Injections |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| HYBRID | 23 | 962 | 505 | 145 | 2,720 | 344 | 1,017 | 13 |
| HYBRID | 307 | 1,019 | 533 | 152 | 2,755 | 366 | 965 | 17 |
| HYBRID | 4815 | 1,018 | 539 | 138 | 2,742 | 329 | 963 | 13 |
| LEGACY | 23 | 985 | 539 | 127 | 3,173 | 491 | 978 | 27 |
| LEGACY | 307 | 1,017 | 566 | 123 | 3,123 | 488 | 930 | 9 |
| LEGACY | 4815 | 1,049 | 569 | 131 | 3,175 | 482 | 914 | 32 |

Both experienced zombie groups acquire Memories, Ransack and Lurching Gait. The eight-purchase group also acquires Ankle Grab, Death Grip, Feeding Groan, Tangling Grasp and Neck Lurch. Some remain dormant for days. By day ten, HYBRID had 2,730 standing hostile ransackers across the mixed cities versus four in the fresh controls. Removing zombie experience while keeping the same trained humans eliminated all observed ruins. This isolates the combined effect of the zombie purchases. It does not separate individual skills.

* HYBRID pairs fell from 963 on day one to 435 on day ten. LEGACY fell from 802 to 381. Only 292 and 248 of those final pairs respectively were also held at the preceding checkpoint.
* HYBRID made 1,076 structural repairs costing 3,304 AP. LEGACY made 1,733 costing 5,378 AP. Day ten still had 50% and 58% of 16,407 building blocks ruined respectively.
* In mixed HYBRID cities 1,305 of 3,000 original newcomers were standing human at day ten (44%), compared with 841 of 1,500 three-purchase starters (56%) and 853 of 1,500 veterans (57%). Experience helped individuals. It did not preserve the overall survivor population.

## Why combat earnings differ

| Opening | Human NPCs attacking | Attacks | Attack XP | XP per attack | Reloads | Builders | Human deaths |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| HYBRID fresh | 2,336 | 92,367 | 36,153 | 0.39 | 596 | 3 | 1,433 |
| HYBRID fresh with pursuit | 3,568 | 163,487 | 74,995 | 0.46 | 1,271 | 17 | 1,730 |
| LEGACY fresh | 5,551 | 402,181 | 247,004 | 0.61 | 7,673 | 235 | 1,126 |
| HYBRID mixed | 5,109 | 299,649 | 176,508 | 0.59 | 2,722 | 1,577 | 3,044 |
| LEGACY mixed | 5,133 | 404,616 | 296,593 | 0.73 | 6,266 | 1,674 | 3,017 |

**Exposure.** In fresh HYBRID runs 90,958 of 92,367 attacks occurred under [collective decisions](../scripts/collective_actions.gd). Those survivors fight threats in their compartment and otherwise prioritize shelter, supplies and recovery. The [individual planner](../scripts/npc_utility/planner.gd) also lets a rested armed actor go outside or approach a lone nearby zombie. Fresh HYBRID recorded 61,659 street attacks versus 305,386 in LEGACY. In the last five days alone HYBRID made 14,487 attacks in total versus 178,594 in LEGACY. [Strategic work](../scripts/strategic.gd) has a 15-minute window every two hours and a move alone does not schedule a continuation. A target can move or attack before the next opportunity.

**Weapon use.** Unarmed attempts took 47% of fresh HYBRID attacks and earned 4,455 XP. In LEGACY they took 17% and earned 7,744 XP. Fire axes and pistols together earned 25,866 XP in HYBRID and 190,995 in LEGACY. Weapons, supply trips, enemy contact and individual survival interact. Both modes still use the same damage and XP transactions.

**Pursuit test.** Adding only the lone-target outing to strategic decisions for equipped survivors with at least 35 HP and 30 AP produced 2,164 exits and 1,155 pursuit moves. It more than doubled combat XP but also added 297 human deaths, left 1,720 seekers and yielded zero qualifying pairs at day ten. Remaining differences include combat duration, readiness, retreat and resupply. More aggressive pursuit alone is a poor balance fix.

## Whack and FAK

The regular action resolver allows a survivor to heal a wounded standing zombie and earn 5 XP. Normal [medical scoring](../scripts/npc_utility/planner.gd) excludes zombies. In separate HYBRID trials, every fourth survivor by stable ID could replace a repeat attack with a heal if they had recently damaged the same zombie within three minutes, still had a kit, at least 35 HP and 12 AP, and were uninfected and away from a revive marker. Kills and misses never created a new opportunity. Each heal used normal AP, time, kit consumption, HP recovery and XP. No free kits or special restocking were added.

| Opening | Users | Zombie heals | Repeats on same target | Direct XP | Builders, control → tactic | Queue, control → tactic |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Fresh | 132 | 198 | 60 | 990 | 3 → 3 | 1,424 → 1,454 |
| Mixed | 286 | 430 | 115 | 2,150 | 1,577 → 1,589 | 2,945 → 2,922 |

A repeat means the user's preceding zombie heal was on the same actor. The extra XP is small and can displace human care. Mixed runs actually earned 27,860 total healing XP with the tactic versus 28,030 without it. Small differences in survival or building counts across three seeds do not establish a durable benefit.

## Why stocked technicians miss the queue

The [previous investigation](starting-xp-balance.md) found technicians still holding syringes while seekers waited. To isolate service from changing skills and danger, four matched HYBRID settings reuse that study's medical opening. Scouts get 100 XP and lab assistants get 75 XP and one syringe. The rest of each city starts fresh. A stocked technician is standing, has Lab Experience and carries a syringe.

**The staff and patients rarely meet.** All 401 stocked staff in the control at day ten remembered a marker. Only 54 had a marker within one block, 22 could see a standing seeker at one, and none shared the same compartment with one there at that instant. Meanwhile 1,286 of 1,405 seekers stood at a marker. Across 127,768 checks by stocked technicians, 123 lacked 12 AP, 107,148 had no local marker, 18,693 saw no waiting seeker at a local marker, and just 1,804 saw a waiter (1.4%). Checks can repeat for the same NPC. Hidden preferences were used only for measurement.

**The two sides navigate differently.** [Seekers use remembered markers](../scripts/npc_utility/planner.gd) beyond local vision. The service routine handles visible sites within one block. On the same tile it sees the worker's compartment, so someone indoors can miss a street queue. Other care routines can still trigger an exit or a local injection. At the destination a fresh DNA sample or valid shared evidence is needed for normal NPC patient selection. Brain Rot and ordinary action restrictions still apply.

**An equipped worker can lose the scanner.** The [supply trip](../scripts/npc_utility/supplies.gd) can drop items to make room for another search. The [supply rules](../scripts/simulation.gd) protect syringes for trained users but omit DNA extractors. Only 182 of 401 stocked staff also had an extractor at day ten. A worker without one depends on someone else's sample.

The retention test treats a trained user's extractor as needed. The visit test lets a stocked worker with an extractor, at least 35 HP and 22 AP walk towards the nearest remembered marker within six blocks, even without a visible patient. It uses normal routes and costs, avoids a visible destination with multiple hostiles and waits 12 hours after checking the street before another exploratory visit. No remote queue information enters the decision.

| Medical setting | Extractors dropped | Marker injections | All injections | Human deaths | Standing technicians | Queue |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Ordinary service | 271 | 55 | 97 | 1,514 | 432 | 1,405 |
| Keep extractor | 0 | 86 | 138 | 1,528 | 412 | 1,381 |
| Visit remembered markers | 255 | 129 | 208 | 1,662 | 362 | 1,445 |
| Both changes | 0 | 182 | 271 | 1,739 | 304 | 1,461 |

Both changes together increased injections on every seed. They also coincided with 225 more human deaths and 128 fewer standing technicians than ordinary service. The queue grew by 56. These are citywide effects. The counters cannot attribute every extra death to a particular trip. Retaining scanners alone was the only medical change that reduced all three day-ten queues, and the total reduction was just 24.

**Recommendation.** Retest scanner retention with safer visits that budget a return to shelter. Evaluate total losses, repeat service and days spent undead alongside injections. Keep the staggered zombie opening, general pursuit and whack-and-FAK behaviour experimental. None of the tested changes established stable citywide recovery in a contested world.

## Reading the data

The [headless tests](../tests/experienced_city_test.gd) check purchase counts, matching skills, unchanged inventory, health and dormancy, paid zombie healing and an approach to an unseen marker with and without a patient. Trial policies, reporting and counters live entirely in tests and tools. No UI, save, default or live planner behaviour changed.

* The daily CSV contains end-of-day populations, structures and supply counts. Action, XP, service, repair and death counters accumulate since play began. The scanner drop counter is reported only in the matched medical trials. A service check is a call to the stocked technician's marker routine. It does not count every actor turn or direct local treatment.
* The cohort CSV uses the original side and number of historical purchases. Standing counts actors upright on that side, deaths counts distinct people who died at least once, and earned includes both lives and any subsequent undead actions. Historical XP excludes the separate cash grants used for the medical controls.
* The weapon CSV counts human attacks only. A damaging hit is one with a positive attack XP change. The group of NPCs making attacks can differ between settings. All counts exclude player actions.
