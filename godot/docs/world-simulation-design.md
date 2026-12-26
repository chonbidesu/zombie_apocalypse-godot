# World simulation design

[Stage progress](world-simulation-progress.md) · [Stage 0 audit and measurements](world-simulation-baseline.md)

**Last reviewed at Stage 2 · 26 December 2026.** The existing Godot implementation is authoritative. The objective is to reduce CPU use and improve time advancement while preserving the experience of playing a persistent, single-player Malton.

## Current architecture

One fixed-step simulation owns the entire city. Every eligible NPC can take a utility AI turn anywhere on the map. A due-time queue already defers dormant and recovering actors. All actors remain in the roster and spatial index. Threaded recovery transfers exclusive ownership of the live simulation to the worker while the interface consumes published views.

The [lifecycle audit](world-simulation-baseline.md#what-the-current-engine-owns) describes the current rules. The [dependency inventory](world-simulation-baseline.md#dependency-inventory) lists the readers, writers and caches that rely on them.

## Stage 1 · Observational membership

[SimulationLevels](../scripts/simulation_levels.gd) maintains one level per row-major block ID. Set `simulation/levels/mode` in [project.godot](../project.godot) to `HYBRID` to enable it. The default `LEGACY` mode bypasses membership tracking. Tests and tools can select either mode through `Simulation.configure_simulation_levels()`. Both modes run the original scheduler, utility AI and action resolver across the city.

The three project settings `active_radius`, `active_retention_radius` and `neighbourhood_radius` under `simulation/levels` default to 3, 5 and 10 blocks. Their effective values are ordered and bounded by the map dimensions. Distances use the larger absolute coordinate difference, so diagonal and cardinal steps have the same cost in blocks. The player promotes sites within 3 blocks and retains that radial membership through distance 5. A non-active site is neighbourhood through distance 10 and strategic beyond it. The 10-block cutoff is exact.

Every named complex, fort and zoo uses its exact block footprint. Radial members and explicit detail requests activate and retain that footprint. The existing action resolver requests ten game minutes of detail after an attack, bite or exterior zombie barricade attempt. Further attempts extend that deadline. Other callers can request detail with `Simulation.retain_simulation_detail(site, duration_steps)`. Requests follow simulation time and overlapping requests at a site keep the latest deadline.

The manager indexes footprints at world setup or load. Player movement uses the shared relocation path and reevaluates clipped boundary strips for the entry, retention and neighbourhood areas, plus affected footprints. Stationary ticks compare the next expiration deadline. An expiration visits outstanding requests and refreshes the affected blocks. The live simulation owner updates the manager during ordinary play and threaded recovery. Read `simulation_levels.level_at(site)` or `simulation_levels.diagnostics()` on that owner or after the worker joins. Diagnostics include counts by level, movement updates, block evaluations, membership changes, active footprints and pending timed requests. Block evaluations and membership changes include initial classification.

Mode and radii are runtime configuration. Stage 1 required no migration. Loading a world or reconfiguring the manager reconstructs membership from the current player position and geography. Active retention history and timed requests are session state, so they start fresh after load. This can change observed levels just after loading. It has no effect on gameplay or replay outcomes through Stage 2.

## Stage 2 · Population registry

Both modes maintain [PopulationRegistry](../scripts/population_registry.gd). LEGACY remains the default and retains the original citywide scheduler and utility AI. HYBRID also observes block levels. Every NPC, including an offline actor or dormant body at a strategic site, still has one `INDIVIDUAL` owner. The reserved `group_id` is always `NO_GROUP` (−1). Travelling groups and transfers of ownership are deferred.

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

## Intended architecture

The three levels remain observational through Stage 2. Their simulation responsibilities below are proposals for later stages.

| Level | Intended responsibility | Constraint |
| --- | --- | --- |
| Active individual | Resolve detailed local NPC decisions and interactions using the existing utility AI. | Use current actors, exact surroundings and authoritative action rules. |
| Abstract neighbourhood | Reduce the cost of activity outside detailed play while retaining local population and building changes. | Every change must reconcile with specific existing actors, items and blocks. |
| Strategic city | Advance citywide conditions and account for movement and effects across neighbourhoods. | Preserve the finite roster, chronological dependencies and the information available to each observer. |

Keep LEGACY available as a reference and fallback when later stages begin using membership to select how to advance the world.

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

1. Which additional interactions require exact individual state, and when must a neighbourhood become current for a remote query or a player crossing a boundary? Evaluate remote combat load and persistence of activation before scheduling depends on these observations.
2. How will a transition preserve each actor's location, compartment, belongings, deadlines, links and observation history without double counting?
3. Which intervals can be advanced safely without crossing a due turn, midnight, an AP grant, a player interruption or an observable signal?
4. Which comparisons require exact action and RNG parity, and which balance measurements will evaluate future abstraction?

See the [integration risks](world-simulation-baseline.md#recommended-integration-points-and-risks) for affected functions and suggested checks. Record answers here as the relevant stages are authorized and completed.
