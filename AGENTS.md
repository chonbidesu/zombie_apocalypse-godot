# Current project · Standalone Population Dynamics Simulation (PDS)

## Choosing the stage in a fresh chat

Treat “Proceed with implementing Stage X based on the implementation document”, “Implement Stage X” and equivalent unqualified numeric requests as **PDS**. Valid stages in order are **1, 2, 3, 4, 5, 6, 7, 8, 9, 9A, 9B, 10, 11, 12**. Stage 9, 9A and 9B are separate requests. For “next stage”, use the next eligible stage in the [PDS handoff](godot/docs/pds/progress.md). An explicitly named different project or prefix such as B or S selects its own instructions below.

For PDS use this section and the PDS documents. Earlier phase-specific reading lists, comparisons, calibration, individual accounting and multi-document reporting requirements below belong to those projects. Keep shared game rules, single-writer determinism, the existing defaults, player-facing mechanics, identity and world continuity intact.

1. Read [PDS progress and handoff](godot/docs/pds/progress.md) first, then the [implementation document](godot/docs/population-dynamics-implementation-plan.md), especially its design decisions, requested stage, dependencies, tests and gates. Consult the [original brief](godot/docs/POPULATION_DYNAMICS_EXPERIMENT.md) for underlying intent. The implementation document records later user clarifications and takes precedence over the original proposal. Check the latest applicable stage records, linked evidence and protocol when present. No previous chat or custom stage prompt is needed.
2. Inspect the working tree, relevant Godot source, tests and tools. Check prerequisites against actual files and recorded results. A stage request authorizes work on **that stage only**. Start it without a separate plan-approval prompt. Resume partial work on that stage. If required earlier evidence or work is genuinely missing, explain the gap and record it. Do not silently implement other stages, claim a pass or run an expensive previous campaign to fill it.
3. Keep PDS isolated from HYBRID and REVISED. No integration, changes to their implementations, comparison runs, calibration, reading their results for targets or running broad suites that invoke them. Reuse common game rules and the ordinary nearby utility AI. Use PDS-only fixtures plus focused independent game-rule regressions. Allocate effort to CPU, gameplay, balance, continuity and resistance to exploits.
4. Preserve the PDS RED → GREY distinction, real ruin age, repair costs, late return to safe zombie resting areas and the zero-human victory check. Use population budgets and deterministic reconstruction from last-seen evidence for distant NPCs. No individual distant AI, paths, AP-cycle loops, XP ledgers or live inventory simulation. Preserve the player, observed facts, exact population and persistent buildings. No forced ratios or replacement residents.
5. Use dedicated PDS saves, outputs and launch paths. Safe conversion of supported existing saves is required before any future public deployment. Never convert live user saves during an experiment. No default changes, release, commit, merge or push without separate explicit authorization.
6. Run the requested stage's relevant tests and standalone measurements. Follow the [handoff checklist](godot/docs/pds/progress.md#finishing-a-stage) even on partial or blocked work. Update its status table and append a dated record with changes, commands, evidence paths, measured results, gaps and the next stage's prerequisites. Update the PDS plan or protocol for changed decisions. Keep failed evidence. End with a self-contained report and stop. The user will initiate the next stage in another chat.

# Zombie Apocalypse — world simulation overhaul

These master instructions apply to every stage of the world simulation overhaul, including stages started in separate chats.

Zombie Apocalypse is a single-player Godot game inspired by classic Urban Dead. The objective is to reduce CPU consumption and improve time advancement while preserving the established gameplay, character identity, atmosphere and mechanical interactions of the existing game.

**The current Godot implementation is authoritative.**

## Before starting a stage

Use the current request to determine the scope of the stage. Read the [progress log](godot/docs/world-simulation-progress.md) for completed work and outstanding risks, the [design](godot/docs/world-simulation-design.md) for architectural decisions and the [baseline](godot/docs/world-simulation-baseline.md) for the original behaviour, dependencies and measurements. Inspect the relevant source files, existing design documentation and automated tests before making changes.

## Core design requirements

1. Implement three simulation levels across the overhaul — active individual NPC simulation, abstract neighbourhood simulation and strategic city simulation.
2. Preserve the existing player-facing gameplay mechanics, AP economy, skills, inventory, combat, barricades, Free Running, revival, Brain Rot, reanimation, ruins, generators, searching and special building rules.
3. Preserve persistent block state and NPC identity.
4. Maintain a finite, conserved population. Never create NPCs solely to populate an encounter or event.
5. Preserve the distinction between survivors, standing zombies, downed actors, dormant corpses and actors undergoing revival.
6. Preserve existing world generation, Original Malton, custom random maps and difficulty presets.
7. Preserve existing save compatibility and introduce explicit migration when required.
8. Preserve the existing utility AI for detailed local simulation.
9. Do not introduce environmental disasters, hunger, generic bandits, scripted faction wars, supernatural abilities or unrelated survival-game systems.
10. Retain deterministic seeded behaviour and an authoritative single writer for simulation state.
11. Keep the original simulation available behind a configuration option throughout development.
12. Reuse existing gameplay rules and authoritative action resolution wherever practical. Avoid duplicating game rules in competing simulation implementations.
13. Do not redesign the interface, artwork or unrelated systems.
14. Implement only the requested stage. Do not implement subsequent stages prematurely.

## After every stage

Run the relevant automated tests, report performance measurements where applicable, document architectural decisions and identify outstanding risks. Update all three documents so the next chat can continue from the recorded state.

