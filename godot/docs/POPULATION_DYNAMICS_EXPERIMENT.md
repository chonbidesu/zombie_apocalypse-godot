# Population Dynamics Simulation (PDS)
## Standalone experiment — implementation planning brief for Astra / Codex

### Mandate
Inspect the current Godot repository (`chonbidesu/zombie_apocalypse-godot`) and produce a repository-specific, staged implementation plan for a new standalone population dynamics experiment. Do not implement changes until the plan is approved. Do not compare, tune against, merge with, or depend on HYBRID or REVISED experiments. Their results are outside scope. Use the existing game rules and interfaces as the compatibility contract, not another experiment's architecture. Establish independent correctness, gameplay and performance acceptance criteria. The user may compare experiments separately later.

The objective is to replace citywide individual NPC action scheduling with conservative population simulation at distance, while retaining genuine individual NPC actions immediately around the player. The city should remain alive, with emergent migration, faction conversion, progression and local interactions. Avoid scripting a desired faction ratio or forcing a geographical centre. The unattended city must remain dynamic, while meaningful player actions can earn durable territorial stabilization and ultimately a human or zombie victory. Sections 6A–6D extend the core formulas and are mandatory design scope.

### Repository context to verify
Prior inspection identified `godot/scripts/simulation.gd` (single-writer simulation, actors, blocks, spatial index, revive sites, clock, metrics), `godot/scripts/npc_utility/scheduler.gd` (due buckets), `planner.gd`, `action_gate.gd`, `supplies.gd`, `progression.gd`, `location_memory.gd`, `route_cache.gd`, `planning_batch.gd`, `managed_queries.gd`, `godot/scripts/sleep_simulation.gd`, managed C# query/planner kernels, and `godot/docs/npc-utility-ai.md` and `performance-benchmark.md`. Existing tests include `npc_balance_test.gd`, `npc_neighborhood_test.gd`, `npc_recovery_test.gd`, `simulation_test.gd`, `performance_stress.gd`, `performance_gameplay.gd`, and threaded sleep tests. Verify paths and current behavior; this brief is not an exhaustive source audit.

Previously observed rules: 100×100 city, flat block array, directed movement graph including fort entrances; 10 clock steps per game minute; AP recovery at 30-game-minute boundaries (300 steps), cap 50 AP; sheltered sleep may recover 2 AP versus 1 in unsafe/outdoor contexts; action cooldown 10 steps; downed, dormant and recovery states; Brain Rot affects revival eligibility. Rest/sleep can accelerate simulation and use a dedicated simulation worker with snapshots. Verify all constants, danger colors, action costs, skills, item effects, and save schema in the actual checkout. Do not silently replace game rules with assumptions.

## 1. Spatial fidelity and ownership

| Tier | Representation | Proposed initial cadence |
|---|---|---|
| Individual | Closest blocks: real actors, existing legal action resolver and planner | Existing clock/action cadence |
| Block | Nearby but outside individual zone: population/cohort ledgers per block | 5 game minutes |
| Neighborhood | Distant: aggregate populations and cohorts per neighborhood | 30 game minutes |

Initial Chebyshev radii: individual promotion 1 block, demotion beyond 2; block promotion 5, demotion beyond 7; minimum local residency 5 game minutes. These are tunable starting values, not requirements. Pin actors or blocks when visible, targeted, engaged, or required for an active interaction. Resolve binoculars, scent, scans and other remote observations without automatically activating whole distant neighborhoods. If an observation requires exact identity, materialize only the minimum necessary state.

Each NPC belongs to exactly one authoritative tier at a time. Mixed neighborhoods own only unresolved blocks; never double count block or individual populations. Keep stable IDs and dormant character records, but do not scan or schedule them remotely. Use indexed pools/cohorts and lazy reconciliation on promotion. Preserve names, faction, HP/AP, XP, skills, inventory, recovery deadlines and meaningful history. Aggregate changes must be assigned to eligible identities without duplicating rewards or resetting state. Use a single simulation writer, including during accelerated time.

## 2. Continuous danger field

Let D_i ∈ [0,1] denote danger in cell i: 0 = green (human-favorable), 1 = grey (zombie-favorable), 0.5 = contested middle. Confirm actual color semantics before implementation. A cell can be a block or neighborhood. The centre is the middle of the danger gradient, not the physical centre of the city.

A candidate normalized pressure term is P_i = Z_eff/(H_eff + Z_eff + epsilon), where effective populations reflect relevant combat capability. A proposed raw danger is:

    D_raw = clamp(w_p P_i + w_v V_i + w_s (1-S_i), 0, 1)
    w_p + w_v + w_s = 1
    D_next = D_old + (1-exp(-dt/tau_D)) * (D_raw-D_old)

