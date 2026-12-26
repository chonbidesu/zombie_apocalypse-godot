# World simulation design

[Stage progress](world-simulation-progress.md) · [Stage 0 audit and measurements](world-simulation-baseline.md)

**Last reviewed at Stage 5 · 26 December 2026.** The existing Godot implementation is authoritative. The objective is to reduce CPU use and improve time advancement while preserving the experience of playing a persistent, single-player Malton.

## Current architecture

One fixed-step simulation owns the entire city. LEGACY remains the default and runs utility AI citywide. HYBRID runs [individual utility turns](#stage-3--active-individual-simulation) on ACTIVE blocks and [collective work](#stage-5--neighbourhood-actions) on NEIGHBOURHOOD blocks. [Deferred time](#stage-4--deferred-block-time) applies to both inactive levels. STRATEGIC blocks still have no decisions. All actors remain in the roster and spatial index. Threaded recovery transfers exclusive ownership of the live simulation to the worker while the interface consumes published views.

The [lifecycle audit](world-simulation-baseline.md#what-the-current-engine-owns) describes the current rules. The [dependency inventory](world-simulation-baseline.md#dependency-inventory) lists the readers, writers and caches that rely on them.

## Stage 1 · Observational membership

[SimulationLevels](../scripts/simulation_levels.gd) maintains one level per row-major block ID. Set `simulation/levels/mode` in [project.godot](../project.godot) to `HYBRID` to enable it. The default `LEGACY` mode bypasses membership tracking. Tests and tools can select either mode through `Simulation.configure_simulation_levels()`. Through Stage 2 both modes ran the original scheduler, utility AI and action resolver across the city.

The three project settings `active_radius`, `active_retention_radius` and `neighbourhood_radius` under `simulation/levels` default to 3, 5 and 10 blocks. Their effective values are ordered and bounded by the map dimensions. Distances use the larger absolute coordinate difference, so diagonal and cardinal steps have the same cost in blocks. The player promotes sites within 3 blocks and retains that radial membership through distance 5. A non-active site is neighbourhood through distance 10 and strategic beyond it. The 10-block cutoff is exact.

Every named complex, fort and zoo uses its exact block footprint. Radial members and explicit detail requests activate and retain that footprint. The existing action resolver requests ten game minutes of detail after an attack, bite or exterior zombie barricade attempt. Further attempts extend that deadline. Other callers can request detail with `Simulation.retain_simulation_detail(site, duration_steps)`. Requests follow simulation time and overlapping requests at a site keep the latest deadline.

The manager indexes footprints at world setup or load. Player movement uses the shared relocation path and reevaluates clipped boundary strips for the entry, retention and neighbourhood areas, plus affected footprints. Stationary ticks compare the next expiration deadline. An expiration visits outstanding requests and refreshes the affected blocks. The live simulation owner updates the manager during ordinary play and threaded recovery. Read `simulation_levels.level_at(site)` or `simulation_levels.diagnostics()` on that owner or after the worker joins. Diagnostics include counts by level, movement updates, block evaluations, membership changes, active footprints and pending timed requests. Block evaluations and membership changes include initial classification.

Mode and radii are runtime configuration. Stage 1 required no migration. Through Stage 2, loading a world or reconfiguring the manager reconstructed membership from the current player position and geography. Active retention history and timed requests started fresh after load. This could change observed levels without affecting gameplay. Stage 3 saves that history.

## Stage 2 · Population registry

Both modes maintain [PopulationRegistry](../scripts/population_registry.gd). Every NPC, including an offline actor or dormant body at a strategic site, still has one `INDIVIDUAL` owner. The reserved `group_id` is always `NO_GROUP` (−1). Travelling groups and transfers of ownership are deferred.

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

## Intended architecture

Stages 3 and 5 implement active and neighbourhood decisions. Stage 4 supplies time advancement to both inactive levels. Strategic decisions remain a proposal.

| Level | Intended responsibility | Constraint |
| --- | --- | --- |
| Active individual | Resolve detailed local NPC decisions and interactions using the existing utility AI. | Use current actors, exact surroundings and authoritative action rules. |
| Abstract neighbourhood | Reduce the cost of activity outside detailed play while retaining local population and building changes. | Every change must reconcile with specific existing actors, items and blocks. |
| Strategic city | Advance citywide conditions and account for movement and effects across neighbourhoods. | Preserve the finite roster, chronological dependencies and the information available to each observer. |

Keep LEGACY available as a reference and fallback as later stages begin advancing distant blocks.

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

## Questions reserved for later stages

1. When must a neighbourhood become current for a remote query or a player crossing a boundary? Measure sustained sieges and overlapping calls.
2. How will any future transfer away from individual ownership preserve each actor's location, compartment, belongings, deadlines, links and observation history without double counting?
3. Which intervals can be advanced safely without crossing a due turn, midnight, an AP grant, a player interruption or an observable signal?
4. Which comparisons require exact action and RNG parity, and which balance measurements will evaluate future abstraction?

See the [integration risks](world-simulation-baseline.md#recommended-integration-points-and-risks) for affected functions and suggested checks. Record answers here as the relevant stages are authorized and completed.
