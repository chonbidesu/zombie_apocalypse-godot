# NPC behaviour progress

[Design and metric definitions](npc-behaviour-design.md) · [Performance and balance baseline](npc-behaviour-baseline.md) · [World simulation history](world-simulation-progress.md)

**Current status · B1 complete.** LEGACY and ORIGINAL remain the defaults. REVISED now protects essential equipment and budgets local outdoor work. [B1 results](npc-behaviour-baseline.md#b1-measurements) include the cost in missed DNA income.

## B0 · Diagnostics and reproducible reference · 28 December 2026

* Reviewed Stage 10, the survivor investigation, prior balance experiments, recovery, movement, perception, progression, service, collective schedules and world events. Recorded the [level differences](npc-behaviour-design.md#where-decisions-diverge).
* Added the independent policy setting, extended the headless [campaign observer](../tests/npc_behaviour_diagnostic.gd) and shared the existing [opportunity fixtures](../tests/npc_behaviour_opportunities.gd). The observer measures AP, eligible work, inventory, injuries, funding and patient outcomes by occupation, level and current form. No save schema or migration change.
* [Seventeen suites](../reports/npc-behaviour-b0-regression.jsonl) passed 9,433 checks. All 276 ORIGINAL observations and eight campaign hashes matched Stage 10. All 420 paired fixture runs and the four Medium policy comparisons through day seven agreed. The [verifier](../tools/verify_npc_behaviour.mjs) rechecks the archived subset. The original fixture runner also independently reproduced its 210 rows.
* [Isolated days](../reports/npc-behaviour-b0-performance.jsonl) used 30.52–30.86 CPU seconds in LEGACY and 7.44–7.55 in HYBRID. The eight hashes matched Stage 10. Timings vary with host load.
* [Malton weeks](../reports/npc-behaviour-b0-campaigns.jsonl) yielded 5.88 / 2.38 XP per survivor-day in LEGACY / HYBRID. HYBRID lost 27 funded skill opportunities to death and recorded 1,082 outside human deaths. Six LEGACY patients stood on Medium and five reached observed safety. No HYBRID patient received an injection.
* Later stages should compare one authorized change at a time against ORIGINAL within the same mode and seed. Check output per living day, cap time, mortality, unresolved waits, armed readiness, technician survival and CPU together. The [Stage 10 proposals](world-simulation-survivors.md) remain proposals. Reserve 10973 and 84239 for independent validation. Full-size late cities, moving-player exposure, long-term safety after revival, wake stalls and historical identity checks remain unresolved.

## B1 · Essential inventory and outdoor safety · 28 December 2026

* Audited automatic disposal, gifts and direct requests. Added donor validation, duplicate cleanup, shared local AP estimates and retreat in detailed, collective and existing event work. The [design](npc-behaviour-design.md#b1--revised-only) records the eight-AP margin and optional v10 actor objective. No migration, player control, reward, zombie or clock changes.
* [22 suites](../reports/npc-behaviour-b1-regression.jsonl) passed 9,942 checks including 233 [B1 checks](../tests/survivor_b1_opportunities_test.gd). Inventory UI assertions ran without screenshots. ORIGINAL matched all 210 B0 controls. REVISED completed the same controls, 32 audited Malton observations and four reloads. See the [paired results and CPU measurements](npc-behaviour-baseline.md#b1-measurements).
* In LEGACY / HYBRID all 560 starting assistants per mode retained scanners. Standing assistants rose from 469 / 200 to 499 / 554. DNA XP changed from 14,636 / 14,712 to 26,192 / 8,124. The untagged strategic controls returned on the next round after sampling without attacking.
* HYBRID lost 1,647 samples and ended with just one standing technician. Both modes lost overall survivor XP per living day. Check productive opportunities independently of survival before changing defaults. A breach after entry or long wait between collective moves remains hazardous. Syringe stockpiling, revive expeditions, cadence changes, holdouts and longer comparisons are deferred.
