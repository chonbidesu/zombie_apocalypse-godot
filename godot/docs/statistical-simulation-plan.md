# A statistical simulation for distant Malton

Proposal · 1 January 2027 · [Measured feasibility](statistical-simulation-study.md) · [B11 comparison](npc-behaviour-comparison.md) · [Existing architecture](world-simulation-design.md)

[Fresh-chat prompts for S0–S5](statistical-simulation-prompts.md) · [Current progress and handoff](statistical-simulation-progress.md) · [Agent instructions](../../AGENTS.md#phase-iii--statistical-simulation-of-distant-malton)

**Recommendation.** Sample how many distant residents undertake each task, then calculate what they achieve before something interrupts them. Keep the consequences on the same people and buildings the player will meet. The unit of computation becomes a supply trip, a treatment opportunity or a siege at a particular entrance. A whole suburb is too coarse for those interactions.

Build an opt-in statistical resolver for HYBRID. Start with REVISED in the player's vicinity and retain ORIGINAL as an independent control. Preserve LEGACY, existing HYBRID, the original clock, the map generator and all current defaults. This document proposes future work. The accompanying experiments run outside gameplay.

## The change the player should notice

A survivor powers a lab and keeps its entrance usable. An assistant who knows that lab can search there more effectively. A technician may return with a syringe, reach a marked street and revive a future builder. If that builder reaches shelter, the next breach may be harder. Each link needs real people, time, information and items. Losing the generator, the entrance or the technician can break the chain. When the player returns, the lab, its fuel, the people and their possessions have specific histories.

A zombie player can make the reverse happen. Open a route through the defences, attract listeners through a legitimate call, incapacitate a technician or ruin a supply site. Survivors run out of accessible alternatives and can lose the district. A distant group responds only after news or pressure reaches it. No citywide influence score, global morale bonus or scripted counterattack is needed.

## Why change the unit of work?

The current [strategic scheduler](../scripts/strategic.gd) spaces assessments by 120 minutes, then calls [collective actions](../scripts/collective_actions.gd) at occupied blocks. [Session arrivals](../scripts/npc_utility/ap_session.gd) call those blocks again. Staff still inspect individuals, query routes and undertake commands one at a time. In B11, the same 1,200 assessments on seed 4815 generated 51,952 strategic actions with ORIGINAL and 139,771 with REVISED. The new [profile](statistical-simulation-study.md#where-the-time-goes) places 88.5% of HYBRID / REVISED opening elapsed time inside distant block resolution. Just 16.7% was inside distant command execution.

| Measured control | CPU per opening day | CPU for 2 h after day 30 | Malton humans day 14 → 30 | Hard humans day 30 → 60 |
| --- | ---: | ---: | ---: | ---: |
| LEGACY / ORIGINAL | 31.99 s | 3.78 s | 2,851 → 1,740 | 38 → 23 |
| HYBRID / ORIGINAL | 7.93 s | 0.80 s | 1,810 → 1,140 | 63 → 57 |
| LEGACY / REVISED | 41.26 s | 7.34 s | 3,971 → 3,949 | 74 → 1 |
| HYBRID / REVISED | 25.66 s | 2.21 s | 3,834 → 1,834 | 119 → 38 |

Two time samples per cell. Malton counts combine two 4,000-NPC cities starting with 4,000 humans in total. Hard combines four random maps starting with 128. LEGACY / REVISED is useful for studying competent human behaviour, yet copying its outcomes would also copy its Hard collapse. HYBRID / ORIGINAL is the CPU reference to beat. Quiet survivors without progression or working services do not demonstrate recovery.

**Proposed engineering targets**, subject to the first integrated measurements, are at most **4 CPU seconds per 4,000-NPC opening day** and **0.50 CPU seconds for the two-hour late window** on the B11 machine. The opening target is about half the cost of the fastest B11 arm and 84% below HYBRID / REVISED. First screen at 6 s, then pursue 4 s. Compare like-for-like workloads again on a different host. The profile leaves about 3.13 elapsed seconds outside distant resolution today. The 4 s target may require cutting scheduler and neighbourhood overhead too. CPU and elapsed time are separate measures.

## One world, three levels

| Owner of the next update | Initial boundaries | Work |
| --- | --- | --- |
| Active | Existing 3-block radius, retention to 5, linked complexes and timed activations | Existing utility AI, precise movement, targets, reactions, AP and command resolver. Keep all player interactions here. |
| Neighbourhood | Existing outer radius of 10 | The same probabilistic jobs as the city, but shorter planning horizons, explicit nearby arrivals and interruptions. Use existing neighbourhood resolution initially as a boundary control. |
| Strategic | Beyond the neighbourhood | Sparse district work lists and actual block outcomes. Reconsider goals at staggered 120-minute opportunities or when relevant information changes. Skip empty or resting sites until a deadline. |

Start with existing 15/120-minute planning intervals. A planning interval is neither the length of an attack nor a universal cooldown. During a busy interval, advance to the next meaningful change. Use the existing tenths-of-a-minute clock. A safe 20-attempt sequence might need one calculation. A traveller entering a contested doorway can invalidate it immediately.

### State to keep

1. **People.** Keep every record in [Simulation.actors](../scripts/simulation.gd) and its [registry](../scripts/population_registry.gd) membership. Keep site, compartment, identity, relationships, original form, current form, HP, infection, AP, cooldowns, recovery, XP, purchases, actual item IDs, equipment, ammunition, observations and plans. Downed, dormant, revivifying, seeking and hunting remain distinct. Seekers do not count as attackers. Preserve player contacts and significance across distance.
2. **Blocks.** Keep exact strength and damage, doors, generator HP and fuel expiry, lights, ruin and repair debt, graffiti, tags, service evidence and complex geometry. Keep items on their owners. A hospital is a search opportunity under its current rules, never a warehouse of invented stock.
3. **Derived indexes.** At each occupied location retain IDs by room, readiness and capability, plus a sparse list of threatened doors, service points and links to known neighbouring destinations. Update on change. Derive suburb totals for diagnostics. Never use the [suburb census](../scripts/suburb_index.gd) as NPC knowledge. Distinguish actual eligibility from a worker's belief.
4. **New durable work.** Each compact job records real participants, intent, destination, remaining funded opportunities, due time, committed progress, random stream position, dependency versions and interruption state. One scheduler claim per participant. A reservation cannot also spend AP, confer future XP or place a person in two blocks. Keep derived counts and paths rebuildable.

## How to calculate an interval

### 1. Match demand to capable residents

Group only people with compatible access, evidence, readiness and task costs. Within one district, use a small set of known destinations per role and an index of changed entrances. Do one shared feasibility and route lookup per relevant origin, destination and movement class. Preserve the distinction between free runners, ordinary entrants, hunters and seekers. Grouping is temporary. A rare equipped technician may be a group of one.

For each group draw counts going to mutually exclusive purposes, including waiting. Start with a small conditional frequency table estimated from **eligible opportunities** in controlled detailed runs. Separate the probability of attempting a trip from its chance of success. Use local features such as a specific supply shortage, AP after return, known shelter, available tools, recent pressure, injuries and age of a report. Shrink sparse estimates toward broader observations of the same role. For a first prototype, use the following weighting rule.

```text
weight(job) = feasible(job) × learned propensity(role, evidence, job)
              × unmet known demand × willingness given risk and reserve
probability(job) = weight(job) / sum of weights including wait
```

No feasible work means wait. Draw group job counts without assigning any person twice. Match the counts to eligible IDs without replacement, respecting existing preferences, item ownership and prior commitments. Limit accepted jobs by actual slots and known claims. Resolve ties deterministically with the seeded stream. Unseen competing teams can still make an empty trip. Pay only for actual effort. Preserve the ability to abort, waste AP or fail.

For example, for 12 interchangeable ready hunters with the same evidence, draw a single multinomial split between following a call, pressing the current door, looking for prey and resting. Draw the IDs for those counts once. The travellers share a path until they diverge. At the door, combine identical opportunities only through the next defence change. If six hunters each have two eligible blows before that point, the exposure is 12 blows. Suppose a single point of strength remains and the breach comes on blow five. A deterministic initiative order identifies the five paid attempts and the hunter who earns the breach XP. The seven unused attempts stay unspent. For several successes with identical independent odds, sample their positions without replacement, fixing the last success at the breach when one occurs. This assigns earlier band changes to the right participants. Use the same allocation method for staff with overlapping qualifications, resolving the scarcest feasible roles first.

**Protect human sequences.** A stocked medic without a patient, a patient without access and a runner without a return site are different situations. Weight a coherent trip including a return reserve once, then keep it until changed conditions invalidate it. A builder, a medic and a shooter may be the same person. Three independent capacity totals would triple their effort. Give hunters coherent movement, commitment to a breach and dispersal after stale evidence under the same accounting.

### 2. Advance to the first consequential change

Use a time-ordered queue of occupied work, arrivals and exact deadlines. Retain the clock order in [Simulation](../scripts/simulation.gd), including midnight before a coincident refill. Partition by actual block and compartment. Sample competing work on the same doorway or target together. Both sides use the same elapsed window.

```text
at an opportunity, form the feasible jobs from currently available information
bound the interval by the next known interruption, readiness or rules change
sample first completion, competing change or progress at exhaustion
settle only the elapsed prefix on the simulation owner
apply effects once, update affected indexes and wake dependent jobs
leave untouched jobs and unrelated districts alone
```

The attempt bound is the minimum permitted by each participant's actual AP after reserves, action recovery and readiness, ammunition or items and remaining time. Handle zero-cost actions separately with existing limits. Split at cost changes, scout discounts, inventory limits, infection damage, unavailability or threshold crossings. Preserve AP cap, refill schedule, sleep versus rest and fatigue. No averaging AP across IDs.

For a constant chance p, the probability of at least one success in n attempts is `1 − (1 − p)^n`. Draw the first success time too. On failure keep all costs through exhaustion. When the goal needs several successes, draw the time to completion or the number achieved before the budget ends. [The measured example](statistical-simulation-study.md#can-a-single-draw-replace-many-rolls) includes the full distributions. Share cached tables by rule inputs. For state-dependent work use short transition tables over exact reachable states or split at the first change. If no validated shortcut exists, run the current resolver on that bounded incident and count its cost.

The simulation owner applies one checked change set per result. Extract shared rule and effect helpers from existing validators and transactions, with tests against the original path. Reuse the exact resolver for exceptional mutations such as deaths, injections, skill purchases and unique item transfers. Avoid replaying every unsuccessful roll, normal step or planner decision to obtain the final state. Never bypass consequences such as XP thresholds, weapon wear, scent, infection, observed noise, reaction opportunities or timestamps. Failure to compress a common path is a performance finding.

**Bound the work.** A quiet district should cost one check of its next deadline. A busy one should cost roughly the number of changed sites, active groups, interrupted routes and IDs whose state actually changed. Maintain sparse ready lists and lazy refill anchors so a distant sleeper need not be visited on every refill. Reconcile the existing whole-roster refill and midnight passes before removing either. Batch writes in stable ID order. Profile the size of cohorts, cache misses and the fraction of jobs that degrade to single actors. If most groups contain one person, the primary saving must come from skipping repeated planning and pathfinding across the trip. A wall-time limit may pause advancement between jobs. It must never discard the more costly side's work.

### 3. Couple block outcomes through real causes

| Process | Cheap calculation | Conditions that split or stop it |
| --- | --- | --- |
| Supplies | Sample failed searches before the next find using the current [search profile](../scripts/simulation.gd). Draw the actual item and ammo from the existing conditional tables. Commit to the searching ID. | Power, ruin, darkness, store choice, capacity, useful find, equipment change, infection, threat or return deadline. |
| Movement | Draw departures along valid shared routes. Bundle uninterrupted stretches. Keep a paid adjacent path, timed positions, border arrivals and destination claims for actual IDs. | Observation, risk, signal range, entry rule, changing shelter, fort or mall transition, Free Running risk, another arrival or level crossing. |
| Barricades | Competing build and damage transitions on the same 0–21 strength. Use current band, light, interference, pipe and hit rules. Preserve successful band-change XP. | Door access, a new builder, band change, breach, tool loss or a defender acting. A breach allows an entry attempt. |
| Combat and care | Match reachable opponents and patients in the same compartment. Sample consecutive misses or a validated damage distribution up to the next wound that matters. Allocate hits, ammunition, XP and healing to actual IDs. | Death, retreat, infection, diagnosis, grasp, armour, reload, breakage, first aid, headshot or a new attacker. Keep Whack n' FAK a paid sequence with a real wound and kit. |
| Services | Link extractor retention, searches or manufacture, a known marker visit, actual co-presence, identification, injection, standing and return to cover. | Empty or stale marker, lost staff, patient movement, insufficient AP, missing dose, Brain Rot, danger or power loss. Recheck [the actual validator](../scripts/simulation.gd), including the powered lab and NecroNet exception. |
| Occupation and repair | Use present capable zombies to progress through legal ransack and ruin states. Use real equipped builders to restore cleared rooms and pay current repair debt. | Standing opposition, access, light, toolbox, generator failure, new pressure or insufficient AP. A ruined room and an occupied safehouse have distinct requirements. |
| Advancement and lifecycle | Award earned XP to participants by form. At a purchase threshold check the current skilled role and price. Retain death, headshot, reanimation, tag reset, revive readiness and stand costs. | A form or skill change invalidates its old eligibility. A successful injection produces a downed revivifying actor. The patient's own readiness and AP determine standing. |

**Worked example.** For a base unarmed hunter outside, the game's 25% hit roll and 50% structural roll imply 12.5% damage per attempt. With 24 affordable uninterrupted blows, breach probability falls from 35.24% at strength 4 to 2.39% at strength 7. A trained hunter still has a 39.26% chance at 7. A player who adds those three points buys time without weakening zombies. If a builder arrives after blow eight, settle the first eight and restart the contest at the resulting strength. A separate end-of-interval draw for each side could let someone fire through an intact wall.

For a lab, the probability of finding **any item** in eight uninterrupted searches rises from 83.22% unpowered to 92.78% powered. Syringes have 62.5% of the current [lab loot weight](../assets/tables/search_tables.json). Getting the item, delivering it and keeping the revived person alive involve separate events. In B11, HYBRID / REVISED held 1,523 syringes alongside 2,147 eligible patients in two late cities. No patient was immediately injectable at that census. Diagnose the missing contact and subsequent safety before considering supply changes.

### 4. Make observation safe

- **Causality.** Track the earliest arrival or influence across each affected edge. Settle both sides through the same instant before a transfer. Index intervening occupied, observable and contested sites along the path. An actor cannot cross a watched street invisibly. Process simultaneous arrivals and defender opportunities in canonical time, site and initiative order. Never settle an entire district into another district's future.
- **Accounting.** For each district, the next standing human count must equal the old count plus standing arrivals and completed human stands, less departures and human deaths. Sum across the city and the transfer terms cancel. Reconcile all seven registry states by ID as well. A seeker becoming a hunter cannot create another body. Reconcile item IDs, consumed stock, spent and capped AP, XP and purchases against the committed participants. No clipping a negative count to zero or filling a deficit with a new resident.
- **Interruptions.** Key random streams by world seed, model version, stable incident and participant IDs, purpose and draw index. For a pre-sampled first success, a prefix before it contains only failures. For a sampled total, split *conditionally* at an unexpected interruption. Use a seeded canonical time partition for the prefix, preserving the joint law and any earlier splits. If the job changes, cancel only its future. Easier first implementation for interruption-prone work is to sample only the next state change. Never resample history because the camera moved or the game was saved.
- **Handoff.** Before player movement, visibility, sound, scans, targeting or a remote interaction reads affected state, settle the required sites to the read time. Promote the existing IDs, remove their distant claims and issue each due ticket once. Pay residual cooldowns. On exit record the exact state, usable memories and remaining plan. Repeated edge crossings must confer no fresh AP, reroll or duplicate initiative. Current complexes, recent visits and combat activations remain binding.
- **Events and messages.** Keep [world event](../scripts/world_event_manager.gd) membership and expiry. Fold an invitation into the existing job for those listeners. Do not run simultaneous strategic, session and event resolvers for them. Send only ordinarily audible or observable effects to the player. A newly known NPC retains their actual inventory, contacts and history.
- **Saves and fallback.** Persist the minimum pending work and stream state under a versioned schema once needed. Explicitly migrate v10 and earlier saves with no invented past work. Rebuild and validate indexes, IDs, times and claims before replacing the world. On an explicit switch to an existing mode, settle through now, cancel future reservations and restore the appropriate tickets. Keep the previous save intact. Switching away can change future draws. Test uninterrupted and reloaded runs under the same engine and policy for identical outcomes.

## Balance without a population controller

Human success needs working local chains. Breaches interrupt them. A crowded refuge creates demand and risk. Hunters spend AP travelling and pounding. If a site empties and evidence fades, they can disperse, opening real repair opportunities. Supplies, staff, demand and danger move at different speeds. A surviving neighbouring district can export a worker through a viable route. A cut-off ruin can remain lost. Test whether these effects sustain reversals over time.

Calibrate **choices conditional on opportunity**, never kill rates chosen to achieve a desired census. First reproduce search, siege, service, return and dispersal distributions from detailed scenarios. Investigate discrepancies in travel, exposure, task choice and information. Tune one such process at a time on development seeds and retest both sides. Avoid using colour, a global ratio, player allegiance, elapsed campaign age or losing status as inputs to success odds. Do not change action costs, chances, dormant release, XP or stock to rescue a result.

With finite actors, defeat can become irreversible. Once every human including the player is gone and no one is revivifying, there may be nobody left to inject anyone. An indefinitely guaranteed stalemate would conflict with allowing a zombie victory under these rules. The design goal is a **long playable window with measurable reversals**, followed by outcomes that player actions can strongly affect. Specify it over an explicit horizon and report rare collapses.

### Proposed tests of agency

Fork each matched save before intervention. Run a stationary observer, a traveller, a traveller on the same route spending comparable time without the intervention, and a player performing a legal sequence. Use current AP, decisions, failures, injury, recovery and inventory. Include survivor and zombie starts separately. Record actual successful interventions and keep failed attempts in the analysis. A player who dies or changes form stays in the experiment.

| Intervention | Immediate test | Downstream test at 1, 3, 7, 14 and 30 days |
| --- | --- | --- |
| Survivor restores a lab, supplies a medic or maintains a usable entrance | Actual fuel, items, power, access and time spent | Additional visits, successful stands, seven-day survival, working builders, reopened neighbouring shelters |
| Zombie damages a generator, opens a breach or calls a group | Paid blows, legal entry, actual listeners and lost service time | New hunter arrivals, reduced treatment capacity, failed returns, occupation and neighbouring losses |
| Either side leaves and later returns | Reconcile people, gear, last known position, building state and chronology | Information and population travel only along plausible paths. A disconnected district shows no immediate reaction. |

Trace causal links through their first border crossing. Compare local, adjacent and distant effects, intervention cost and time until the effect ends. Pair by seed and starting state. Retain paired differences and uncertainty across cities. A count changing elsewhere after an unrelated random draw is weak evidence of influence.

Define **saving Malton** initially as sustained functioning refuges, accessible treatment and connected recovery across previously lost areas, with no advancing uncontrolled collapse over a subsequent observation window. Report complete human restoration separately, including remaining hunters, seekers, downed and dormant bodies. Killing a standing zombie does not permanently remove that ID. Test the stricter all-human endpoint for reachability under current revival rules. Define complete zombie conversion as zero human-form actors including the player and pending revivals. Distinguish a temporary absence of standing humans from that outcome. Test both endpoints from reachable near-terminal saves, followed by full campaigns. These are evaluation criteria only. Adding a victory screen or changing revival rules would be a separate decision.

## Implementation sequence and stop conditions

Each step is a separate proposed stage. Keep gameplay opt-in until a later explicit decision. A failed gate should narrow the reason for failure before more mechanics are added.

| Stage | Deliverable | Evidence required to proceed |
| --- | --- | --- |
| S0 · Reference and cost | Freeze B11 at `3023dce`. Add per-process timings, trip histories, rejected opportunities and exposure by compartment. Record natural no-player runs using [the B9 isolation technique](../tests/npc_strategic_study.gd) without its experimental release or stopping rule. | Reproduce B11 outcomes with instrumentation. Record both quiet and busy mature cities, including active coverage and migration. Pre-register seeds, primary metrics and workload budgets. |
| S1 · Ownership and time | Add an explicit resolver selector independent of policy. Implement sparse scheduling, job claims, quiet time, movement through a boundary, exact split/reload and fallback. Initially shadow a copy. | Zero duplicate tickets, missed transfers, action replays, lost identities, inventory or AP mismatches. Pass rapid crossings, same-step interrupts, complex handoff, sleep/wake and historical loads. |
| S2 · Small vertical slice | One real lab, one refuge, one marker and one neighbouring source of hunters. Couple search, travel, treatment, barricade pressure, entry and safe return. Run detailed, current collective and statistical variants on the same encounters. | Match analytically known distributions. Demonstrate both a failed and a successful rescue, a held defence and a breach. Compare work at 1, 10 and 100 actors. Include settlement, inventory and interruptions in timings. |
| S3 · Distant city | Extend to remaining mechanics, mixed jobs and interdistrict trips. Start beyond radius 10. Keep existing neighbourhood logic as the control, then use the same statistical rules there with shorter horizons. | On 4,000-NPC Malton, first reach 6 CPU s per opening day. Record the share of time in exact exceptions, route requests and scheduler calls. If the budget fails, profile those paths before tuning behaviour. |
| S4 · Autonomy and agency | Fit task propensities, assess both sides, then freeze them. Run the paired player interventions and whole-city comparisons below. | Demonstrate recurrent local gains and losses, meaningful paid interventions and endgame reachability. Reject frozen maps, a one-way collapse, or success dependent on special aid. |
| S5 · Final comparison | Repeat clean headless and rendered B11 workloads, late saves, fast travel, sleep and long campaigns. Preserve seeds, raw timing intervals, event histories and saves or hashes. | Independent validation of the performance, continuity, balance and player effects below. Publish an explicit keep, revise or reject decision. No automatic change to defaults. |

### Proposed decision gates

- **Matrix.** Reproduce the four B11 controls and add statistical HYBRID with each policy. Pair Original Malton 4,000 and the Easy, Medium and Hard controlled generators. Test 1,000 and 3,000 for scaling. Match clock, player, map, release settings and starts. Include all-strategic tests with the player absent, normal stationary and moving profiles and active interventions. A small map can fit mostly within the active region. Report time and population by actual level.
- **Independence.** Reuse B11 seeds for development and regression only. Reserve at least 12 new city seeds per primary validation setting before tuning. Use all on the candidate, and a prespecified matched subset on expensive controls if necessary. Report exact sample sizes, medians, ranges and paired seed-level intervals. Never treat repeated days as additional cities. Escalate sample size when the decision is inconclusive.
- **Continuity.** Zero integrity failures. Every paid action, recovery interval, transfer, dose, death and reward must reconcile. Same-version replay must be independent of chunking, save/load and wall timing. Compare stochastic distributions across engines, with deterministic equality for validated individual effects. Include the B11 exhausted-rest discrepancy and v3 naming issue as visible regressions to track. Genuine v1/v2 fixtures remain missing.
- **Performance.** Test paired medians over at least five serial runs per timing case in balanced order. Report CPU, wall, simulation seconds, peak memory, planner calls, paths, active promotions, probability samples, interruptions and exact exceptions. Aim for the 4 s and 0.50 s targets above, at least 90% fewer distant route requests than HYBRID / REVISED and no growth in cost from ordinary failed attempts at fixed state and horizon. Check the 95th percentile of the late window against the 3.75 s wall budget at 32×. Capture rendered p50/p95/p99/worst, wake stalls, promotion cost and recovery when crossing a hot border. Compare with B11 at equal pacing. Require no material tail regression and investigate any stall over 100 ms.
- **Autonomy.** Observe days 1, 3, 7, 14, 30, 60, 90 and 180, then extend a subset to 365 days and the B9 long horizon where practical. As a provisional screen, at least 10 of 12 ordinary Malton seeds should retain both active sides and an operating human service chain at day 90. In at least 8 of 12, each side should regain previously lost territory and hold it for three daily observations during days 31–90. Require evidence of real AP use, supply acquisition, progression, breaches, returns and repeated reversals. Report time to last working lab, last viable technician, extinction and censored runs. Hard and unusually small maps are stress tests. Keep their results separate. These thresholds flag a design for review and never alter a running world.
- **Agency.** Preselect one downstream endpoint per intervention, such as seven-day survivors after treatment or days of lost service beyond the original district. Require effects in the expected direction across paired seeds, with seed-level uncertainty excluding zero for the primary comparison before claiming reliable influence. Measure honest failures and counterplay. For the human recovery scenario, test a formerly lost service region restored and connected to occupied shelter for 14 days after the player leaves. For the zombie scenario, test complete conversion without an outstanding revival. Count terminal outcomes with and without player action. A near-terminal demonstration alone cannot establish that a normal campaign can get there.
- **Behaviour.** Retain the [full B11 ledger](npc-behaviour-design.md#b11-comparison), separating human and zombie XP, unproductive AP loss, equipment and services. Add trip completion, first contact, shelter holding time, reversals per district, time since last meaningful action and reasons workers and patients miss each other. Compare distributions and rare cases against both detailed play and the current HYBRID. Report opening, middle and late intervals separately.

**First implementation decision.** Begin with S0 and S1. The most informative small playable experiment is S2. If a player can leave midway through a siege, return to a coherent outcome and alter the neighbouring service network at low computational cost, then scaling that calculation across Malton is worth testing.