V = infrastructure vulnerability (ruin, breach, etc.); S = human support (safe shelter, medical/supply access, etc.). Normalize each to [0,1]; define empty-cell behavior explicitly using infrastructure and/or previous danger rather than treating emptiness as automatically safe. These are candidate operationalizations, not verified existing danger rules. Use existing danger indicators as inputs where appropriate. Snapshot danger before migration; update after commit, not during iteration. Avoid feedback loops in which fidelity changes danger by themselves.

## 3. Migration and damped oscillation

Green cells export more humans; grey cells export more zombies. The opposite faction has lower export propensity at each extreme. For faction f:

    E_H(D) = e0 + e1*(1-D)^2
    E_Z(D) = e0 + e1*D^2

Here e0 > 0 provides background drift. Export is limited by eligible mobile population, AP-equivalent movement budget, legal adjacency and capacity. No movement through illegal fort entrances or other blocked edges.

For a candidate destination j, define a bounded attractiveness score from the snapshot:

    A_f(j) = -a*abs(D_j-0.5) + b*U_f(j) - c*C_j

U_f is faction-specific infrastructure/support utility; C is normalized crowding. The middle-gradient term encourages convergence without making the centre an absolute attractor. A population-pressure term may be included in edge force:

    F_f(i,j) = A_f(j)-A_f(i) + q*(rho_f(i)-rho_f(j))

rho is normalized faction density, accounting for cell size/capacity. Define each undirected edge once with canonical orientation; positive signed flow means i→j. Maintain independent faction momentum per edge:

    v_next = lambda*v_old + k*F + sigma*noise

Noise is zero-mean, seeded and bounded; lambda in (0,1) damps momentum. Initial reference parameters per 30 game minutes: lambda=.85, k=.12, sigma=.01, maximum export fraction=.08. Scale to elapsed time; for example lambda_dt=lambda_ref^(dt/30), and k_dt=k_ref*(1-lambda_dt)/(1-lambda_ref) for constant force. For independent unit-variance noise, sigma_dt=sigma_ref*sqrt((1-lambda_dt^2)/(1-lambda_ref^2)); verify discretization with experiments. Treat these as provisional values. Do not assume these alone guarantee oscillation: restoring forces must respond to changing population/danger and inertia must permit overshoot. Test perturbations and tune for damped, not runaway, behavior.

One candidate flow calculation (choose and justify exact normalization):

    direction = sign(v_next)
    source = i if direction > 0 else j
    requested = abs(v_next)*E_f(D_source)*eligible_source*dt/30
    cap_fraction(dt) = 1-(1-.08)^(dt/30)

Apply export cap across ALL outgoing edges per source, not independently per edge. Normalize competing requests proportionally; apply destination capacity and AP budget. Use deterministic integer rounding with fractional carry (or unbiased seeded rounding), retaining residuals without allowing phantom population or unbounded accumulated debt. Carry is not a population. Clear or remap edge state when topology changes. Ensure small populations can still drift.

Algorithm: snapshot → propose all flows → enforce source and destination constraints → integer allocation → simultaneous commit → recompute derived pressure. Never move a newly arrived NPC twice in the same migration tick. Use a shared boundary transfer mechanism between tiers; aggregate edges must not duplicate the same physical boundary. At neighborhood scale, account for boundary length, connectivity and area; distribute transfers into legal boundary blocks when resolving finer tiers. Normalize rates across tier cadences and cell sizes.

Expected qualitative behavior: populations move toward the contested gradient, build momentum, overshoot, reverse as pressure changes, and gradually damp. Persistent low-amplitude stochastic drift prevents permanent equilibrium and can propagate disturbances outward. A symmetric or empty city must not invent a preferred compass direction. Local infrastructure may create multiple contested regions. No scripted waves or guaranteed fixed ratio.

## 4. Combat, conversion and revival

Use aggregate event throughput, not simulated individual remote actions. Proposed expected events per reference interval:

    R_i = k_r * Z_eligible_i * (1-D_i)^2 * C_r_i
    M_i = k_m * H_eligible_i * D_i^2 * C_z_i

R = successful zombie-to-human revival events; M = human deaths that eventually contribute to zombie population according to existing rules. C_r and C_z are bounded capacity/pressure factors (0..1), reflecting actual available counterpart actors, skills, AP, supplies, access and combat/medical opportunity. Rates must be calibrated from game rules, not another experiment. Convert expected rates to elapsed-time probabilities where appropriate: p(dt)=1-exp(-rate*dt), or p(dt)=1-(1-p_ref)^(dt/30). Cap events by eligible populations and shared resource budgets. No revival without eligible zombie, qualified human capacity and required supplies; no combat death without plausible enemy pressure. Prevent one individual being both killed and revived in the same interval unless explicitly allowed by existing rules and timing.

