# World simulation design

[Stage progress](world-simulation-progress.md) · [Stage 0 audit and measurements](world-simulation-baseline.md)

**Last reviewed at Stage 0 · 26 December 2026.** The existing Godot implementation is authoritative. The objective is to reduce CPU use and improve time advancement while preserving the experience of playing a persistent, single-player Malton.

## Current architecture

One fixed-step simulation owns the entire city. Every eligible NPC can take a utility AI turn anywhere on the map. A due-time queue already defers dormant and recovering actors. All actors remain in the roster and spatial index. Threaded recovery transfers exclusive ownership of the live simulation to the worker while the interface consumes published views.

The [lifecycle audit](world-simulation-baseline.md#what-the-current-engine-owns) describes the current rules. The [dependency inventory](world-simulation-baseline.md#dependency-inventory) lists the readers, writers and caches that rely on them.

## Intended architecture

The three levels below describe the requested direction. **None was introduced in Stage 0.** Activation rules, update intervals, representation and transitions remain open.

| Level | Intended responsibility | Constraint |
| --- | --- | --- |
| Active individual | Resolve detailed local NPC decisions and interactions using the existing utility AI. | Use current actors, exact surroundings and authoritative action rules. |
| Abstract neighbourhood | Reduce the cost of activity outside detailed play while retaining local population and building changes. | Every change must reconcile with specific existing actors, items and blocks. |
| Strategic city | Advance citywide conditions and account for movement and effects across neighbourhoods. | Preserve the finite roster, chronological dependencies and the information available to each observer. |

When an alternate path is introduced, retain the original fixed-step simulation behind a configuration option for comparison and fallback. Stage 0 has only the original path.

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

1. Which interactions require exact individual state, and when must a neighbourhood become current for a remote query or a player crossing a boundary?
2. How will a transition preserve each actor's location, compartment, belongings, deadlines, links and observation history without double counting?
3. Which intervals can be advanced safely without crossing a due turn, midnight, an AP grant, a player interruption or an observable signal?
4. Which comparisons require exact action and RNG parity, and which balance measurements will evaluate future abstraction?

See the [integration risks](world-simulation-baseline.md#recommended-integration-points-and-risks) for affected functions and suggested checks. Record answers here as the relevant stages are authorized and completed.
