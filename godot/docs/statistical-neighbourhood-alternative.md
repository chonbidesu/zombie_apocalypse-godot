# Suburb-level statistical simulation prototype

1 January 2027 · [Existing statistical plan](statistical-simulation-plan.md) · [B11 reference](npc-behaviour-comparison.md) · [Evaluation protocol](statistical-simulation-s0-protocol.md)

Resolve distant Malton by suburb. Estimate when a suburb is likely to change condition, use its neighbours to estimate pressure to move, and group residents who can actually move or work. Reconstruct block-level positions and continue individual decisions when the area comes into range. In this proposal, a suburb is a geographic district. The existing NEIGHBOURHOOD simulation level still describes a ring of individual blocks around the player.

## Conditions and adjacent influence

Use the five existing bands as observations of the suburb's condition. Track how long it has occupied the current band, the recent direction of change, its population by form, held refuge and entry capacity, working services, repair burden and actual border pressure. Fit the probability of leaving the band for the next interval from these features. Compare models with and without time in band and adjacency before assuming those features improve the forecast.

- A long-lived GREEN suburb can resist decline while people hold shelter, can replenish supplies and maintain access. Commuters and new arrivals can strengthen that network or consume its capacity. A breach, lost power or loss of service staff can tip it quickly.
- A long-lived GREY suburb can be hard to recover as buildings deteriorate and staff and supplies remain scarce. GREY also describes empty or nearly unoccupied areas. Count a refuge for undead only where standing hunters actually congregate and the location can support the behaviour being modelled. A ruined, empty district has little influence until someone reaches it.
- Intermediate bands can shift quickly in either direction. Match departures, arrivals, repairs, attacks and service outages to feasible opportunities before any condition changes. Allow reversals and rare shocks when ordinary play can produce them. Neither extreme is absorbing.

Measure influence separately on each shared border. A connected GREEN cluster can draw survivors and support nearby trips. A hunter-held border can supply expeditions and receive returning hunters. Traversable entries, distance, destination capacity, the cost of leaving and the observations available to participants constrain each flow. Adjacent conditions estimate aggregate demand in the model. NPC destination choices still require legal knowledge such as local sights, known landmarks, memory or calls. Reclassify the suburb from the resulting state. A draw for the next band serves as a forecast and helps select work to investigate. The colour itself never changes buildings or people.

### Two-way exchange and a contested frontier

Form the exchange from actual eligible residents on both sides of each traversable border. A densely occupied end of the gradient may have more people to send. Its colour cannot supply residents, travel AP or a destination. A survivor route, hunt, search outing or withdrawal still needs a reason, a feasible path and a real destination. Count each form separately in both directions and settle completion against the same opening window. The source loses each departure and the destination gains each arrival. An in-flight group is unavailable at either end until it settles.

For each suburb, sum survivor arrivals minus survivor departures and hunter arrivals minus hunter departures across **all** its borders. Use the resulting change in local population pressure to estimate how much the exchange contributes to a band change. When opposing strongholds exchange compatible travellers, human and hunter majorities can shrink on both ends of the border, giving both a pull toward the centre. Two same-side refuges can exchange many people with little net effect on pressure. Unbalanced exchange can also strengthen an endpoint. Terrain, shelter, construction, treatment and combat still affect the final band. At block resolution, use the same flow principle at shared traversable edges and aggregate actual journeys once at each scale.

Let inward pressure compete with evidence of a sustained hold. A new refuge or occupied hunter stronghold can be fragile even if its current band is extreme. Persistent occupancy, serviced supplies, usable entries and the local defence that actually survives the exchange make such a site harder to dislodge. The same flow can then fall below the chance of retaining its band. Loss of cover, service, pressure or occupants ends the relevant hold. Keep GREY as the existing diagnostic for ruin or low occupation. An empty GREY suburb exports nobody. An undead anchor must have real standing hunters, which may currently classify the district RED.

The player can work district by district to build adjoining shelters and supply routes, or remove services and sustain hunter pressure along an adjoining front. Compare contiguous and separated holds at matched starting resources and paid player effort. Look for a large, durable shift after actual actions and record whether a connected front holds after the player leaves. Use the same conditions for autonomous action. Keep both recovery and conversion observable in campaigns without intervention so that player leverage can be measured against natural reversals.

#### Offline exchange fixture

