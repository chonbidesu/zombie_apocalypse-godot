# World simulation design

[Stage progress](world-simulation-progress.md) · [Stage 0 audit and measurements](world-simulation-baseline.md)

**Last reviewed · 1 January 2027.** The existing Godot implementation is authoritative. The [statistical simulation plan](statistical-simulation-plan.md) is a proposal. The objective is to reduce CPU use and improve time advancement while preserving the experience of playing a persistent, single-player Malton.

## Current architecture

One [deadline-aware clock](#stage-9--deadline-aware-advancement) owns the entire city. LEGACY remains the default and runs utility AI citywide. HYBRID runs [individual utility turns](#stage-3--active-individual-simulation) on ACTIVE blocks, [collective work](#stage-5--neighbourhood-actions) on NEIGHBOURHOOD blocks and [suburb assessments](#stage-6--strategic-suburbs) on STRATEGIC blocks. [Deferred time](#stage-4--deferred-block-time) applies to both inactive levels. All actors remain in the roster and spatial index. Threaded recovery transfers exclusive ownership of the live simulation to the worker while the interface consumes published views.

[World events](#stage-8--coordinated-world-events) give existing NPCs shared objectives in HYBRID. The [lifecycle audit](world-simulation-baseline.md#what-the-current-engine-owns) describes the current rules. The [dependency inventory](world-simulation-baseline.md#dependency-inventory) lists the readers, writers and caches that rely on them.

## Stage 1 · Observational membership

[SimulationLevels](../scripts/simulation_levels.gd) maintains one level per row-major block ID. Set `simulation/levels/mode` in [project.godot](../project.godot) to `HYBRID` to enable it. The default `LEGACY` mode bypasses membership tracking. Tests and tools can select either mode through `Simulation.configure_simulation_levels()`. Through Stage 2 both modes ran the original scheduler, utility AI and action resolver across the city.

The three project settings `active_radius`, `active_retention_radius` and `neighbourhood_radius` under `simulation/levels` default to 3, 5 and 10 blocks. Their effective values are ordered and bounded by the map dimensions. Distances use the larger absolute coordinate difference, so diagonal and cardinal steps have the same cost in blocks. The player promotes sites within 3 blocks and retains that radial membership through distance 5. A non-active site is neighbourhood through distance 10 and strategic beyond it. The 10-block cutoff is exact.

Every named complex, fort and zoo uses its exact block footprint. Radial members and explicit detail requests activate and retain that footprint. The existing action resolver requests ten game minutes of detail after an attack, bite or exterior zombie barricade attempt. Further attempts extend that deadline. Other callers can request detail with `Simulation.retain_simulation_detail(site, duration_steps)`. Requests follow simulation time and overlapping requests at a site keep the latest deadline.

The manager indexes footprints at world setup or load. Player movement uses the shared relocation path and reevaluates clipped boundary strips for the entry, retention and neighbourhood areas, plus affected footprints. Stationary ticks compare the next expiration deadline. An expiration visits outstanding requests and refreshes the affected blocks. The live simulation owner updates the manager during ordinary play and threaded recovery. Read `simulation_levels.level_at(site)` or `simulation_levels.diagnostics()` on that owner or after the worker joins. Diagnostics include counts by level, movement updates, block evaluations, membership changes, active footprints and pending timed requests. Block evaluations and membership changes include initial classification.

Mode and radii are runtime configuration. Stage 1 required no migration. Through Stage 2, loading a world or reconfiguring the manager reconstructed membership from the current player position and geography. Active retention history and timed requests started fresh after load. This could change observed levels without affecting gameplay. Stage 3 saves that history.

## Stage 2 · Population registry

Both modes maintain [PopulationRegistry](../scripts/population_registry.gd). Every NPC, including an offline actor or dormant body at a strategic site, still has one `INDIVIDUAL` owner. The reserved `group_id` is always `NO_GROUP` (−1). Stage 8 tracks shared intentions separately from population ownership.

### Authority and indexes

* The complete `Simulation.actors` roster is authoritative. An ID still indexes the same record through every life state. NPCs begin at 1. The player at 0 remains in the ordered spatial index used by targeting, perception, managed queries and UI. Neither index holds a second inventory or actor dictionary.
* `population_registry.membership(id)` returns a snapshot of the NPC's ID, site, compartment, state, seeking status, owner and group. The reverse table is dense. The forward index allocates only occupied NPC sites and nonempty state buckets. `ids_at(site, state)` returns a copy in ascending ID order. `counts(site)` derives block counts from membership. Omit the argument for the NPC census. `Simulation.population()` folds these counts into the established player-inclusive human, zombie and down totals alongside the original building counts.
* The seven exclusive buckets are standing survivors inside and outside, standing zombies inside and outside, other down undead, dormant bodies and revivifying humans. A down actor keeps its compartment. A standing zombie wanting revival also contributes to the overlapping `seeking` count. An injection changes the target to revivifying immediately. Midnight stirring moves a dormant body to down undead. Only standing returns either to a standing bucket.
* The simulation writer refreshes affected IDs on relocation, entry, exit, drag, disposal, window jumps, death, injection, standing and reanimation. Fort disposal refreshes both carrier and body. These operations leave the original spatial and planner invalidation paths in place. New worlds and loads establish the fixed roster length and call `reindex()`. Fixtures editing dictionaries directly must reindex afterwards. A rebuild cannot reset the conservation boundary.
* Run `Simulation.population_errors()` on the live owner or after joining the worker. It compares dense identities, coordinates, compartments, owner and group, lifecycle, bucket order, uniqueness, both directions of membership, spatial occupancy and total coverage. This full audit stays outside normal ticks. Partial rest views rebuild only spatial and trail lookups with `reindex_spatial()`. Their distant records can be stale and must never supply a census.

### Significance and save migration

[NPC significance](../scripts/npc_significance.gd) is a persistent bit mask on each NPC. Zero remains a fully retained NPC. The bits record player contact (1), trust (2), equipment transfer (4), combat (8) and other relationships (16). Direct actions mark participating NPCs, including NPC-to-NPC interactions. Successful supply requests and gifts record the transfer. Combat includes misses and hostile witnesses. Encounters, audible NPC speech, grasp, scent links and the special blocked Brain Rot injection also leave evidence. Cleared links, expired hostility, lost equipment, death and revival never erase the bits. Significance has no effect on scheduling, observation, RNG or action resolution.

Version 4 saves the mask with each NPC and a `roster_size` length check including actor zero. The length protects against loss of the last records and is never used to populate a block. Save rejects a changed roster length before opening the file. Load checks that length, the masks, integral coordinates and each ID against its array position before replacing live state. Direct position checks also remove the old quadratic dictionary search. The slot preview still reads actor zero. Spatial, population and simulation level indexes are disposable.

The v1–v3 loader retains its existing upgrades, then infers significance from surviving trust and request keys, hostile and encounter deadlines, grasp and scent IDs, last actions and structured events including DNA targets. It preserves known endpoints, ignores out-of-range references and leaves uncertain history unmarked. Previous saves contain no full interaction log or roster length guard. Cleared links, unidentified targets and lost events cannot reliably be recovered. The [Stage 2 measurements](world-simulation-baseline.md#stage-2-measurements) quantify this limitation on a retained city.

## Stage 3 · Active individual simulation

Set `simulation/levels/mode` to `HYBRID` in [project.godot](../project.godot) or call `Simulation.configure_simulation_levels()` on the simulation owner. The Stage 1 radii and exact footprints still apply. LEGACY bypasses block membership. Switching back on a live world restores eligible citywide tickets. It cannot recover missed history.

### Membership and materialization

* [SimulationLevels](../scripts/simulation_levels.gd) emits `active_changed` only on a change into or out of ACTIVE. [Simulation](../scripts/simulation.gd) resolves that block's ordered NPC IDs across all life states with [PopulationRegistry.block_ids](../scripts/population_registry.gd). An NPC crossing on its own uses the same scheduling rules in `_relocate`. Moving between two active blocks preserves the current turn. A full reindex or live configuration change reconciles the roster. Ordinary movement and expiry operate on affected blocks.
* `Simulation.materialize_encounter(site)` returns the existing NPC IDs in ascending order and restores missing tickets for eligible residents. It returns an empty array for an invalid or inactive site. Call `retain_simulation_detail` first for a remote interaction. Repeated calls leave live tickets alone. Dormant bodies appear in the result without receiving a turn. This is the integration point for future anonymous records. No names, actors, items or RNG draws are generated here.
* Demotion cancels a ticket. It leaves the same actor dictionary at the same dense ID, with individual ownership, inventory objects, equipment, skills, goals, combat links, trust, memories and deadlines intact. Both targeting and managed queries still see exact occupancy. Nothing changes compartment, form, HP or dormancy just by crossing. Movement and actions still dirty old and new planner inputs through the resolver. Speculative planning receives only filtered due IDs. Observation rows, landmark views and the directed graph remain valid across detail changes. Resume drops a stale route whose first hop is no longer a directed edge and retains its goal.

### Time and recovery

The [scheduler](../scripts/npc_utility/scheduler.gd) keeps one ticket per scheduled ID and a reverse lookup. A new deadline replaces the old bucket entry. Taking a bucket removes those tickets before sorted, rotating dispatch. The owner checks membership, dormancy and exact deadlines before batch preparation and again before committing a turn. Earlier actions can change a later actor's deadline. The original busy, training, affordability, standing and recovery checks still apply.

An inactive actor can have a past `next_think` with no ticket. Activation takes the latest of the next clock step, saved deadline, rounded-up busy time and any downed actor's ready time. Missed decisions are never replayed. Resumes, HYBRID wakes and busy-time retries use the first available step with fewer than eight tickets. This also spreads a shared survivor reaction deadline after a zombie player arrives. Eight is a tuning choice. The limit applies to these admissions only. Ordinary turns and global recovery deadlines continue on their existing schedule. The [96-survivor test](../tests/active_npcs_test.gd) checks delayed reactions, uniqueness and mid-wave continuation.

The global AP sweep still visits every actor on each 300-step boundary, including inactive actors and bodies. Safe NPC sleep earns two AP, other modes one, capped at 50. The existing offline guards require 20 AP for exhausted rest and 50 for sleep or voluntary rest. Movement grants no AP and rest retains its mode. Midnight tag clearing and dormant reanimation run before AP and turns. A distant stirred body changes to down undead, keeps its rolled deadline and waits for detail to stand. Revival, Headshot penalties and stand costs use the original transactions.

### Remote interactions

* A departed player block stays active for ten game minutes in addition to radius hysteresis. A retained member keeps its exact connected complex active. Combat and exterior barricade attempts keep their Stage 1 deadlines. Crossing onto a standing opponent in the same compartment can activate the encounter.
* Successful hunt and call response steps retain the reached block for ten game minutes. Contact or movement refreshes both ends of a valid Scent Trail. Existing range and death rules clear lost links. Ordinary supply travel can stop outside detail.
* [AI.go](../scripts/npc_ai.gd) consumes the current route hop immediately before attempting a move. Scent tracking can activate the destination inside the resolver. At that point the first remaining hop must lead out of the new block. A rejected move still clears the route.
* [Extended rules](../scripts/extended_rules.gd) still deliver hearing and memory through the original spatial ranges. Eligible zombie recipients and survivor responders retain their blocks through their leads. Groans, bellows and flares use 90 minutes, gestures 45. Radio defense calls still use tuned reception, with detail for listeners within the [planner's three-block response radius](../scripts/npc_utility/planner.gd). A signal cannot bypass recovery or force an action. Overlapping requests use the latest deadline.

### Save v5 and fallback

Version 5 adds `simulation_detail`. LEGACY writes an empty dictionary. HYBRID writes sorted radial sources in the retention band and sorted pairs of site ID and absolute expiry step. Loading validates integral bounds, order, uniqueness and future deadlines before replacing the city. It rebuilds the current radius and footprints, restores retained sources inside the configured retention radius and reapplies the timers before constructing the queue. Mode and radii remain runtime settings. Actor deadlines carry the spread of returning turns. Neither the queue nor the derived indexes are serialized.

Versions 1–4 start with fresh membership at the saved player position. Versions 1–3 retain their earlier migrations, including significance inference. Version 4 keeps its masks and roster validation. LEGACY can load a HYBRID save, ignore its detail history and spread overdue returns. A live configuration reset starts fresh membership. See the [continuation and comparison evidence](world-simulation-baseline.md#stage-3-measurements).

### Temporary limits

Neighbourhood and strategic blocks have no background planner, travel, combat or building work. Global time, received signals, existing time-based effects and explicit interactions still apply. A quiet area can empty as NPCs walk away and receive no arrivals from frozen blocks. Timed requests can conversely keep a crowded siege or a chain of calls active well beyond the radius. Balance and cost will change when distant simulation is implemented.

## Stage 4 · Deferred block time

The existing block dictionary owns physical conditions and one new integer, `last_simulated_step`. On the simulation owner, call [Simulation.advance_inactive_block(site, target_step)](../scripts/simulation.gd) to apply the interval **(last_simulated_step, target_step]**. The call accepts neighbourhood and strategic sites. Repeating a step succeeds without doing work. Invalid sites, detailed sites, rewinds and steps beyond the city clock return false. The function leaves the city clock, turn queue and other sites alone. No actor or item changes ownership.

### Which effects need work

* `powered_at` and `repair_cost_at` accept **minutes**. The usual queries delegate with the current minute. Generator eligibility, HP and the exclusive fuel deadline remain the only power inputs. A ruined building costs one AP plus one per full day from `ruined_at`. Midnight alone creates no repair debt. No cached power flag, age counter or fuel subtraction is needed. Pounding, hostility, speech, avoidance, call memory, request locks and busy and ready times retain their absolute comparisons.
* [ActionGate.ap_at](../scripts/npc_utility/action_gate.gd) counts crossed 300-step boundaries. It accepts the same gain used to schedule recovery and supports signed AP. NPC sleep gains two, every other state gains one, capped at 50. The 20/50 recovery guards, standing costs, busy deadlines and the actual return to action still belong to the individual scheduler. Passing a deadline never spends AP, stands a body or replays a decision.
* Each inactive block uses the existing sorted spatial IDs. Bank AP through the step before midnight, clear DNA samples and roll each still dormant body, then include midnight's refill in the next AP range. Repeat for each day while bodies remain dormant. Once all have stirred, further resets have no effect until another action. The remaining grants can be combined. Stirring refreshes population membership and records the **original** midnight and 10–600 step delay. The actor stays down without a ticket. Deferred changes dirty planner inputs.
* The fixed-step clock still checks the roster at refill and midnight boundaries so other systems can read AP, tags and the census immediately. At a refill, an inactive resident below the cap advances its whole block. At midnight, a dormant or tagged resident does the same. The shared cursor makes subsequent visits at that step harmless. Empty and fully capped sites with no daily work can remain behind for days. Detailed actors follow the original midnight, AP and dispatch order. The city does not scan all 10,000 block dictionaries on each tick.

### Randomness and handoff

`abstract_rng` seeds a fresh Godot stream from the ordered tuple of world seed, row-major site ID, canonical interval step, purpose and optional actor ID. Reanimation uses the exact midnight step and the resident ID. Neither visit order nor subdivision of an interval affects the roll or its delay. Detailed reanimation continues to consume the main stream in roster order. With partial coverage, removing distant draws changes seeded HYBRID outcomes relative to Stage 3. Full coverage retains LEGACY parity. Determinism is tested on the recorded engine build.

Detailed blocks implicitly follow the city clock. Demotion stamps the last completed step. A timed request expiring on a boundary releases the block before that step's events. Promotion settles deferred time before ticket admission. Movement closes both inactive intervals against the old occupancy before inserting the arrival. Direct actions at inactive sites settle the block before AP spending. Live mode or radius changes settle the old occupancy and start new intervals. A full reindex retains unchanged intervals. Fixtures replacing occupants directly supply current records at the changed sites.

### Save v6 and fallback

Saves stamp detailed blocks at the city clock and retain inactive cursors, including partially processed intervals. Loading checks every v6 block clock for an integral value from zero through the saved step before replacing the city. Versions 1–5 start all blocks at the saved step, since those versions paid AP and resolved midnight citywide. V1 still derives its step from minutes. HYBRID restores Stage 3 membership history. A wider radius or LEGACY settles previously inactive residents before rebuilding the scheduler. The main RNG retains its saved state. Abstract streams have no mutable state to save.

The [deferred block suite](../tests/deferred_blocks_test.gd) exercises the clock contract, transitions and migration. See the [Stage 4 measurements](world-simulation-baseline.md#stage-4-measurements). Stage 4 introduced no distant actions. Any activity that spends AP, changes recovery mode, tags a target or moves residents must first settle the interval to the event time and preserve ordering with due actions.

## Stage 5 · Neighbourhood actions

In HYBRID, [Neighbourhood](../scripts/neighbourhood.gd) assesses occupied blocks every **15 game minutes** by default. Set `simulation/levels/neighbourhood_interval_minutes` in [project.godot](../project.godot) or `sim.neighbourhood.interval_minutes` on the owner. Values clamp to 10–30 whole minutes. Assessments use multiples of that interval on the absolute game clock. Changing the interval live drops pending work and uses the next boundary. The setting, like the radii, is runtime configuration.

### Timing and ordering

1. [Simulation._clock_step](../scripts/simulation.gd) expires detail requests, increments the clock, handles midnight and grants AP. Collective work then runs before preparing the active batch and checking player recovery. The same steps run on the foreground and sleep paths. Explicit `advance_inactive_block` calls still only settle time. They cannot run decisions or spend AP.
2. [SimulationLevels](../scripts/simulation_levels.gd) snapshots the occupied neighbourhood in map order within the clipped rectangle. At other times only blocks with pending work can run. The owner checks live membership again, closes the block's deferred interval and reads sorted spatial IDs. No decision uses future AP. Busy time prevents a mover acting again in a later block at the same step.
3. A productive block can continue at three-minute spacing within the assessment interval. Mutual close attacks permit one-minute responses. With a builder and at least three available exterior attackers on an otherwise survivor-free street, the block also responds each minute and rotates thirds of the pack against an intact wall. The [comparison runs](world-simulation-baseline.md#stage-5-measurements) showed that one action per interval greatly understated combat and repair work. Repeated, simultaneous swings by a whole pack also kept a builder working too long. Each follow-up reevaluates the actual residents. A move alone schedules no further work. The next assessment replaces all follow-ups.
4. There is no retroactive resolution. The owner commits each action on its actual step. Within a step the interior goes first, followed by the street. In each compartment, standing and treatment precede rotating initiative from a seeded starting index. A successful action imposes the shared cooldown even when its AP cost is zero. A missed attack or failed construction attempt still consumes the normal AP. An exterior attack can remove the last barricade before a different zombie enters on the same step. A zombie that entered must wait before attacking.

### Work and identity

* Pools are temporary views of the same actor dictionaries. Sleeping, busy and down residents can still be targets. Only non-dormant actors past their individual deadlines and recovery guards can work. Builders, toolbox owners, technicians, first aid providers and attackers contribute from their own skills, equipment, supplies and AP. A worker with several capabilities can commit once per round. No group wallets, transfers of ownership, extra inventory or generated NPCs exist.
* The group ranks local threats using current DNA evidence and focuses on reachable standing opponents. Seekers stay separate. Medics with First Aid have priority, with infection and injuries guiding kit use. Technicians sample eligible zombies and require recorded human training before selecting a revival. Brain Rot, power, lab access, syringe consumption and delayed standing remain resolver checks. Death, Headshot, midnight stirring, trust, XP, skill purchases and both skill trees remain individual.
* [Shared AI helpers](../scripts/npc_ai.gd) choose legal shelter approaches, one-hop routes, weapons and bites. The [planner](../scripts/npc_utility/planner.gd) supplies medical eligibility, breach pressure, shelter ingress policy, local revival leads and training without a utility turn. Defenders repair rooms, restore generators and fuel, maintain entrances and dispose of bodies. Hunters follow local sightings, trails, memory or light. Hidden survivors supply no targeting cue. Destruction, five ransacks, ruin and age-dependent structural repair use the same checks as detailed play.
* All proposed commands pass through `_try`, `cost`, `reason` and `execute`. Skill purchases use the planner's existing purchase and `learn` path. Exact HP changes, ammo, reloads, breakage, infection, barricade odds, door costs, Free Running, fort restrictions, movement, dirty mirrors and population updates stay with those transactions. Collective work uses carried supplies. It does not run detailed supply expeditions or generate loot.

### Handoff and save v7

Each block round scopes the resolver's RNG to `abstract_rng(site, clock_step, "neighbourhood")`, restoring the original detailed stream before moving on. Midnight retains its separate actor streams. Ordinary collective attacks, pounding and movement cannot promote their own fights. External interactions and live Scent Trail activation still use the existing detail path. Leaving the neighbourhood cancels pending work. A promoted block stops collective processing immediately, and returning actors use the existing deadline and ticket checks.

Version 7 adds `neighbourhood_work`, a sparse sorted array of [site ID, next absolute step] pairs. The loader checks array shape, unique increasing in-bounds IDs, integral values and whole-minute deadlines in the next 30 steps before replacing the world. It restores only current neighbourhood sites. Pools, roll state, action and round counters are disposable. Versions 1–6 start with no follow-ups and retain their existing migrations. LEGACY ignores collective work and resumes eligible individual tickets. A changed mode or radius cannot replay missed history.

The [neighbourhood suite](../tests/neighbourhood_test.gd) checks legality, conservation, recovery, timing and continuation. The [paired scenarios](../tests/neighbourhood_comparison.gd) measure outcomes against detailed AI. Shelter attacks, movement, AP expenditure and the survival of defenders still differ. Long campaigns, crowded blocks and overlapping calls need additional evidence.

## Stage 6 · Strategic suburbs

Set `simulation/levels/mode` to `HYBRID` to enable all three levels. In [project.godot](../project.godot), `simulation/levels/strategic_interval_minutes` defaults to **120**. The setting and `sim.strategic.interval_minutes` accept 60–180 whole game minutes. Changing the interval on the owner clears outstanding strategic work and recalculates assessment times. Settings remain external to saves.

### Geography and statistics

[SuburbIndex](../scripts/suburb_index.gd) assigns a dense region ID in order of first occurrence. Original Malton uses the actual `suburb` strings on the imported blocks. The 100 labels include every block of the original city. Generated cities share [World.district_name](../scripts/world_builder.gd) with the map builder. Only real cells populate the 10×10 districts, so a 23×11 city has areas 100, 100, 30, 10, 10 and 3. The sandbox stays one region. Map generation, its RNG and population presets are unchanged.

Each region indexes its blocks, buildings, public resource landmarks, directed border destinations and occupied NPC sites. Borders come from eight-way navigation, including legal corner steps and fort restrictions. Reindexing rebuilds occupied sites. The normal relocation path maintains the two affected entries, including both records moved by fort disposal. Only a committed walk counts as migration. The regional arrival and departure counters cover all levels since the geography index was built. The strategic benchmark counts only walks committed during strategic work. These are diagnostic event counts, so reloading or rebuilding geography resets them without changing future decisions.

Call `sim.suburb_statistics(site)` on the live owner for a snapshot of the **whole** suburb containing that block. LEGACY and invalid sites return an empty dictionary. The query reads only the indexed region and computes changing values at read time. This keeps fuel expiration, newly painted markers, deaths and player actions current without a second set of mutable building and population totals.

* The seven registry buckets exclude the player. Seekers overlap standing zombies. Zombie pressure counts standing non-seekers. Occupied shelters count building blocks containing standing survivor NPCs. Viable shelters count undamaged buildings within the normal human entry limit. Threat and actual access checks still apply to each traveller.
* Infrastructure includes building types, public resource sites, installations, live power, total barricade strength, barricaded sites, ransacked sites, ruins, labs, powered labs and revive markers. Technician count covers standing survivors with Lab Experience. Revival capacity counts their actual syringes. Neither figure guarantees a legal injection, staff presence at a particular clinic, or immediate AP.
* The census is a diagnostic view. An NPC cannot query it to find survivors, staffing, the player or changes to unseen shelters.

### Scheduling and settlement

The [strategic scheduler](../scripts/strategic.gd) spreads region IDs across the period. Region `i` is due at minute `floor(i × period / region_count)` modulo the period. The phase table is deterministic across saves. Only whole minutes check a phase bucket and the sparse follow-up list. Each assessment snapshots just its occupied strategic sites. Empty regions need no actor work. Actual processing is in sorted site order and checks live membership again. Stage 4's half-hour refill and midnight checks still visit the roster.

The owner expires activations, increments time, handles midnight, pays AP, runs strategic work, runs neighbourhood work, then prepares active turns and checks recovery. The [shared collective resolver](../scripts/collective_actions.gd) settles deferred time, forms the two compartment pools and commits the same commands used in Stage 5. Strategic rolls use a separate stream keyed by world seed, site, step and purpose. The owner restores the detailed stream after each block. Within the first 15 minutes of an assessment, productive sites can continue at the shared one- or three-minute spacing. A walk alone schedules no extra round. This bounds work at a busy shelter while allowing an actual breach, treatment or repair sequence to progress.

Every effect lands immediately on a persistent actor, item or block. There are no future damage estimates, delayed population transfers or encounters to generate. AP and cooldowns prevent duplicate actions even if an arrival is present in a later pool. A promotion cancels pending strategic work. Active promotion also settles deferred time and restores individual tickets. A call or Scent Trail can promote a block during a collective round, ending further collective actions there. Observers, including remote queries, see already committed changes. No skipped actions are replayed on entry.

### Travel and knowledge

* Survivors treat injuries, defend and maintain shelters, use known clinics and visible revive points, and prefer safe entrances in sight. When safe they can use the existing supply observations, item needs, site scoring and round-trip logic. Searches use the normal loot tables, store choice, inventory and encumbrance rules. A displaced survivor can follow remembered shelter quality or head for a public hospital, police or fire station, mall, factory, warehouse or auto repair site in this or an adjacent suburb. Static geography supplies only a direction. Access, danger, stock conditions and patient presence must be learned locally. Disguised NecroTech buildings are excluded from the public landmark list.
* Hostile zombies use reachable prey, ordinary calls, live contact trails, unexpired memory and local light. They investigate visible barricades and accessible buildings, damage infrastructure when able and temporarily avoid cleared rooms and inaccessible entrances. A trained zombie can use the real groan or bellow transaction with prey present. The existing hearing and response ranges apply. Seekers use the separate revival policy and remembered markers and clinics.
* When local leads run out, a seeded choice shared by the suburb for this assessment weights neighbouring suburbs by usable border cells and public landmarks. A group can converge on the same destination. Only eligible actors actually move. Each keeps its own route and goal, with `npc_signal` set to `explore` for this travel. New local evidence takes priority. [AI.go](../scripts/npc_ai.gd) follows directed routes one command at a time. Entry, exit, Free Running, movement discounts, infection, doors, gates, actual AP spending and cooldowns remain resolver decisions. Each successful border step updates occupancy immediately. No reservation reduces the source population in advance.

### Save v8 and verification

Save v8 adds `strategic_work`, separate from neighbourhood deadlines. Both use sorted unique pairs of block ID and absolute due step. The loader checks shape, integral values, bounds and a future whole-minute deadline within 30 steps before replacing the live world. Each queue restores only sites in its own level. Versions 1–7 retain their previous migrations and start without strategic follow-ups. Current routes, leads, stock, AP and next-think times already travel with the actor. LEGACY ignores both queues and resumes detailed scheduling. A live mode switch settles elapsed time and rebuilds membership.

The [strategic tests](../tests/strategic_test.gd) cover migration, information boundaries, real resource use, three-week conservation and save continuation. See [measurements](world-simulation-baseline.md#stage-6-measurements) for costs and differences from Stage 0. Detailed and strategic populations can evolve differently. In particular, exhausted groups can share a direction, and a walker can wait most of a period for another move. Longer Malton campaigns and dense late-game calls still need balance and performance evidence.

## Stage 7 · Changing suburb conditions

### Reading suburb conditions

On the HYBRID simulation owner, `sim.suburb_statistics(site)` returns a fresh dictionary for the whole suburb. The [headless report](../tests/suburb_report.gd) prints every suburb and a city summary, verifies the seven population buckets and checks that arrivals balance departures. See [reproduction](world-simulation-baseline.md#stage-7-measurements). The same query covers all three detail levels. It runs only on request, consumes no RNG and never supplies information to actors, UI or rest snapshots. The bands have no quotas and trigger no events.

[SuburbIndex](../scripts/suburb_index.gd) derives two independent measurements. A structurally intact suburb can already be dangerous. A ruined suburb can be quiet for days.

* **Structural condition** is one minus the fraction of ruined building blocks, counting ransacked rooms at half weight. No buildings means no damage. `repair_ap` sums current individual repair prices, including complete days since each ruin. Time alone changes debt without changing the structural score.
* **Immediate danger** uses standing non-seeking zombie NPCs, adding one per occupied survivor building with a hostile inside and one per such building with a hostile on its street. Divide that pressure by pressure plus standing survivor NPCs. A zero denominator gives zero danger. The extra weight identifies direct contact and sieges. Raw `zombie_pressure` still counts each hostile once. The NPC census excludes the player, dormant bodies, downed and revivifying people from the standing totals. Seekers remain in the zombie census.
* **Shelter and services** require an undamaged interior free of hostiles and either a clear ground entrance through VSB or a usable adjacent `npc_entry` with a clear street and interior and a legal Free Running connection. An accessible safehouse also has a barricade or closed doors. A held safehouse has a standing survivor inside. The report counts accessible VSB entrances, connected refuges, heavy walls, functional public resources and labs, including the powered subset. A functional hospital or lab is reachable for ordinary use. Powered services, staff, inventory and legal treatment still have separate requirements. The original `viable_shelters` count remains a simple damage and entry-limit test.
* **Workforce** counts standing survivors with Construction and the overlapping subsets carrying toolboxes and trained in Free Running. Ransackers are standing non-seekers with Ransack. These counts explain which jobs are possible. A qualified actor may be resting, far from the job or unable to afford it.
* **Recent events** count distinct blocks per category over the last six game hours, excluding the lower boundary. Successful repairs and builds reaching strength 10 are gains. Zombie breaches of the last barricade and currently ruined buildings lost in that window are losses. Recent pounding includes unsuccessful attempts. These are limited observations of recent activity. Repeated hits on one building cannot count as many separate sieges.

The following thresholds are initial balance choices. Apply the first matching row. A different mix of circumstances can give the same colour, so compare the underlying measurements as well.

| Classification | Conditions |
| --- | --- |
| GREY | No standing survivors or hostile zombies, or condition at most 0.35 with no held refuge and at most one survivor or hostile per ten buildings combined. |
| RED | Danger at least 0.60, or danger at least 0.50 with no held refuge. |
| ORANGE | Danger at least 0.35, condition below 0.50 or more recent losses than gains. |
| GREEN | Condition at least 0.80, danger at most 0.20, a held refuge, no invaded survivor building and at least as many recently secured sites as pounded sites. If the suburb has resource buildings, at least half must be functional and there must be a powered resource or an accessible VSB entrance. |
| YELLOW | Remaining cases, including intact suburbs with little secured shelter or limited services. |

### Local work and movement

Both inactive schedulers now use [collective decisions](../scripts/collective_actions.gd) for local pursuit, calls, exploration, service trips and recovery. The strategic scheduler still supplies longer journeys towards remembered shelters, public landmarks and neighbouring suburbs. The neighbourhood can continue a trip through a change of level. Assessment timing, deferred AP, scoped RNG, promotion, individual ownership and ACTIVE utility planning are unchanged.

* Builders use the existing [shelter target](../scripts/npc_utility/planner.gd) and shared block assignments. Collective builders check both directions of a proposed roof trip, avoid hostile streets, leave gatehouses at VSB and check for non-runners inside and at the door. Entrances stay capped at strength 10. A refuge can go toward 21 only with a confirmed strength-10 entry. A broken route halts further heavy work. Existing walls remain physical obstacles until an actual action changes them.
* [Shelter work](../scripts/shelter_work.gd) lets a rested constructor cross to a weak designated entrance and use the normal supply return route. A local search can yield to this job. Actual barricade attempts still roll for success and interference. A quiet, healthy survivor can investigate visible damage within one block, favouring designated entrances, hospitals, recognisable labs and other resource sites. Choosing structural work requires Construction, a toolbox, a travel margin over the repair price and a plan for darkness. An unlit dark ruin calls for carried generator and fuel on an approach. A worker already inside can use installed equipment. The resolver checks standing zombies, power, skills and the full current cost at commit. A wall, hidden occupant, AP shortage or lack of supplies can defeat the attempt.
* Technicians can leave shelter to service an observed revive marker. The usual search, DNA, syringe, Brain Rot and standing checks apply. The collective policy cannot identify a disguised lab by its census or direct a traveller to unseen repair work. Builders and trained technicians in the neighbourhood can use the existing supply policy. Strategic survivors retain general supply trips.
* Hostile zombies follow contact trails, visible prey, live leads and light. A visible wall with other attackers attracts more attention than an unattended wall. Actual groans and bellows use the existing hearing rules. Inside, prey takes priority over generator destruction, five ransacks and ruin. A cleared site or locked door exhausts a lead for 90 neighbourhood minutes or two strategic intervals. New evidence can override avoidance. With no better target, hunters disperse by paid moves. Seekers use the separate treatment policy.

### Save v9 and fallback

Both modes record three optional minute stamps in the affected block dictionary, `last_secured`, `last_breach` and `last_repaired`. The loader validates present stamps as integers from zero to the saved minute before replacing the world. Versions 1–8 use existing pounding and ruin evidence and start with no reconstructed history for the three new events. The v8 queues, actor routes, return goals, AP, inventory, `npc_entry` and `npc_ingress` already carry everything needed to resume work. No colour, census, extra resident or future repair is serialized. LEGACY remains the default and runs the original citywide planner. As before, migration counters reset on geography rebuild.

### Starting experience experiment

The [balance investigation](starting-xp-balance.md) keeps all opening changes in a [headless trial subclass](../tests/starting_xp_trial.gd). It samples the generated survivor roster using a separate seeded stream and leaves the world RNG, player and original zombies alone. XP recipients choose and buy skills through the regular planner and transaction. A separate zero-grant test changes the requested skill. Only explicit supply controls add equipment. The [controlled reclamation fixture](../tests/starting_xp_reclamation.gd) gives both modes the same initial damage.

Both modes use a separate, read-only suburb index for the trial census. The trial distinguishes human earnings, first-life earnings, grants, purchases and current standing staff. A connected pair in this study requires an occupied protected building above VSB and a clear, usable designated entry at exactly VSB. This is stricter than the general connected-refuge count. Repeated pairs use the same two block IDs on successive days.

Starting XP improved early construction but left large revive queues. No grant, training override, supply change or extra world report ships in the player path. LEGACY remains the default. There is no additional migration or saved experiment state.

### Staggered experience and service tests

The [second balance study](experienced-city-balance.md) extends the [trial subclass](../tests/experienced_city_trial.gd). For the mixed opening it shuffles each original side independently, prices each preferred skill and calls `learn` before advancing the game. Half receive no purchases, a quarter three and a quarter eight. This makes dormant NPCs eligible for historical training without waking them. The free skill still counts towards displayed level. The test ledger distinguishes historical spend from subsequent earnings and excludes historical purchases from reported action counts.

Test-only variants isolate survivor training, strategic pursuit of a lone zombie, healing a recently damaged zombie with an actual first aid kit, keeping a DNA extractor and travelling to remembered markers. Equipment, AP, DNA, damage, route and revival transactions use the game rules. Observations of hidden seeker preferences and city totals never choose a route. The existing differences between seeker memory and technician vision, together with unprotected extractors, restrict service. More injections did not consistently mean shorter queues. These experiments change no runtime policy, fallback, player information or save format.

## Stage 8 · Coordinated world events

### Membership and evidence

[WorldEventManager](../scripts/world_event_manager.gd) belongs to the live simulation owner. Read `sim.world_events.event_for(npc_id)` for the current assignment or `sim.world_events.data()` for a detached snapshot. A [world event](../scripts/world_event.gd) retains its increasing ID through changes of type, an ordered participant list, current block of the lowest surviving ID, objective block, start and next update steps, phase, minimum headcount, expiry step and up to 16 recent history entries. Each entry records step, type, anchor block, objective, reason and optional actor. The anchor locates a spread-out group. Each member's exact block and compartment always come from the actor. No group has an AP pool, inventory, combat strength or independent population.

The two inactive schedulers offer ready residents from the same compartment to [event planning](../scripts/world_event_plans.gd). Ordinary groups need at least two available NPCs. Roaming starts with at least three hunters. Actor zero, bodies, seekers, recovering and unavailable workers cannot fill those places. Survivor volunteers must have more than eight AP, no ongoing supply trip and no preference to return to undeath. An exclusive reverse index prevents double recruitment. Other residents can still defend, treat or attack through their normal decisions. Death and injection release the affected ID immediately, even if that character will stand before the next review. Falling below the minimum releases the rest. The population audit checks both directions of membership, order, life states, location and scheduled updates.

| Activity | What the participants can do |
| --- | --- |
| Roaming horde | Follow seen prey, local evidence or a shared suburb route. An isolated district can supply a seeded adjacent step. Each hunter pays for its own movement. |
| Feeding Groan and Bellow | [Extended rules](../scripts/extended_rules.gd) pass the actual listeners at six or ten blocks. A single eligible responder suffices. Each keeps its normal 90-minute lead, wake, pursuit and detail rules. A new destination can draw a listener away. Flare, gesture, Scent Trail and radio retain their own existing rules. |
| Building siege | Investigate visible light and barricades, pound the actual wall, use Memories of Life at a locked door, fight reachable defenders, damage equipment and ransack. |
| Mall siege | Work on one section at a time. A cleared section can lead to an adjacent intact section of the same named interior. Ordinary movement, independent walls, defenders and room damage apply. |
| Horde dispersal | Leave a ruin, exhausted lead or inaccessible door by individual legal ground moves. A dispersing hunter leaves the group upon departure. |
| Reclamation | A worker with a credible local repair target can bring help. The existing shelter policy checks tools, repair debt, darkness, access and visible danger. Resistance can stop work after entry. |
| Safehouse | Enter a shelter or organize an existing workforce around a weak or threatened entrance. Existing maintenance decisions handle doors, VSB access, roof connections, upgrades and supplies. |
| NecroTech restoration | Recognized damage or missing power can attract repair and equipment carriers. A disguised office gives no lab lead. An intact powered lab can become a maintained shelter. |
| Revive point | A technician can take an escort to an observed marker. The patient stays independent. Ordinary DNA, injector, Brain Rot and standing rules govern treatment. A lost marker or exhausted service opportunity can end the trip. |
| Evacuation and migration | Groups under severe pressure can choose a common retreat. Exposed survivors can also walk toward a local refuge, remembered shelter or public destination. New danger, wounds, AP or a blocked entrance can break the trip. |

### Scheduling and interruption

After time settlement and before the ordinary strategic site snapshot, the manager processes only the due bucket in event ID order. Every 15 game minutes a live assignment can request a round at each strategic site with an available participant. These requests share the sorted site list with normal assessments. Existing pending work takes priority and duplicate sites collapse. Both sides at an encounter get the usual local resolver. The neighbourhood keeps its configured cadence. Ordinary block work can also advance events between reviews. Assignments expire after six hours, or at the call deadline for convergence. These are initial scheduling choices. Expiry releases the participants without resolving an outcome.

Guidance runs inside [collective work](../scripts/collective_actions.gd). Trips use [AI.go](../scripts/npc_ai.gd) with directed paths, actual entry and exit, Free Running and individual costs. Combat, treatment, construction, power, standing and training continue through the shared action paths and block RNG. A successful move can split a group at a level boundary. Busy times and membership checks still apply if another site is due on the same step.

The first active member marks the event detailed. Existing materialization and relocation admit the real occupants to the individual scheduler. The utility AI has full control there. Members elsewhere can still act at their own level. A pursuit or another combat can prolong detail after the player departs. The manager tracks actual movement and losses and reviews the objective again when detail ends. All damage, AP, equipment transfers, supplies, compartments and block changes are already committed on the same records. Resumption has no encounter snapshot to restore and no backlog of missed attacks. A failed expedition can leave damage unrepaired.

### Save v10 and fallback

Both modes write `world_events` containing the ID sequence and live records. The loader validates incoming records against the incoming geography, roster, lifecycle, ordered unique assignments, history and deadlines before replacing the world. It rebuilds member and due indexes and reconciles phases against the configured radii. Versions 1–9 retain their previous migrations and start with no inferred assignments. A new city resets the manager. LEGACY remains the default. Loading or switching into LEGACY discards assignments while preserving committed changes and the sequence. Returning to HYBRID can form fresh groups. Diagnostic counts of starts, transitions and endings reset on load.

See the [event tests](../tests/world_events_test.gd) and [measurements](world-simulation-baseline.md#stage-8-measurements) for controlled outcomes and limits. Long-term event frequency, pressure on busy sites and repeated calls still need balance evidence.

## Stage 9 · Deadline-aware advancement

The city still measures time in integer tenths of a game minute. [Simulation](../scripts/simulation.gd) uses the same advance policy for ordinary play, budgeted catch-up, worker recovery and exact test steps. Each iteration stops at the earliest deadline or the caller's limit. Only the **open interval** before that stop can be skipped. The clock and minute move to the last completed step, then the original `_clock_step()` handles the stop. This preserves the timestamp used when a timed activation hands a block back. No command, roll, observation or intermediate movement is estimated.

### Where deadlines come from

| Source | How it bounds a jump |
| --- | --- |
| [NPC tickets](../scripts/npc_utility/scheduler.gd) | A sorted array of absolute steps has one entry per nonempty bucket. Adding, replacing, taking, cancelling or clearing tickets updates it. Buckets retain exact equality, sorted IDs and cursor rotation. Tickets already cover offline recovery, standing, busy retries, reactions and normal utility decisions. |
| Player | Stop at action recovery rounded up to a step, the downed player's ready minute, the rest timeout or the next tick if already eligible to wake. Every refill and action can also change speed or end recovery. |
| Shared calendar | Always stop at the next 300-step AP grant and midnight. Identity, debt, doubled NPC sleep gains, DNA resets, dormant rolls and managed invalidation continue through the existing detailed and [deferred](#stage-4--deferred-block-time) paths. |
| HYBRID membership | The next detail expiry can occur between whole minutes. All membership changes, promotions and cancellations take effect on the owner. |
| Collective work | [Neighbourhood](../scripts/neighbourhood.gd) uses its next absolute interval. [Strategic](../scripts/strategic.gd) searches the ordered region offsets for the next phase, wrapping to phase zero. Both consult live short follow-ups. Empty assessments can cost a stop. |
| [World events](../scripts/world_event_manager.gd) | The earliest review bucket covers group travel and expiration, even between assessments. A previously released group can leave one harmless stop. Other movement remains attached to individual or collective deadlines. |

After expiry, the handler increments time, runs midnight, grants AP, reviews events, resolves strategic then neighbourhood work, dispatches active tickets and checks for completion. It reads the deadlines again after each stop. A newly admitted resident, earlier wake or new assignment can therefore shorten the next jump. Power, repair cost, scent, memory, hostility, speech and other absolute comparisons still use the clock at the next read. New mechanics that independently change state at a future time must bound the jump.

### Recovery and ownership

The wall-time adapter accounts for a whole interval at each constant rate, subtracting integer steps to avoid rounding differences between clock modes. On a speed change, only the remaining wall time gets the new rate. Budgeted recovery discards deferred time on wake. Uninterrupted slices return unused time. The logical step cap includes skipped steps, which [counters](../scripts/performance_counters.gd) also report separately. Stop and time-budget checks surround dispatches. A single busy dispatch can exceed the budget.

Local utility AI stays active through rest and sleep. Contact, injury, revival and audible danger use the original rest interruption checks inside the resolver. Repeated injuries and breaches alone leave a sleeper asleep. A downed sleeper can reach full AP before standing readiness and still wait until readiness or timeout. Explicit Wake and Escape join the worker before cancellation.

[SleepSimulation](../scripts/sleep_simulation.gd) retains exclusive live ownership, the 8 ms work budget and the original 1 ms idle wait. Batching idle time into longer waits increased process CPU in the rendered trial. The worker skips within elapsed time already available, including backlog. The mutex protects progress, copied views, messages, effects and counters. [Classic status](../scripts/interface.gd) takes the displayed identity and world title from that publication. The rest view also copies the mutable visit history. The UI joins before inspecting or saving live state.

### Configuration and persistence

* In [project.godot](../project.godot), `simulation/clock/deadline_aware` defaults to true for both level modes. Set it to false to dispatch every step. Combining that with LEGACY and standard sleep selects the citywide reference. The per-tick profiler and synthetic stress fixtures select fixed steps where they inject or sample every tick.
* `simulation/clock/accelerated_sleep` defaults to false. Enabling it targets 64× sleep. Standard sleep and death recovery retain 32× and ordinary rest retains 8×. These are pacing targets. A busy city can run slower. Both clock settings are also available on the simulation owner before advancing.
* Save v10 is unchanged. The index derives from actor tickets. Existing work queues, event records, detail history and clock fractions already supply the rest. No new migration is needed. As before, a load ends player recovery and restores NPC recovery. See the [paired tests](../tests/deadline_clock_test.gd), [worker comparison](../tests/threaded_sleep_test.gd) and [measurements](world-simulation-baseline.md#stage-9-measurements).

## Implemented architecture

Stages 3, 5 and 6 implement decisions at all three levels. Stage 4 supplies time advancement to both inactive levels.

| Level | Intended responsibility | Constraint |
| --- | --- | --- |
| Active individual | Resolve detailed local NPC decisions and interactions using the existing utility AI. | Use current actors, exact surroundings and authoritative action rules. |
| Abstract neighbourhood | Reduce the cost of activity outside detailed play while retaining local population and building changes. | Every change must reconcile with specific existing actors, items and blocks. |
| Strategic city | Advance citywide conditions and account for movement and effects across neighbourhoods. | Preserve the finite roster, chronological dependencies and the information available to each observer. |

Keep LEGACY available as a reference and fallback.

## Rules every stage must preserve

| Area | Required behaviour |
| --- | --- |
| Identity and population | Account for each NPC exactly once. Never spawn encounter replacements. Preserve stable IDs, names, occupations, original form, preferences, skills, AP, XP, relationships, inventory ownership and memory. |
| Life cycle | Count standing humans, standing zombies, dormant bodies, other down undead and revivifying humans separately. A zombie seeking treatment is still a zombie. Preserve reanimation, Headshot, stand costs, revival and Brain Rot rules. |
| World | Keep persistent block state, including compartments, barricade damage, doors, ruins and repair age, generators and fuel, radio, graffiti, revive points and complex identities. Preserve Original Malton, generated maps, sandbox and difficulty presets. |
| Gameplay | Reuse the current AP economy, cooldowns, combat, healing, searching, equipment, movement, Free Running, fort access and special-building rules. Preserve character behaviour, atmosphere, narration and player-visible feedback. |
| Information | Preserve local perception, stale observations, targeting order and the explicit reach of signals, scent, DNA, NecroNet, phones and radio. Cross-boundary effects must reach the right existing actors. |
| Time and ownership | Maintain deterministic seeded outcomes and one authoritative writer. Preserve ordering at shared deadlines, recovery interruptions and handoff to the UI. Worker timing must never determine action order or RNG draws. |
| Persistence | Preserve existing saves and slot previews. If a stage adds authoritative state that cannot be reconstructed, document and test an explicit migration from older versions. |

The overhaul excludes UI and art redesign, unrelated survival mechanics, environmental disasters, hunger, generic bandits, scripted faction wars and supernatural abilities.

## Stage 0 decisions and evidence

* **Keep the current simulation as the reference.** The benchmark invokes [Simulation](../scripts/simulation.gd) and the real [gameplay interface](../scripts/interface.gd). No gameplay switch, new save field or migration was needed.
* **Separate CPU cost from elapsed time.** NPC turns and their nested actions accounted for 91.7–92.3% of measured advance time across six day runs. AP sweeps accounted for 0.45–0.51%. Profile the work inside turns before choosing an optimization. Compare uncapped throughput and paced play independently.
* **Preserve existing identity and ordering assumptions.** Actor IDs currently index the roster. Ordered occupancy, targeting, scheduler rotation, planner memory, saves and managed mirrors depend on that mapping. Keep it intact until a later stage explicitly addresses those dependencies.
* **Treat derived state as rebuildable.** The spatial index, schedule, navigation cache, managed mirrors and UI copies depend on authoritative records. Any later change in membership must account for invalidation and reconstruction on load.

## Stage 10 · Validation and default decision

[Comparison report](world-simulation-comparison.md) · [Measurements](world-simulation-baseline.md#stage-10-measurements) · [Checkpoint tables](../reports/world-simulation-stage-10-checkpoints.md)

**Retain LEGACY, the deadline-aware clock and 32× sleep.** HYBRID materially reduces uncapped opening-day work. Sustained supply, medical recovery and territorial reversals remain unresolved, and the rendered samples include longer stalls. Switching the project mode back to LEGACY restores citywide individual turns and releases HYBRID assignments as before. The fixed clock remains selectable. No runtime, default, rule, data format or save migration changed at this stage.

The [campaign harness](../tests/world_simulation_campaign.gd) extends the existing cohort ledger on an isolated simulation. Each process owns one world. Movement and lifecycle hooks observe authoritative actions. At daily checkpoints a separate [suburb index](../scripts/suburb_index.gd) computes the existing diagnostics for both modes, including LEGACY where gameplay has no strategic index. A per-suburb history in the harness measures losses and recoveries. Neither that history nor the aggregate census enters planning, player knowledge or saves. The [summary tool](../tools/summarize_world_simulation.mjs) inspects the final saves offline and checks paired openings, accounting, workload parity against the benchmark and the Stage 0 and 9 controls. Process CPU, frame intervals and sleep pacing use the separate original benchmark.

The [adversarial tests](../tests/world_simulation_validation_test.gd) include direct loads of both v3 fixtures, older-schema variants, v10 reload and split continuation in each mode. The pre-existing upgrade for records lacking sex can replace NPC names while retaining IDs. This historical identity issue and the absence of original v1/v2 captures limit the compatibility claim. No migration policy was changed.

Future default reviews should require repeatable roster, reward, observation and save checks, acceptable rendered stalls on more than one workload, and viable progression, medical service and reversals for both sides across longer full-size campaigns. Exact RNG and action equality apply to repeats and equivalent presentations within a mode. Different scheduling across modes requires controlled rules checks and per-seed outcomes. A low iteration count or a favourable individual census cannot establish balance.

## Stage 10 follow-up · Survivor decisions

The [survivor investigation](world-simulation-survivors.md) separates the opportunity to act from the action itself. Active HYBRID uses the individual utility planner. Neighbourhood and strategic work share the collective survivor routine. A shorter interval can advance an existing fight or medical trip, but cannot select a missing task. The shared purchase, building and injection transactions succeeded in controlled trials. Keep those rules and the single clock owner. Keep LEGACY as the default and comparison.

Only the headless harness changed. The optional diagnostic city observes commands and purchases and checks its saves against Stage 10. A separate fixture varies distance, equipment, threat, funding and schedule. These counters never enter NPC knowledge, play or saves. There is no new configuration, saved field or migration. The proposed work on safety, supplies, contact, shelter and service remains unimplemented.

## Phase II · B0 behaviour reference

[Behaviour design](npc-behaviour-design.md) · [Measurements](npc-behaviour-baseline.md)

The simulation instance reads `simulation/npc/behaviour_policy` independently of `simulation/levels/mode`. ORIGINAL remains the fallback. REVISED currently executes the identical Stage 10 path. Keep LEGACY for citywide individual turns. Policy is a runtime setting with no v10 migration. The [headless observer](../tests/npc_behaviour_diagnostic.gd) reads eligible workers, authoritative transactions and recovery boundaries on the owner. Its per-ID records and per-group counters are absent from the game, memory and saves. The ordinary timing harness selects policy without installing the observer. Revised planning and scheduling are deferred.

## Phase II · B1 field safety

Under REVISED, [shared field decisions](npc-behaviour-design.md#b1--revised-only) budget a local outing and withdrawal in both planners. NPC gifts, requests and capacity cleanup consult the donor's equipment needs. The same owner still commits each movement, extraction, treatment and item transfer. Levels, clock, deadlines, random streams and player controls retain their existing rules. An optional validated actor field carries a job block or pending retreat through v10 saves and level changes. Older records start without a job. No migration is required. Use ORIGINAL for the B0 decisions and LEGACY for the default detailed simulation.

## Phase II · B2 session continuation

Under REVISED the [AP planner](npc-behaviour-design.md#b2--ap-sessions-under-revised) keeps bounded work intentions across individual and collective turns. A productive walk can now request work for that actor at the destination, even beyond the strategic 15-minute window. The single deadline clock checks a sparse queue. After regular collective work it groups outstanding invitees by current block and calls the current owner's resolver with restricted worker eligibility. Ordinary rounds, cooldowns, promotion, death and recovery can supersede the invitation. Existing assessment intervals, action gates, RNG scopes and player rules remain in place.

The new optional v10 actor record includes the absolute continuation deadline. Reload validates the record and rebuilds the index. No mandatory migration or second queue in the save. ORIGINAL discards the extension on load and retains Stage 10 dispatch. LEGACY remains the default. The [measurements](world-simulation-baseline.md#b2-measurements) compare both policies independently in each mode.

## Phase II · B3 survivor combat

Under REVISED, [survivor expeditions](npc-behaviour-design.md#b3--survivor-combat-expeditions-under-revised) use the same readiness, local observation, AP and withdrawal checks across all three owners. Shelter preparation and equipment searches use real inventory. A single observed zombie can prompt a short trip from an intact shelter. A marker, crowd or lost lead rules it out. The owner rechecks each turn. Only the existing resolver can equip, reload, move, spend AP, roll an attack or award XP. Collective continuations use B2's restricted invitations and site RNG. No extra global pass or change to zombie behaviour.

The optional v10 job now permits a combat objective and a count of up to five attacks. Earlier jobs need no migration. ORIGINAL still drops the optional job. Simulation level and behaviour policy remain independent. Keep LEGACY and ORIGINAL as defaults. See the [B3 measurements](world-simulation-baseline.md#b3-measurements) for the cost and survival trade-offs.

## Phase II · B4 proactive first aid

The [B4 decisions](npc-behaviour-design.md#b4--proactive-first-aid-under-revised) share local triage, kit stocking and short treatment outings across all three owners. A separate `simulation/npc/whack_n_fak` switch controls the single attack and conditional heal experiment within REVISED. Ordinary first aid, infection, combat and progression remain resolver transactions. The optional v10 sortie admits three additional phases with checked strike counts. No migration, extra dispatch pass, population change or new clock. LEGACY and ORIGINAL remain the defaults. See the [paired results](world-simulation-baseline.md#b4-measurements).

## Phase II · B5 NecroTech progression and supplies

Under REVISED, [shared professional decisions](npc-behaviour-design.md#b5--necrotech-under-revised) use visible sampling opportunities, sheltered training, clinic memory and repeated supply attempts. An assistant can spend a remaining collective invitation on training after returning. The three runtime stock settings and bounded initial lab deadline change decisions on ordinary turns. They add no city sweep, RNG stream or inventory writer. Search, manufacture, equipment disposal, skill costs and patient eligibility use the existing transactions. Reuse the v10 objectives and deadlines with no migration. LEGACY and ORIGINAL remain the defaults. [Measurements](world-simulation-baseline.md#b5-measurements) cover progression, shortages and CPU. Proactive revive-point travel remains deferred.

## Phase II · B6 revival expeditions

Under REVISED, [marker service](npc-behaviour-design.md#b6--revival-expeditions-under-revised) uses a technician's own public landmarks and bounded observations. Both collective levels share the detailed planner's trip decisions. The same owner checks directed routes and return AP, reassesses the street and commits ordinary extraction, injection and withdrawal commands. Existing local group recruitment and solo work are mutually exclusive. A revived NPC can use the sparse arrival queue to stand and seek cover. A downed patient's deadline is derived on load and handoff. No new global clock, remote utility pass or census input.

The landmark cache tracks geography and graffiti. On each existing observation a trained worker separately updates visible queues among at most eight known markers. A newly loaded cache and a warm cache now yield the same service observations. The optional v10 `remaining_demand` records the last count when a visit ended below peak demand. Older records fall back to the stored count. No migration is required. ORIGINAL remains the policy fallback and LEGACY the default mode. See [B6 measurements](world-simulation-baseline.md#b6-measurements) for scope and limits.

## Phase II · B7 adaptive progression

Under REVISED, [survivor training](npc-behaviour-design.md#b7--adaptive-progression-under-revised) uses a common deterministic scorer across individual and collective turns. It reads current capabilities, visible peers and local opportunities. The owner still commits one legal transaction at a time. A funded return may use an unspent invitation under the existing v10 return objective, including after reload. No new writer, distant utility pass, migration or policy setting. ORIGINAL keeps Stage 10 decisions, including both skill trees and their shared XP. The defaults remain LEGACY and ORIGINAL. See [measurements](world-simulation-baseline.md#b7-measurements).

## Phase II · B8 shelter defence and recovery

The [REVISED shelter decisions](npc-behaviour-design.md#b8--shelter-defence-and-recovery-under-revised) share local repair, threat and maintenance checks across all three levels. Use B2 supply and reinforcement invitations for real workers. The owner rechecks the room, doors and two-way roof connection before heavy work. Prepared utility offers cannot independently commit another wall or assign the final entrance. Neither the analysis of wall lifetime nor the suburb classifications feed back into decisions.

The same v10 actors, blocks, objectives and AP deadlines persist. No migration, new clock, independent action writer or player rule change. Keep LEGACY and ORIGINAL as defaults. See [measurements](world-simulation-baseline.md#b8-measurements).

## Phase II · B8 balance follow-up

The [B8 balance changes](npc-behaviour-design.md#b8-balance--survivor-cooperation-under-revised) share local aid, supply handoffs, reserve checks and retreat across detailed and collective REVISED turns. Only the owner commits actions. Optional travelling work parties recruit the lead and one partner from the ready pool, leaving ongoing work alone. Use existing B2 intentions, event memberships, spatial observations and cooldowns. A successful shared pipe dispatch can store an optional validated origin minute `last_pipe_trip`. Missing means no notice in v10 or older saves. No schema bump or migration.

LEGACY and ORIGINAL remain the defaults. The [interval sensitivity tests](npc-behaviour-baseline.md#b8-balance-measurements) change only a fixture. Neither global timing, player mechanics, zombie policy nor the rules for going offline have changed. The proposals for addressing distant wall loss are unimplemented.

## Phase II · B9 zombie sessions

The [B9 policy](npc-behaviour-design.md#b9--zombie-sessions-and-strategic-follow-up-under-revised) shares pursuit costs, local evidence and stalled siege observations between detailed and collective choices. REVISED uses a single additional local invitation for strategic work. Eligible opponents can respond to supplementary contact, including across a wall under construction or attack. The responder set derives from the original tickets only. Ordinary work still runs first. Keep the phase window, site RNG, rotation, action validator and single clock owner. No extra detailed planning runs for distant residents.

Optional v10 actor data adds a bounded siege observation and one local objective in the existing AP session. No migration or configuration change. ORIGINAL ignores the observation and drops pending jobs. [The paired runs](npc-behaviour-baseline.md#b9-measurements) show faster contact on both sides and severe late losses on both small LEGACY maps. Keep REVISED experimental.

## Questions reserved for later stages

The [balance plan](world-simulation-balance.md) records proposed tests for strategic scheduling and long-term balance. A distant NPC should be able to finish a supply trip, fight, gain XP, recover and service a revive point while remaining outside detailed play. Measure the entire task and its consequences for both sides. Preserve the possibility of failure, local information limits and the cost advantage of bounded work. The proposals are deferred and introduce no new saved state.

1. How do the current settlement and promotion rules perform under sustained sieges and overlapping calls?
2. How will any future transfer away from individual ownership preserve each actor's location, compartment, belongings, deadlines, links and observation history without double counting?
3. How much wall time do the longest indivisible dispatches take during sustained sieges and simultaneous event arrivals?
4. Which comparisons require exact action and RNG parity, and which balance measurements will evaluate future abstraction?

See the [integration risks](world-simulation-baseline.md#recommended-integration-points-and-risks) for affected functions and suggested checks. Record answers here as the relevant stages are authorized and completed.

## B9 follow-up · Local escape during a breach

[Survivor withdrawal](npc-behaviour-design.md#b9-follow-up--withdrawal-before-recovery) runs in the existing REVISED owner-side cooperation decision. Both detailed and collective actors can spend their remaining reserve to escape even if they cannot yet see a replacement shelter. This uses the normal move resolver, field return marker, avoidance memory and subsequent invitations. Builders can reinforce before recovery and consider nearby repair work during quiet periods. No changes to the clock, actor ownership, work limits, zombie decisions, presets, gameplay reanimation, population registry or persistence. ORIGINAL remains available independently of the simulation level. Experimental profession mixes and delayed corpse eligibility exist solely in the [campaign harness](../tests/npc_collapse_study.gd).

## B9 strategic-only diagnostic

The [test-only index](../tests/npc_strategic_study.gd) keeps every block strategic, including during terminal reload and event reconciliation. Radius zero would leave the player tile active. The campaign runner now has a reload factory whose default remains the ordinary simulation. The specialised loader checks persisted state without applying a new opening or reinstating player radii. The diagnostic release rule is external to the save. No production change or migration.

## B9 strategic balance follow-up

The [shared decisions](npc-behaviour-design.md#b9-strategic-balance-follow-up) run under REVISED with the same single writer, recovery clock and initiative. A derived district index supplies bounded public addresses to the existing route planner. Dynamic state still requires observation. No offscreen utility sweep or district-level population correction was added. Longer paid trips, inspection and siege memory use the existing actor and invitation machinery. The optional inspection day, patrol intention and siege counters are checked on load. Older saves without those fields remain valid. No version bump or migration. Select ORIGINAL for the reference behaviour independently of simulation mode.

The strategic study can vary the full-release XP denominator and stop after sustained losses. It samples before stopping and uses the ordinary terminal save checks with strategic membership. Neither the stopping condition nor future experimental release eligibility is part of a live save.

## Phase II · B10 preferences and local coordination

The [B10 decisions](npc-behaviour-design.md#b10-preferences-and-local-coordination) use the same deterministic identity inputs in detailed and collective work. Only the simulation owner records successful dispatches. Service party selection uses visible queue size, with ordinary individual work available for one patient. No new district scans, utility turns for distant actors, clock deadlines or population changes. Existing supply, shelter, movement, treatment and transfer validators remain authoritative.

Profiles derive from the existing seed, occupation and ID. Sparse v10 block records add three validated minutes for equipment and entry trips and up to four local service notices. Absence is valid. No migration. ORIGINAL ignores these notices and remains the default independently of LEGACY or HYBRID. See the [paired measurements](world-simulation-baseline.md#b10-measurements).

## Phase II · B11 comparison

The [four-way comparison](npc-behaviour-design.md#b11-comparison) is test-only. It runs each city in a separate process with its own owner and user data. Player travel uses ordinary actions on that owner. Daily reads use the existing independent suburb index, population registry and individual ticket checks. No new cross-level scheduling, planning, AI knowledge or dynamic balancing. The Stage 10 benchmark remains separate from the instrumented campaigns. The project keeps LEGACY and ORIGINAL, independent configuration and both fallbacks. Saves remain v10 with no migration.

## Proposed statistical resolution

[Plan](statistical-simulation-plan.md) · 1 January 2027. The candidate would replace repeated distant block dispatches with time-bounded jobs and sampled transitions. It would retain the existing three levels and single writer, with explicit handoff, save and rollback tests.

### S0 measurement architecture

S0 extends the B11 and Stage 10 harnesses. The [profile](../tests/npc_s0_profile.gd) delegates each measured operation to the existing resolver once and keeps timer and observation state in the test owner. Timing scopes pause their parent so scheduling, session dispatch, block preparation, eligibility, routes, movement, committed actions and residual resolution can be added without counting child time twice. The clean timing and audit passes retain the plain simulation class. The audit hashes the registry, tickets, pending collective work, events and routes outside the benchmark window.

The campaign observer reads level membership and seven-state population counts at a census. It assigns commands to their origin level and compartment. The absent profile uses the B9 isolation fixture with natural release and a fixed horizon. It keeps actor zero out of targeting and all blocks strategic without replacing the scheduler or action resolver.

S0 adds no production resolver, changes no defaults and requires no migration. LEGACY and HYBRID remain independently selectable from ORIGINAL and REVISED. The [evaluation protocol](statistical-simulation-s0-protocol.md) and [handoff](statistical-simulation-progress.md) govern later experiments.