Maintain separate cohorts for living humans, active zombies, downed/dead, awaiting revival, revived/recovering, dormant and other game-defined states. Respect actual reanimation delays, AP recovery and Brain Rot eligibility. Death is a state transition, not deletion; revival is a state transition, not spawning. Use deadline buckets or sparse timed cohorts, not per-actor polling. Preserve population conservation across all states, except explicit game-authorized creation/removal.

Remote revive points are abstract service throughput, not individual queues. A useful accounting model:

    served = min(eligible_waiting, qualified_reviver_capacity, usable_syringes, AP_capacity, site_capacity)
    waiting_next = waiting + arrivals - served - legitimate_departures

Avoid pathological persistent backlogs through migration, access, supply replenishment and sufficient modeled service where conditions permit. Do not magically erase a backlog or force service where no reviver/supply exists. Local revive points may display plausible short queues and must support actual player actions. Distinguish waiting cohorts from physical pileups. Measure queue age, throughput and recovery; the design goal is no scheduler-induced permanent queue, not a guarantee of zero waiting under all conditions.

## 5. Progression, supplies and infrastructure

Remote cohorts must accrue plausible XP and spend resources for aggregate events, not simply migrate. Model human combat, healing (including legal attack/heal opportunities), DNA extraction, revivals, searching, barricading and other relevant actions; zombie combat, feeding and other legal progression. Derive event XP and AP costs from the resolver/catalog. For event type a:

    XP_awarded = count_a * XP_per_event_a
    AP_spent = count_a * AP_cost_a
    item_delta = count_a * item_delta_per_event_a

Share AP budgets across event types; do not award XP for impossible events. Respect class/skill eligibility and progression thresholds. Use cohort distributions or indexed identity pools rather than assigning average XP to every actor. Track syringe acquisition and consumption, DNA extractor retention where relevant, healing items, ammunition, and other necessary resources. Preserve last essential tool when game behavior requires it. Model searches and loot by actual building type and accessibility; do not create supplies solely to achieve faction balance. Track infrastructure state (barricades, ruin, power, shelter, etc.) and its effects on danger, movement and recovery. Avoid tier-specific advantages and double rewards at boundaries.

## 6. Materialization, dematerialization and read APIs

Promotion: atomically withdraw the exact cohort counts from coarse ownership, select eligible stable identities, reconcile accumulated state, assign legal positions consistent with observed state and building access, register spatial entries and schedule only eligible local actors. Demotion: finish or safely suspend pending interactions, remove local schedule tickets/spatial entries as appropriate, transfer state to the correct cohort, retain identity records. Use generation tokens or equivalent to reject stale tickets. Preserve player-visible continuity; never relocate a visible NPC merely because a tier changed. Do not teleport across illegal edges. Avoid materializing an entire neighborhood when one block is needed.

Define unified population and actor query APIs. Audit all consumers of `actors`, spatial index, revive sites and scheduler, including minimap, NecroNet, DNA scans, scent, radio, binoculars, combat targets, UI counters, metrics, save/load, rest and sleep. Exact local queries use real actors; distant summaries use authoritative ledgers and disclose/represent uncertainty consistently with game rules. Keep worker snapshots bounded and thread-safe. Persist tier ownership, identity reconciliation state, RNG streams, momentum, fractional carry, cohort deadlines, and simulation clocks. Save/load must not duplicate actors or reset migration. Design an explicit migration path for supported saves, or declare incompatible experiment saves clearly.

## 6A. Player-driven territorial stabilization and victory

### Design intent
Without player intervention, the city is a dynamic contested system: danger levels fluctuate, populations overshoot and reverse, and stochastic disturbances keep the city from settling permanently. The player must nevertheless be able to change its long-term trajectory through ordinary legal actions. Human players can establish GREEN neighborhoods; zombie players can establish GREY neighborhoods. A successful campaign can eventually stabilize the entire city for either side. This is an emergent territorial strategy layered over the existing survival game, not a scripted conquest meter or a forced faction ratio.

### Persistent neighborhood memory
Maintain one authoritative strategic record per neighborhood, independent of simulation fidelity. Let f be H or Z, and define Q_H=1-D and Q_Z=D. Use the existing GREEN/GREY classification thresholds, verified in the repository, rather than inventing new displayed colors. Store continuous qualifying duration T_f (game days), player contribution evidence A_f, stabilization reserve B_f (game days), last update, and current qualifying faction. Compute neighborhood danger from all constituent blocks, including materialized ones, with no double counting. A neighborhood may not qualify for both factions simultaneously.