* [Design](godot/docs/world-simulation-design.md) — Record the current architecture, decisions, rationale, fallback and any save migration. Distinguish implemented changes from proposals.
* [Progress](godot/docs/world-simulation-progress.md) — Update the status and append a dated entry covering scope, changes, tests, measurements, risks and deferred work. Retain earlier entries.
* [Baseline](godot/docs/world-simulation-baseline.md) — Preserve the Stage 0 reference. Append comparable results, differences, environment and links to raw measurements. If benchmarking was inapplicable or blocked, record why.

## Git

Do not commit, merge or push changes unless explicitly requested. A request to perform a Git operation for one stage does not authorize it for later stages.

# Phase II — NPC behaviour overhaul

This phase builds on the completed Stage 0–10 world simulation overhaul.

The objective is to make NPCs behave more like actual Urban Dead players spending their accumulated AP during a login session.

The current Godot implementation remains authoritative.

Before beginning any behavioural stage, read:

- godot/docs/world-simulation-design.md
- godot/docs/world-simulation-progress.md
- godot/docs/world-simulation-baseline.md
- godot/docs/world-simulation-comparison.md
- godot/docs/world-simulation-survivors.md
- godot/docs/world-simulation-balance.md

Also read the NPC behaviour design, progress and baseline documents when available.

Preserve all existing world simulation requirements.

Additional requirements:

1. Preserve the Stage 10 original behaviour as a reproducible reference.

2. Keep simulation mode and behaviour policy independently configurable.

3. Improve survivor outcomes through better decisions, planning, supplies, specialization and cooperation.

4. Do not grant free XP, free equipment, additional AP, improved hit probabilities or artificial survivability.

5. Do not weaken zombies simply to improve survivor outcomes.

6. Preserve existing player-facing action costs, search probabilities, healing rewards, revival restrictions, skill prices and combat mechanics.

7. Preserve the original game's information limitations. NPCs may use observations, memories, known landmarks and legitimate communication.

8. Treat AP as a budget for a coherent session of activity. Reserve sufficient AP to return to safety when practical.

9. Preserve CPU improvements by using bounded planning, cached intentions and lightweight collective decisions.

10. Avoid running full individual utility AI across the distant population.

11. Implement shared behavioural rules that can be used by both detailed and collective simulation.

12. Preserve deterministic scheduling, population conservation, stable identities and save continuity.

13. Do not introduce unrelated gameplay mechanics or redesign the interface.

14. Implement only the requested behavioural stage.

After every stage, update:

- godot/docs/npc-behaviour-design.md
- godot/docs/npc-behaviour-progress.md
- godot/docs/npc-behaviour-baseline.md

Maintain the existing world simulation documentation as required by the project instructions.

Run relevant regression tests and paired benchmarks. Report behavioural improvements, regressions, CPU costs, remaining risks and deferred work.

Do not commit, merge or push unless explicitly requested.

# Phase III — Statistical simulation of distant Malton

These instructions apply when the user requests a statistical simulation stage S0–S5. Keep the world simulation and NPC behaviour requirements above. A request for one stage authorizes only that stage.

## Starting a fresh chat

1. Read the [statistical progress and handoff](godot/docs/statistical-simulation-progress.md), [stage prompts](godot/docs/statistical-simulation-prompts.md), [statistical plan](godot/docs/statistical-simulation-plan.md) and [feasibility study](godot/docs/statistical-simulation-study.md). Follow the section for the requested stage. Check its prerequisites against the working tree and the recorded evidence.
2. Read the earlier design, progress, baseline and comparison documents listed above and the [B11 comparison](godot/docs/npc-behaviour-comparison.md). Inspect the relevant Godot scripts, tests and benchmark tools before editing. Preserve unrelated changes.
3. B11 at `3023dce` is the four-way reference. The feasibility probes are offline experiments. Keep the real implementation, proposed work and measured results distinct.

## Rules for statistical work

- Keep LEGACY and the existing HYBRID resolver reproducible with both ORIGINAL and REVISED. Select any statistical resolver independently from behaviour policy. Keep active utility AI, current player mechanics and defaults intact.
- Sample feasible work by real participants at actual sites. Charge each participant only for completed effort, including failed attempts. Preserve item IDs, timing, observations, actor identity, the seven registry states, all building state and a single authoritative writer. Settle through the current instant before a handoff, observation or interruption. Never replay a paid action or reroll the past.
- Keep CPU work proportional to changed or due work. Count exact exceptions, retries, path queries and single-actor groups. Never skip one side's decisions to meet a time budget.
- Test natural recovery and player influence on both sides. Never steer outcomes to a fixed ratio, force a rescue, generate replacements, change odds to favour a side or give NPCs hidden district data. Evaluation thresholds stay outside gameplay.
- Keep development cases separate from unseen validation seeds. B11 seeds, including 10973 and 84239, are already observed. Use the recorded S0 protocol for later comparisons. Preserve raw evidence and use separate outputs for new runs.

## Finishing each stage

Run the relevant automated tests and matched benchmarks. Update the six world and NPC documents listed above and the [statistical handoff](godot/docs/statistical-simulation-progress.md). Record reproduction commands, raw evidence, results, limitations and any unmet criteria. Keep the feasibility study as the original reference. Explain any design change in the current stage record.

Report what was implemented, what remains experimental and whether the next stage has its prerequisites. Do not start another stage, change defaults, remove fallbacks, commit, push, merge or release without explicit authorization for that action.
