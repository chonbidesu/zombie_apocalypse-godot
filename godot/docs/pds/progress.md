# PDS progress and handoff

**Next eligible stage is 1.** Planning only. No runtime work, PDS test results, measurements or save migration yet. The next request can simply be “Proceed with implementing Stage 1 based on the implementation document.”

## Starting in a new chat

1. Read the [project instructions](../../../AGENTS.md#choosing-the-stage-in-a-fresh-chat), this file, the [implementation document](../population-dynamics-implementation-plan.md) and the [original brief](../POPULATION_DYNAMICS_EXPERIMENT.md). The plan includes subsequent owner decisions that supersede conflicting proposals. Use the checkout for shared game rules. No old chat is required.
2. Identify the requested row. Follow its link for scope, files, algorithms, dependencies and exit tests. Earlier gates are cumulative. Read its latest record if resuming, the most recent prerequisite evidence and any applicable protocol, results and manifest. Check the current files, dirty tree, actual tools and evidence. Resolve stale paths and document discrepancies. A missing future module is normal before its stage.
3. Implement only the requested stage. Preserve unrelated work. A stage request authorizes that stage without another approval round. If prerequisites are missing, record the exact gap and its impact. Never silently skip a gate, invent a pass, redo a whole earlier stage or advance into the next one.
4. Use only dedicated PDS fixtures and isolated common rule checks. Keep HYBRID and REVISED outside the work, including comparisons, shared benchmark runs, evidence and calibration. Avoid broad test switches. See [commands and output layout](../population-dynamics-implementation-plan.md#execution-after-approval). Examples targeting new modules apply only once those modules exist.
5. Finish with the [checklist](#finishing-a-stage). Preserve the original brief and prior evidence. No release, default switch, public save conversion, Git commit, merge or push follows from a stage request.

## Stage register

The prerequisite column identifies the preceding gate. Every earlier stage must also have passed. Keep 9, 9A and 9B separate. Update the status cell with a link to the latest record after each attempt. Use Ready to start, Pending, In progress, Blocked, Failed or Passed. Mark the next row ready only after the required evidence exists. The first line of this file must always say what a fresh chat can do next.

| Stage | Scope in the plan | Requires | Status | Evidence to carry forward |
|---|---|---|---|---|
| 1 | [Audit and instrument](../population-dynamics-implementation-plan.md#stage-1-audit-and-instrument) | Stage request | Ready to start | Rule matrix, type census, scan guards, runner, timing overhead and protocol |
| 2 | [Ledger and ownership](../population-dynamics-implementation-plan.md#stage-2-ledger-and-ownership) | 1 | Pending | Seven-state census, conserved budgets, stable membership, anchors and fuzz tests |
| 3 | [Danger and topology](../population-dynamics-implementation-plan.md#stage-3-danger-and-topology) | 2 | Pending | Five bands, pressure and exposure, directed access, slow census agreement |
| 4 | [Migration kernel](../population-dynamics-implementation-plan.md#stage-4-migration-kernel) | 3 | Pending | Conserved one-hop flows, depletion, drift, damping and symmetry |
| 5 | [Conversion and recovery](../population-dynamics-implementation-plan.md#stage-5-conversion-and-recovery) | 4 | Pending | Human counts, service eligibility, transitions, deadlines and conditional odds |
| 6 | [Progression, supply and built environment](../population-dynamics-implementation-plan.md#stage-6-progression-supply-and-built-environment) | 5 | Pending | Site work, repair anniversaries, AP, supply and progression feasibility |
| 7 | [Neighbourhood activation](../population-dynamics-implementation-plan.md#stage-7-neighbourhood-activation) | 6 | Pending | Fixed patch, zero distant individual decisions and seven-day CPU traces |
| 8 | [Block tier](../population-dynamics-implementation-plan.md#stage-8-block-tier) | 7 | Pending | Mixed ownership, conservative splits, remaps and cadence agreement |
| 9 | [Moving local area](../population-dynamics-implementation-plan.md#stage-9-moving-local-area) | 8 | Pending | Moving footprint, pins, quick returns, identity and reconstruction stress |
| 9A | [Territorial memory and shared movement](../population-dynamics-implementation-plan.md#stage-9a-territorial-memory-and-shared-movement) | 9 | Pending | Ruin cycle, reserve, anti-farming, local flow, influence and victory clocks |
| 9B | [Player revival and relative progression](../population-dynamics-implementation-plan.md#stage-9b-player-revival-and-relative-progression) | 9A | Pending | Legal player revival, queue fairness and varied earned capability |
| 10 | [Queries, worker and saves](../population-dynamics-implementation-plan.md#stage-10-queries-worker-and-saves) | 9B | Pending | Interactive PDS-only launcher, bounded queries, worker and checkpoint replay |
| 11 | [Standalone calibration](../population-dynamics-implementation-plan.md#stage-11-standalone-calibration) | 10 | Pending | Frozen protocol, validation, legal campaigns, uncertainty, failures and play review |
| 12 | [Performance and experiment cutover](../population-dynamics-implementation-plan.md#stage-12-performance-and-experiment-cutover) | 11 | Pending | Frame, CPU, memory and soak gates with opt-in scheduler only |

## Decisions to preserve

- Only nearby NPCs decide individually. Both distant tiers operate on grouped opportunities. Keep identities, the human census, player-facing facts, real blocks, outcomes and game time authoritative. Reconstruct private details from elapsed game time and intervening changes. A short return, save/load, camera movement or repeated query cannot reroll anyone.
- RED means high zombie pressure with failed defences. GREY means widespread completed ruin, even while densely occupied. Target depletion promotes outward movement. Humans may return and repair. Holding ruins raises actual repair debt and can draw zombies back for quiet rest. Keep the ordinary zombie AP rule. No scripted wave, new sleep buff, forced balance or replacement NPCs.
- Zombie victory needs simultaneous stable GREY everywhere and nobody left human, including player and revivifying actors. Keep human victory, player attribution, natural control, reserve and world outcomes distinct. The strict local majority of susceptible sites and five-day joint confirmation are **starting hypotheses**. Test and report them as such.
- Keep saves and launch paths separate. Before any future public deployment require safe conversion of all supported versions, preserved originals, validation and rollback. See the [conversion gate](../population-dynamics-implementation-plan.md#future-public-save-conversion). No stage here authorizes converting user saves.
- Success includes CPU cost, visible continuity, balance, player agency, both campaigns and resistance to exploits. Preserve uncertainty and failed cases. Report missing play feedback honestly.

### Finishing a stage

Update this register and append one dated record below on every completed, partial, blocked or failed attempt. Keep the status, next eligible request and evidence links consistent. If a check was infeasible or inapplicable, say why. An unrun required gate cannot pass. Update the implementation document when decisions change, retaining rationale and indicating what is implemented. Stage 1 establishes `docs/pds/protocol.md`. Stage 11 produces `docs/pds/results.md`. Stage 12 documents the opt-in launcher in `docs/pds/README.md`. Paths here are relative to `godot/`.

Preserve raw runs in distinct `reports/pds/<protocol>/<build>/<run-id>/` directories. Link relative paths from this file, note ignored or machine-local data explicitly, and keep enough commands, summaries, seeds and environment information here to resume even if raw files are unavailable. Separate trial inputs, observed results and proposals. Keep validation seeds sealed until the declared validation stage.

Use this structure for each entry. Replace brackets with actual findings. Link the row to the new heading. Remove empty placeholders.

```markdown
### YYYY-MM-DD Stage X attempt N

**Status** [Passed, In progress, Blocked or Failed]. **Next eligible request** [stage or exact prerequisite].

- Scope and starting state — revision, dirty paths, prerequisite evidence and build.
- Changes — files, interfaces, algorithms, decisions, plan deviations and rationale.
- Verification — exact commands from repository root, working directories, engine, fixtures, seeds, protocol and configuration.
- Results — measured versus required values, denominators, uncertainty, failures and first divergence. Include CPU, wall time, memory and counters when relevant.
- Evidence — links to manifests, logs, traces, test results, replay/checkpoint and reproduction steps.
- Impact — continuity, game rules, visible gameplay, balance, exploit risk, isolation, saves and rollback.
- Remaining work — unresolved failures, risks, deferred decisions and where the next chat should start.
```

## Chronological record

### 2027-01-01 Planning and owner clarifications

**Status** Planning complete. **Next eligible request** Stage 1.

- Reviewed the brief and shared Godot game contracts at `d39d3aca6c48dd4efdef7d68b8dc24a3fb7db3e7`. Preserved the original proposal. Added stage selection to the root instructions, updated the implementation plan and created this handoff.
- Adopted the RED → GREY sequence, target depletion, conditional human reclamation, ruin-age deterrence, late zombie return, whole-city zero-human check, inexpensive unseen continuity and future conversion requirement. The plan distinguishes these decisions from provisional tuning values.
- Static audit only. Grouping [Malton](../../assets/maps/malton.json) by suburb with [outdoor exclusions](../../scripts/catalog.gd) and [ruin eligibility](../../scripts/simulation.gd) gives 100 districts and 5,201 susceptible buildings. Strict district majorities sum to 2,678 completed ruins from an intact start. Stage 1 must reproduce this with live rules. The calculation describes static map feasibility only.
- No implementation, automated game tests, calibration runs, runtime benchmarks or user save operations. Begin with [Stage 1](../population-dynamics-implementation-plan.md#stage-1-audit-and-instrument) and the isolated rule fixtures. Do not start Stage 2 in the same request.