Player contribution must come from resolved actions with genuine faction-relevant effects: e.g. human barricading, repair, healing, reviving and defeating hostile zombies; zombie destruction, breaches and human kills. Verify the actual action catalog. Credit the faction at action resolution, not a permanent player allegiance. Count meaningful net effects, not repeated no-op actions, self-farming, mere presence, sleeping, or toggling fidelity. A candidate recent contribution accumulator is:

    A_f_next = A_f*exp(-dt/tau_A) + sum(weight_a * realized_effect_a)

Use game days for dt and tau_A here. Normalize heterogeneous effects, cap credit, and define a meaningful contribution threshold. Once a player has materially helped establish or defend the qualifying state, allow the streak to continue during genuine sustained control, including reasonable absences and sleep; require renewed meaningful support within a tunable attribution window to earn additional reserve. NPC-only safe periods must not independently create player-earned reserve. Astra must specify the attribution window and distinguish an earned streak from passive maintenance.

    T_f_next = T_f + dt    if qualifying color persists and campaign attribution is valid
    T_f_next = 0           if qualifying color is genuinely lost
    earned_f = alpha * (max(0,T_f_next-5) - max(0,T_f-5))
    B_f_next = clamp(B_f + earned_f - dt*decay_f - shock_f, 0, B_max)

The five-day threshold is in-game time, not real time. On first reaching five continuous qualifying days, grant a provisional initial reserve B_start (e.g. five days), once per genuinely new campaign; thereafter earn proportional additional reserve. Avoid repeated threshold bonuses from flickering colors; require meaningful renewed control after a loss. Use the same color hysteresis or confirmation policy for streaks and display, and do not let smoothing conceal sustained actual loss. Reserve is finite, decays even in protected areas (possibly very slowly), and does not guarantee invulnerability. Example hypotheses: alpha=1.5 reserve days per additional qualifying day, B_max=30 days, B_start=5; tune rather than hard-code. Define whether interruptions in attribution pause or reset a streak; they must not grant retroactive credit. A loss of control consumes or sharply reduces the old reserve, and opposite-faction stabilization cannot stack with it.

### Adjacency, exposure and strategic inertia
For neighborhood i, calculate exposure to opposing or contested territory using legal shared boundary weights L_ij (e.g. traversable border length):

    X_i,f = sum_j(L_ij*(1-Q_j,f))/sum_j(L_ij)
    S_i,f = B_i,f/(B_i,f + B_half)
    decay_f = d_min + d_edge*X_i,f
    shock_f = k_shock*max(0, adverse_pressure - tolerance)*dt

Handle isolated neighborhoods explicitly; map boundaries are not hostile neighbors. Use snapshot values and do not allow instant recursive propagation. A fully surrounded GREEN interior receives little hostile influx and should be highly persistent through ordinary support and revival; mirror for GREY interiors, subject to actual asymmetric faction mechanics. The exposed frontier remains vulnerable, especially after the player leaves. Reserve is not a source of humans, zombies, supplies, XP or infrastructure.

Modify section 3's momentum and drift only in ways that resist destabilizing transfers, not all traffic indiscriminately. For a proposed edge direction, estimate whether its transfer increases adverse faction pressure at either endpoint (hostile arrivals or friendly departures from a stabilized neighborhood). Let W be the maximum applicable endpoint stabilization S times a bounded exposure modifier. Candidate:

    lambda_eff = lambda_dt * exp(-k_damp*W*dt_days)
    sigma_eff = sigma_dt * (1-k_noise*W)
    v_next = lambda_eff*v_old + k_dt*F + sigma_eff*noise

Use direction-specific damping or split signed components if necessary; avoid sign-dependent numerical bias. Apply an additional bounded reduction to destabilizing force/flux if tests show damping alone is insufficient, retaining nonzero drift and allowing overwhelming pressure to break control. Do not double-apply reserve at block and neighborhood tiers. Do not suppress beneficial arrivals or necessary legal local movement. Reserve may influence NPC willingness to remain or defend, but must never directly overwrite measured danger or magically prevent damage. Test whether the proposed equation actually produces longer residence in the desired color; revise if not.

Measure frontier exposure both per neighborhood and citywide:

    perimeter_f = sum_{i qualifying f, j not qualifying f} L_ij
    exposure_total_f = sum_{i qualifying f} sum_j L_ij*(1-Q_j,f)

Expansion increases the burden of defending exposed territory in many shapes, but perimeter is not mathematically monotonic with area (it falls when holes close or the map fills). Do not impose an artificial difficulty multiplier solely from area. Challenge should emerge from multiple fronts, travel time, reserve decay, hostile pressure and finite player AP; test compact versus fragmented expansion and the final approach to victory.