The [exchange prototype](../tools/study_suburb_exchange.py) takes supplied, completed survivor and hunter crossings. It reconciles stocks across each border, rejects departures that exceed the opening stock and treats the window as simultaneous. It calculates a standing population margin of `(humans - hunters) / (humans + hunters)`, with zero for an empty district. The signed change sets the direction. For illustration, exchange odds are five times the absolute change, divided by one plus the number of maintained windows for inward pressure at an occupied endpoint. Translate odds to a probability with `odds / (1 + odds)`. The factor of five and the retention curve are fixture parameters. They are neither calibrated probabilities nor gameplay settings.

| Synthetic case | Exchange-only result |
| --- | --- |
| Fresh opposed endpoints | Each majority drops from 80 to 65. The illustrative inward chance is 60.0% on each side. |
| Same exchange after seven maintained windows | Same arrivals, departures and margins. The illustrative inward chance is 15.8%. |
| Two adjacent like-side refuges | Same gross crossing volume as the fresh endpoints. Balanced exchanges leave zero net pressure. |
| Middle district with two opposed neighbours | The two border effects cancel at the middle district. Both endpoints still record their net arrivals and losses. |
| Isolated empty GREY | No residents are sent and the closed border contributes no pressure. |

Five fixtures check conservation, crossing order and probability totals. Three rejection checks cover a closed border, reuse of same-window arrivals and aggregate departures across two borders. The fixtures supply crossings and hold history. In the live candidate these are measured outputs of actual opportunities, costs and settlement.

```powershell
python -B godot/tools/study_suburb_exchange.py
```

[Raw exchange fixtures](../reports/neighbourhood-s0-exchange.jsonl)

## Deferred identity and continuity

Use a ledger for each directed border with departures, travel in progress, arrivals and turned-back travellers by compatible cohort. Reserve real residents and their completed effort against the ledger at each departure. Preserve each actor's form, AP, inventory, skills, injuries, obligations and deterministic history. Transfer people out of the origin before counting them as available at the destination. Record the earliest departure, arrival, observation and interruption times. Settle all elapsed transitions before presenting a census or accepting a player's action.

A cohort can defer expanding its members into individual positions while they remain indistinguishable for the transition. Use a deterministic allocation rule with an immutable eligible set and a stored departure commitment. Record enough at departure to reconstruct the same member IDs, paid effort and arrival time in any later observation order or after save/load. A specific NPC who could be observed, intercepted or used by another job first needs exact ownership. Split or resolve that member before the competing work. If reserving a cohort would require making up availability, a path, an item transfer or an individual's past, use the exact resolver for that case.

Materialize by the live activation rules, including retained blocks, complexes and timed activation. An earlier view, encounter from the neighbouring suburb, radio observation or player crossing can require earlier settlement. Allocate arrivals to feasible sites along actual routes. Save the origin, destination, in-flight stock, required memberships and sampling state. Audit the same rules under rapid crossings and repeated views. The existing resolver remains available as a fallback. A live implementation would require its own explicit selector, ownership tests and save design.

## Parallel comparison

1. **Offline forecast.** Use recorded B11 development observations and blocked, already observed seed comparisons. Estimate next-day band transitions with a common age, configuration and local-population baseline. Add time in band, then neighbouring state, then both. Score multiclass Brier loss, dwell lengths, directional errors, false persistence, calibration, and performance by source band and preset. Check whether the effects survive on both policies. Report extreme bands separately and show cases of rapid reversal. This tests the forecast. It does not establish causal influence or a simulator's balance.
2. **Conserved flows.** Compare a deterministic exact fixture with a ledger of feasible border movements. Include an empty GREY neighbour, a repairable one, a GREEN refuge near capacity, a contested border, and travel interrupted by a player. Audit simultaneous departures, overlapping activity, partial trips, failed arrivals and dormant, downed and revivifying actors. Compare route costs, pool size, exact exceptions and identity checks. Daily B11 snapshots alone cannot identify migration separately from deaths and treatment.
3. **Opt-in live comparison.** Compare the existing four B11 controls and the two candidate approaches under ORIGINAL and REVISED in a separately authorized stage. The existing statistical plan samples feasible work at actual sites until the next interruption. The suburb approach chooses district work and migration first, then allocates them to sites and people. Match input saves, seeds and player behaviour. Use the S0 correctness and cost budgets and the same recovery and intervention endpoints. Assess whether the larger groups save work after route allocation, interruptions and materialization. Report where local agency or service contacts degrade.

