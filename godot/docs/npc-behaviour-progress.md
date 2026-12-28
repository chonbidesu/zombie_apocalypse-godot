# NPC behaviour progress

[Design and metric definitions](npc-behaviour-design.md) · [Performance and balance baseline](npc-behaviour-baseline.md) · [World simulation history](world-simulation-progress.md)

**Current status · B0 complete.** LEGACY and ORIGINAL remain the defaults. REVISED is an equivalent experimental selection. No revised decisions have been implemented.

## B0 · Diagnostics and reproducible reference · 28 December 2026

* Reviewed Stage 10, the survivor investigation, prior balance experiments, recovery, movement, perception, progression, service, collective schedules and world events. Recorded the [level differences](npc-behaviour-design.md#where-decisions-diverge).
* Added the independent policy setting, extended the headless [campaign observer](../tests/npc_behaviour_diagnostic.gd) and shared the existing [opportunity fixtures](../tests/npc_behaviour_opportunities.gd). The observer measures AP, eligible work, inventory, injuries, funding and patient outcomes by occupation, level and current form. No save schema or migration change.
* [Seventeen suites](../reports/npc-behaviour-b0-regression.jsonl) passed 9,433 checks. All 276 ORIGINAL observations and eight campaign hashes matched Stage 10. All 420 paired fixture runs and the four Medium policy comparisons through day seven agreed. The [verifier](../tools/verify_npc_behaviour.mjs) rechecks the archived subset. The original fixture runner also independently reproduced its 210 rows.
* [Isolated days](../reports/npc-behaviour-b0-performance.jsonl) used 30.52–30.86 CPU seconds in LEGACY and 7.44–7.55 in HYBRID. The eight hashes matched Stage 10. Timings vary with host load.
* [Malton weeks](../reports/npc-behaviour-b0-campaigns.jsonl) yielded 5.88 / 2.38 XP per survivor-day in LEGACY / HYBRID. HYBRID lost 27 funded skill opportunities to death and recorded 1,082 outside human deaths. Six LEGACY patients stood on Medium and five reached observed safety. No HYBRID patient received an injection.
* Later stages should compare one authorized change at a time against ORIGINAL within the same mode and seed. Check output per living day, cap time, mortality, unresolved waits, armed readiness, technician survival and CPU together. The [Stage 10 proposals](world-simulation-survivors.md) remain proposals. Reserve 10973 and 84239 for independent validation. Full-size late cities, moving-player exposure, long-term safety after revival, wake stalls and historical identity checks remain unresolved.