### Victory and campaign feedback
Candidate victory condition: every neighborhood simultaneously qualifies for the same extreme color, with meaningful player-earned campaign influence and sustained citywide control for a configurable confirmation period (propose five game days for review, distinct from the per-neighborhood threshold). Do not require the player to personally revisit every protected interior if adjacent control maintains it; do not require extermination of all opposing actors, including Brain Rot zombies, unless existing rules explicitly demand it. Record human and zombie victory separately; no permanent allegiance lock. Define whether victory ends play or records an achievement and permits continued simulation; seek approval before implementing that UX. Expose current color, qualifying streak, reserve estimate, frontier exposure and threatened neighborhoods using bounded summary queries, without revealing information the existing game rules intentionally conceal. No automatic victory from unattended NPC-only equilibrium.

## 6B. Shared local and remote population-flow policy

The individual scheduler must realize the same statistical population dynamics as the distant kernel, not run an unrelated migration policy. In an initially GREEN neighborhood, humans preferentially export toward contested neighbors to expand safety, leaving the origin temporarily more exposed to incoming zombies. If the player defends it and control persists, safe shelter and recovery attract humans and improve retention. Once all adjacent neighborhoods are GREEN, hostile arrivals should be rare and eligible zombies should usually be revived given real capacity. Mirror the broad territorial dynamic for zombies in GREY regions, but preserve actual zombie movement, recovery and infrastructure rules rather than inventing symmetric human needs.

Extend the destination utility in section 3 with a bounded, gradually developing retention/attraction term. For example:

    U_H(i) = U_H_base(i) + b_safe*Q_H(i)*shelter_quality(i)*maturity_H(i)*vacancy(i)
    maturity_f(i) = 1-exp(-continuous_control_days_f/tau_mature)
    E_H_effective(i) = E_H(D_i)*(1-r_hold*maturity_H(i)*shelter_quality(i))

Clamp utility and export factors to documented bounds; retain positive drift and an outward expansion cohort even in mature safe zones. Continuous control age may accrue naturally without player credit; reserve is separate and earned only through player influence. Use actual shelter vacancy, sleep/recovery needs and AP budgets. For zombies use verified faction-specific utility and retention (e.g. suitable ruined territory or nearby opportunities), not human shelter bonuses. Calibrate initial outward flux, delayed inward/retention response and net vulnerability with time series; avoid an immediate safe-zone population magnet that defeats the intended early export. The player is not a universal attractor.

Use the same danger, density, momentum, maturation and exposure snapshots for local and aggregate edges. The shared kernel produces expected directional crossing counts over a reference window. For local edges, treat these as soft movement demand, not a second population transfer. Maintain bounded residual demand:

    residual_next = clamp(residual_old + expected_crossings - actual_legal_crossings, -cap, cap)
    movement_bias = clamp(k_bias*residual_next/max(1,eligible_mobile), -bias_max, bias_max)

Keep direction and faction separate; reconcile actual crossings once. Decay or expire unmet demand when circumstances change; no accumulated debt that forces mass movement later. Incorporate bias into existing planner movement scores and destination selection, while retaining legal actions, combat, healing, revival, survival priorities, AP affordability, routes and cooldowns. Actors may choose not to move; calibrate statistical agreement over many seeds, not exact per-tick quotas. A local-to-aggregate crossing transfers the actual actor's ownership at the legal boundary; aggregate-to-local arrivals withdraw real identities from the source and materialize at legal entry blocks, with the appropriate movement cost charged once. Local-local moves are ordinary actions. No phantom arrivals, forced teleports, double AP charges or duplicate edge commits. A player crossing a boundary must not create NPC migration credit. Ensure neighborhood-level flux is reconciled with constituent block/local crossings, rather than adding a second migration stream.

## 6C. Dual-nature players and revival behavior

The player can contribute to either faction as their current state changes. Preserve earned territorial history across death/revival; do not erase human achievements when the player becomes a zombie or vice versa. Contributions are assigned to the faction benefiting from the actual action. Allow a player to deliberately pursue either side or alternate between them; conflicting actions can naturally erode earlier control. Verify the existing player death, revival, Brain Rot and skill persistence rules before changing behavior.