The S5 seed registry stays closed during exploratory work. An offline forecast can be compared with the archived feasibility work now. A comparison of two live statistical resolvers needs both implementations and the same matched scenarios.

## Parallel stages

Use the corresponding [statistical stage requirements](statistical-simulation-prompts.md) and carry the two candidates forward with the same control inputs.

| Stage | Suburb prototype deliverable | Comparison |
| --- | --- | --- |
| S0 · Reference | Offline band forecast and tests against the B11 cities | Persistence, local state, dwell time, adjacency and their combination. Share the S0 timings and evaluation registry. |
| S1 · Ownership and time | Shadow border ledger with real reservations, in-flight records and order-independent materialization | Save, reload, interrupt, cross twice and switch back. Audit every reserved identity, position, time, AP and item. |
| S2 · One encounter | One suburb border links a lab, a treatment site, shelter and an approaching hunter group | Match exact play, the existing HYBRID and the site-based prototype on success rates, paid failures, contact, trip costs and split/reload behaviour. Include fresh and maintained approaches. |
| S3 · Distant city | Sparse suburb work beyond radius 10, with feasible site allocation and active materialization | Compare route, group, exception and handoff cost on the same openings and late cities. Start with the six-second screening budget. |
| S4 · Natural recovery and influence | Calibrate and freeze the prototype using development campaigns | Match ordinary release, absent and present profiles, paid interventions and both sides' held recoveries. Compare connected and separated recovery fronts at equal effort. Use the registered service and endgame definitions. |
| S5 · Independent validation | Run both frozen candidates, both policies and the four B11 controls | Open the same reserved seeds only after the compared versions and hypotheses are frozen. Publish all results, including costs of early observations and the effect of materialization on local play. |

## S0 prototype results

The [prototype](../tools/study_suburb_transitions.py) forecasts the next daily B11 suburb band from yesterday's actual state. It is separate from the Godot resolver. It uses B11's local population and held-shelter bins, camp age bands and a fixed weight of 12 for each finer table's prior. Dwell buckets are 1, 2–3, 4–7 and at least 8 days. Adjacency uses shared edges in the archived suburb order and counts GREEN, GREY with hunters, GREY without hunters and RED with hunters. Each is capped at two. This is geographic exposure. The transport stage will need directed traversability and capacity.

The fit used 23,440 suburb-days on B11 development seeds 23, 307 and 4815. The comparison used another 23,440 suburb-days from 32 archived cities on 10973 and 84239. Both comparison seeds are already observed. The new S5 set is still unopened. The original feasibility study scores changes in people and shelters. This comparison evaluates the same candidate features on the common five-band outcome.

| Forecast | Mean Brier per city | Pooled Brier | Pooled log loss | Cities with lower Brier than local |
| --- | ---: | ---: | ---: | ---: |
| Preserve yesterday's band | 0.390855 | 0.462457 | — | 1 / 32 |
| Local state | 0.274721 | 0.311531 | 0.554810 | Reference |
| Local state and dwell | 0.272522 | 0.307977 | 0.553310 | 22 / 32 |
| Local state and adjacency | 0.275260 | 0.310534 | 0.555593 | 13 / 32 |
| Local state, dwell and adjacency | 0.273682 | 0.308696 | 0.558619 | 17 / 32 |

Dwell lowered mean Brier for both archived seeds and was essentially flat on Hard. Adjacency alone slightly improved pooled Brier and worsened the per-city average. The combined forecast made fewer forecasts that incorrectly retained yesterday's band than local state alone (3,804 versus 4,047), while incorrectly predicting more changes (1,096 versus 846). Its worse log loss exposes more high-confidence errors.

Observed RED transitions dropped from 38.6% after one day to 1.2% after eight or more. ORANGE transitions dropped from 36.7% to 13.3%. GREEN fell from 81.4% after one day to 28.6% after four to seven days, with only two longer observations. GREY had just 26 observations. The combined fit substantially overpredicted exits in all three observed GREY duration buckets. These results support retaining dwell as a tested feature. They leave the proposed stability and influence of the two extreme bands unverified.

The categorical sampler passed a 20,000-draw distribution and seeded replay check. A second run reproduced the compressed [raw forecasts](../reports/neighbourhood-s0-forecast.jsonl.gz) byte-for-byte. S0 compares forecasts only. Travel, persistent identity, materialization and Godot CPU remain gates for later stages.

```powershell
python -B godot/tools/study_suburb_transitions.py --output godot/.runtime/suburb_s0_retry.jsonl.gz
```