At a designated revive point, eligible zombie players should receive reliable service when qualified NPCs, syringes, AP and access exist. Give the local planner explicit revive-site intent, resource acquisition and bounded fair service priority for the player (e.g. waiting-age score plus a capped player bonus), rather than unconditional conversion or starving NPCs. Keep revivers from wasting their last essential DNA tool and model restocking and route access. Track time to first eligible service opportunity and time to successful revival; separate unavailable resources from planner failure. Set a provisional test target of at least 90% of eligible waiting player trials served within a calibrated service window under adequately supplied conditions; Astra must derive the window from actual AP and travel rules. No guaranteed service for Brain Rot or other ineligible targets except where existing rules explicitly allow it.

Outside revive sites, qualified NPCs with usable syringes should sometimes choose offensive revival as an alternative to combat when legal and tactically beneficial. Candidate utility comparison:

    U_revive = p_success*threat_removed + support_gain - AP_cost_weight - syringe_scarcity - risk
    U_combat = expected_threat_reduction - AP_cost_weight - retaliation_risk

Normalize terms, use actual action costs and success rules, and include bounded stochastic choice. Do not spend every syringe offensively: preserve a configurable service reserve when revive demand exists, unless immediate survival justifies use. Respect target eligibility, Brain Rot, inventory and skill prerequisites; do not create a new action if the existing resolver cannot support it without an approved rules change. This policy applies to player and NPC targets; player conversions must occur through genuine local actions, never aggregate probability. Ensure dual-nature play remains viable without making every human encounter an involuntary conversion or making revive points useless.

## 6D. Player-relative NPC progression

NPC capability should broadly progress with player experience so the game becomes more challenging as the player becomes more versatile. Use lifetime earned XP (or a monotonic equivalent reconstructed from spent/unspent XP and skill history), not current spendable XP, faction, level resets or current location. Preserve progression across player death/revival. A candidate target capability envelope for NPC identity n:

    X_target_n = X_base(class_n) + m_n * k_progress * X_player_lifetime
    m_n = seeded stable draw from a bounded distribution (e.g. 0.75..1.25)
    progression_bias_n = clamp((X_target_n-X_n_lifetime)/max(X_scale, X_target_n), -1, 1)

Use this as a soft influence on legal XP-seeking opportunities and skill purchase priorities, not a grant of XP or automatic skill unlock. Faster and slower NPCs emerge from stable variance, class, opportunities and actual events; preserve exceptional veterans and inexperienced NPCs. No de-leveling when the player spends XP, no universal lockstep, no sudden upgrades on materialization. Remote cohorts use bounded distributions of aptitude and earned XP; local actors use the same stable identity parameters. Apply a shared budget to legal aggregate events, preserve skill prerequisites and XP spending, and avoid per-NPC remote updates when player XP changes (derive the envelope lazily from a global scalar). If the target is unreachable through legal activity, report the discrepancy rather than fabricating XP. Tune for increasing challenge and varied encounters, not identical NPC/player power. Test low/high XP, rapid player progression, faction switching, save/reload, and tier transitions.

## 7. Staged implementation roadmap

Astra must refine these stages into concrete file-level changes, dependencies, tests, commands and exit criteria after reading the repository. Keep each stage independently testable and reversible. No comparisons with other experiments are required at any stage.

| Stage | Scope and required exit gate |
|---|---|
| 1. Audit and instrument | Trace clock, scheduler, actor queries, movement, combat, XP, supplies, revival, danger, saves and worker ownership. Establish standalone fixtures and absolute CPU/frame budgets. Document exact rule contracts and hidden per-actor work. |
| 2. Ledger and ownership | Define authoritative population ledger, identity pools, cohort schema, ownership transitions and serialization. Exercise in isolated fixtures or temporary shadow accounting; assert exact conservation and unique ownership. No dependence on other experiment implementations. |
| 3. Danger field | Implement normalized continuous danger, smoothing, legal adjacency and mixed-scale topology. Test green/grey extremes, empty cells, blocked routes and deterministic symmetry. |
| 4. Migration kernel | Implement pure snapshot/propose/cap/commit kernel, signed momentum, fractional carry, stochastic drift and time scaling. Test isolated cells, two-cell exchanges, symmetric grids, perturbation/overshoot/damping, low counts, saturation and iteration-order independence. |
| 5. Conversion and recovery | Implement aggregate combat/death/revival, eligibility, timed cohorts, resource-constrained service and recovery. Test no-supply, no-reviver, Brain Rot, queue throughput, delayed transitions and conservation. |
| 6. Progression and economy | Model AP, XP, skills, searches, supplies and infrastructure; verify legal budgets and progression, human and zombie opportunities, syringe and DNA tool availability, no double rewards. |
| 7. Neighborhood activation | Enable distant population simulation in a standalone PDS experiment mode. Remove distant actors from scheduler, planner, route and polling work. Validate neighborhood transfers and remote lifecycle without local individual behavior being broken. |
| 8. Block tier | Add nearby block aggregation and mixed-fidelity ownership. Normalize cell size, cadence and shared edges. Test transfers between all tiers, partial neighborhoods and conservation. |
| 9. Dynamic local tier | Implement player-centred promotion/demotion, hysteresis, pins, stable IDs, legal positions and generation-safe scheduling. Stress rapid movement, boundary oscillation, combat and visible continuity. |
| 9A. Territorial memory and local parity | Implement sections 6A–6B: five-day control streak, player attribution, reserve decay, frontier exposure, shared local crossing demand and mature shelter attraction. Test unattended oscillation, defended zones, surrounded interiors, frontier relapse and mixed-tier parity. |
| 9B. Dual-nature play and progression | Implement sections 6C–6D: fair revive-site service, legal offensive revival, faction-at-action credit, lifetime-XP capability envelope and stable variance. Test both player states, resource constraints, Brain Rot and no free XP. |
| 10. Integration | Route all player-facing queries through unified APIs; integrate rest/sleep, thread snapshots, metrics and saves. Persist campaign memory, contribution evidence, control ages, residual crossing demand, progression parameters and victory state. Test deterministic save/reload, remote observations, local revive actions and accelerated time. |
| 11. Standalone calibration | Run multi-seed, multi-density simulations over 7, 30 and 90 game days; hold out seeds and test perturbations. Tune for qualitative dynamics, plausible XP, supplies and conversion, not a prescribed faction ratio. Run scripted legal human and zombie campaigns, dual-nature campaigns, abandonment and return, compact and fragmented expansion, and citywide victory confirmation. Record parameters and raw results. |
| 12. Performance and cutover | Profile CPU, frame latency, memory, tier transitions and accelerated time. Eliminate hidden citywide scans. Enable PDS as the experiment's complete scheduler replacement only when all correctness and performance gates pass. Preserve normal game behavior outside the experiment without requiring other experiments as controls. |

## 8. Pitfalls and safeguards

- In-place migration introduces directional bias and double moves: use immutable snapshots and simultaneous commit.
- Unbounded inertia, delayed feedback or oversized steps cause violent oscillations: cap flux, normalize time, test damping and tune restoring forces.
- Overly strong attraction creates one crowded centre: use density/capacity pressure and local infrastructure; centre means danger, not geography.
- Rounding traps tiny populations: use bounded carry or unbiased stochastic allocation.
- Extinction and artificial balance: investigate resource and opportunity feedback; do not spawn factions or enforce a fixed ratio to hide defects. Genuine extinction may be possible under game rules.
- Empty cells, zero denominators and disconnected components: explicit definitions and finite bounds.
- Coarse cells may gain unfair movement, conversion, XP or supplies: normalize by elapsed time, population, area and actual rules; test identical scenarios at different fidelities as internal PDS consistency checks.
- Remote queues may grow if service is under-modeled: measure demand, eligibility, capacity, supply and departures; do not silently delete waiting actors.
- Identity reconciliation can create duplicated XP, items, AP or deaths: exact accounting and idempotent transitions; no reset on crossing a boundary.
- Average XP or inventory can create impossible skilled actors or fractional tools: maintain distributions and eligible pools.
- Repeated promotion/demotion can cause churn or exploits: hysteresis, residency, pins, stale-ticket invalidation and persistent state.
- Visible NPCs disappearing or teleporting: preserve observed state and legal placement, reconcile only unobserved uncertainty.
- Static infrastructure makes danger meaningless: model relevant damage, repair and support within legal budgets.
- Remote reads accidentally trigger full materialization: aggregate read APIs and bounded exact queries.
- Worker/UI races and huge snapshots: single writer, bounded immutable snapshots and thread-safe handoff.
- Saving only counts loses identities, momentum, carry and recovery: persist all authoritative state and deterministic RNG.
- Hidden per-NPC scans defeat the purpose even if planner calls vanish: audit metrics, spatial queries, timers, save operations, UI and worker snapshots; allow full traversal only for explicitly justified infrequent operations.
- Coarse updates may spike frames: budget work, use sparse active cells/edges and deadline buckets, avoid compromising atomicity when slicing work.

Additional safeguards for territorial gameplay:

- No passive reserve farming, color flicker bonuses, permanent locks, or hidden danger overrides; distinguish natural maturity from player-earned stabilization.
- Do not assume expanding area always increases perimeter; measure actual hostile boundary exposure and defense workload.
- Do not force local NPCs to satisfy migration quotas at the expense of survival, AP or legal movement; reconcile actual crossings and expire stale demand.
- Avoid starving NPC revive queues with player priority or exhausting syringes through offensive revival; preserve eligibility and fair service.
- Avoid XP rubber-banding, free skill grants, faction-switch resets and per-actor remote updates; use monotonic player XP and stable variance.

## 9. Standalone acceptance and instrumentation

Correctness gates: zero unexplained population deltas; zero duplicate ownership/IDs; no negative counts, AP or inventory; no illegal moves; no unauthorized XP or conversions; no stale remote scheduler entries; reproducible seeded runs and save/reload; player-visible interactions remain governed by existing rules.

Dynamics gates: green exports humans and favors revival; grey exports zombies and favors human death; both conversion tendencies diminish toward the middle; drift persists in stable conditions; perturbations can produce bounded overshoot and damping; no directional bias; no scheduler-induced permanent revival backlog where service is feasible. Evaluate time series, not just final totals. Track faction populations by state and tier, danger histograms, edge flows/momentum, queue age and service, XP distributions by faction/class, skill unlocks, supplies, AP, deaths, reanimations, revivals, infrastructure and promotion churn. Include isolated no-resource and no-opportunity scenarios to ensure constraints are real.

Territorial and local parity gates: unattended multi-seed runs exhibit bounded recurring fluctuations without earning player reserve or victory. A qualifying player-supported neighborhood earns stabilization only after five continuous game days; longer defense produces longer persistence under matched pressure. Surrounded interiors outlast exposed frontiers statistically; abandoned frontiers can relapse and be recovered. Both human and zombie citywide victories must be achievable through legal scripted player actions, without forced population creation or color changes. Test alternating player factions, save/reload mid-streak, accelerated time, map edges, disconnected areas and overwhelming hostile pressure. Compare local versus aggregate directional flows within PDS using matched initial states and seeded ensembles; report expected versus realized crossings, error bands, early export and delayed retention, not exact tick equality. Track streaks, reserve, exposure, attribution, frontier length, victory time, revive wait/service, offensive revival frequency and NPC capability distributions relative to lifetime player XP. Astra must propose quantitative statistical tolerances and campaign time budgets before implementation; no other experiment is a comparator.

Performance gates: zero individual planner/pathfinding/action scheduling for remote actors; no routine full-city actor scans; target 60 FPS during ordinary play, p99 frame time under 18 ms and maximum under 20 ms in defined controlled fixtures (provisional targets, verify hardware and measurement method). Test 250, 500, 1000 and 4000 NPCs, varied faction splits and clustered populations; ordinary play, rest, sleep, rapid traversal and dense local encounters. Record CPU time by subsystem, frame percentiles, allocations, memory, scheduler tickets, query counts and tier population. Report absolute PDS results, not comparisons to HYBRID or REVISED. The earlier aspirational 90% NPC CPU reduction is not an acceptance gate without a separately authorized comparator. For intuition only, uniform 4000 NPCs over 10,000 blocks gives an expected 3.6 actors in a 3×3 local region or 10 in 5×5; this is not a measured CPU saving and clustering can greatly change it.

Candidate existing commands to verify/adapt (do not assume current harness supports PDS):

```sh
godot --headless --path godot --script res://tests/performance_stress.gd -- --scenario=baseline --waves=250,500,1000 --warp=60
godot --headless --path godot --script res://tests/performance_gameplay.gd -- --mode=rest --npcs=4000 --humans=2000
```

Use dedicated PDS fixtures and a PDS scenario identifier rather than running the baseline scenario for comparison. Verify executable name, CLI flags, paths and available test framework. Add automated unit, integration, invariant and long-run tests; report seeds, configuration, commit, hardware and elapsed game time. Save raw results in an experiment-specific location.

## 10. Required output from Astra

Read the repository instructions (including applicable AGENTS.md files), current game rules, architecture, tests and save schema. Return a detailed implementation plan, not code, with: (1) verified architecture and rule contracts, (2) proposed PDS modules and data schemas, (3) precise mathematical choices and units, (4) per-stage file changes and dependencies, (5) migration/ownership and timing pseudocode, (6) test fixtures, commands and measurable exit gates, (7) performance instrumentation, (8) unresolved questions, risks and decisions requiring approval. Explicitly address territorial stabilization, victory, local/remote flow parity, dual-nature revival and player-relative progression, including the provisional decisions flagged in sections 6A–6D. Identify any formula or assumption that conflicts with the actual game and propose a correction with rationale. Treat coefficients, radii, cadences and performance thresholds in this brief as initial design hypotheses. Keep the experiment isolated; do not modify or evaluate HYBRID or REVISED. Do not implement until authorized.

This brief consolidates the proposed architecture and expands several previously conceptual formulas into candidate operational definitions. No implementation or benchmark has been performed; exact repository integration and tuning remain to be verified by Astra.
