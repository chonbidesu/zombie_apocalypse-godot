# PDS protocol 1 · 2027-01-01

## Scope and freeze

The Stage 1 profile is `audit-v1`. This protocol precedes the first timed test. Use only the isolated recording fixture, the current shared action rules and the ordinary serial GDScript utility planner. Exclude other simulation and policy workloads, including historical measurements. No change to project settings. No live save is an input. The [implementation plan](../population-dynamics-implementation-plan.md#standalone-evaluation) defines the provisional later gates. Revisions need a dated rationale before collecting new evidence.

Reference build at freeze is Windows 11 Home 10.0.26300 x64, i5-13400F, 16 logical processors, 16,604,980 KiB usable physical memory, Balanced, RTX 4060 driver 32.0.16.1088, desktop 1920×1080. Project 0.2.4 at `6043c86435b094b6879b49af64e0720f1d3f299a` plus the Stage 1 sources fingerprinted in each manifest. The shared scripts, assets, tests and project settings match the planning reference. PowerShell 7.7.0 and .NET SDK 11.0.100. Godot official editor debug runtimes, headless dummy display, imported cache, one game writer. No rendered samples. SHA-256 pins follow.

| Build | Engine binary | Console launcher |
|---|---|---|
| 4.7.2.stable.mono.official.ed1daf0bf | 45336315EB6F1A52A8923BC4F2CE8079A03DC4939DCB7D531047890F1F7CDFAB | 2445D009A5E0474FC7064B9767100E9D2C09521890AC5625476BFB81CF03F2D4 |
| 4.7.2.stable.official.ed1daf0bf | AB1824F85BFD8E0E4128182C000C4003A3E042245B2967848D089B2A04B22424 | C8F0A6BC45A19B33541501E57F6F7CD972AB18453743266339D495CBBE846643 |

Malton JSON SHA-256 is `4B55DA7CDBC67AADAC36BC51D4DB6E1C58E995165AFAB66A859555C491D57D92`. Recompute from generated blocks by suburb using live susceptibility. Require 10,000 blocks, 100 suburbs, 5,201 susceptible buildings and 2,678 summed strict majorities. Report empty denominators separately. These are feasibility counts. No territorial classification runs here.

## Stage 1 evidence

- Use fixed fixture seed 731021. Repeat the contract twice with counters disabled and twice enabled on each engine. Compare full-precision state checkpoints, game RNG draws, event order and final RNG state. Identify the first divergence. Trace enabled in all four passes. The separate timing probe checks a lightweight path. Generated geography, names and descriptions use private deterministic streams and are checked through the generated state. No RNG draws to observe a state.
- Reject unknown, repeated, incomplete or conflicting arguments and unsupported profiles. Require a valid case, nonempty successful checks, clean engine logs, isolated output, complete replay agreement, zero missing action mappings and zero out-of-scope dispatches. Exercise forbidden remote dispatch and scan guards with deliberate negative controls. The contract uses labelled audits of shared loops. There is no distant simulation or gameplay launcher.
- Time only the observer microbenchmark. Use the engine process itself, excluding the console wrapper, startup, generation, warm-up, hashing and report writes. Measure Windows user and privileged processor time via System.Diagnostics.Process deltas across all threads between ready/go and completion, with a boundary handshake outside each transaction. Record OS clock granularity and handshake/scheduling noise. Godot Time.get_ticks_usec measures inner elapsed time and exclusive nested scopes. Stopwatch measures the outer wall window. Collect peak working set separately. Allocation churn unavailable. Record current background load for context.
- Use the same deterministic query loop uninstrumented, with disabled calls, with counters and scopes, and with counters plus buffered trace. Warm each mode, rotate order across five repetitions and report individual samples plus median, nearest-rank p95, p99 and maximum. Report incremental cost per iteration and verify identical result and RNG state. Timing is descriptive. No performance or percentage saving claim for a city, UI or previous experiment.

## Inputs and validation custody

The development sequence is 731021 + 101i for 0 ≤ i < 12. Use separate deterministic streams for future replicated fixtures. Generate one independent validation envelope with 32 distinct OS-random seeds in a reserved high integer namespace disjoint from previous short seeds, development and fixture inputs (including 4815, 10973 and 84239). Distinct low 32 bits protect against accidental narrowing. Reject duplicate generation keys. Store only a checksum, count and generation policy in readable evidence. Seal the seed manifest with Windows current-user data protection, locally, once. Never print or open its contents in this stage. Preserve the protected file and account access. A lost envelope requires a documented replacement before validation.

Freeze cases, build, coefficients, campaign rules, estimators and denominators before opening the holdout in Stage 11. Retire examined validation sets. Use the [trial design](../population-dynamics-implementation-plan.md#trial-design) and [statistical gates](../population-dynamics-implementation-plan.md#statistical-gates) for later campaigns. Seed is the independent unit. No validation tuning or silent clamping.

## Absolute budgets fixed before tuning

Carry forward the [performance gates](../population-dynamics-implementation-plan.md#performance-gates) with their complete fixture definitions.

| Later fixture | Required budget |
|---|---|
| Natural, stationary, headless, seven days, five seeds | Median process CPU at most 2, 3, 5 and 12 s per day for 250, 500, 1,000 and 4,000 NPCs. At 4,000 require wall p95 ≤18 s/day. |
| Rendered ordinary, traversal and recovery | Three runs each, 1536×864, VSync off, 60 cap, 10 s warm-up, ≥120 s or ten 12-AP cycles. Mean ≥59.5 FPS, frame p99 <18 ms, max <20 ms including transitions. Uninterrupted speed ≥95%. |
| Local pressure and synchronized deadlines | Main simulation p99 ≤4 ms, input commit p99 ≤1 frame, no growing backlog. Separately exercise 200 colocated and 6,000 IDs for correctness and liveness. |
| Storage and recovery | At 4,000 additional live storage ≤128 MiB, publication p99 ≤1 MiB, capture and apply each p99 ≤2 ms, join p99 ≤10 ms. Final 60 of 90 days retained growth ≤8 MiB. |
| Scaling | Zero remote individual work, routine full scans, dropped time or idle membership dependent touches. Report real bursts and exceptions separately. |

## Stage 2 addendum · 2027-01-01

Keep `audit-v1`, both engine pins, existing development seed 731021 and the sealed validation envelope. `-Suite Stage2` repeats the Stage 1 model checks and adds the isolated ledger case. Use generated worlds and synthetic post-action facts only. Require at least 100,000 successful seeded operations per build, independent full checkpoint audits and exact replay of deterministic state across builds. Preserve the first failure. Bad loads must leave the source unchanged. Test guards with deliberate rejections outside successful work.

Measure the generated Malton ledger at 250 and 4,000 NPCs with equal starting counts. Report encoded bytes and the change in Godot static memory after building indexes, per NPC, excluding the existing world. The latter is an allocator estimate. Record sparse cohort and singleton counts before controlled placement. Time isolated round trips of 1, 8 and 32 stable IDs between two otherwise empty remote sites and a pure remote ownership change. Use the same population-independent requests and report accepted ID and bucket counts. Warm each case, rotate five repetitions and use the Stage 1 CPU and wall clocks. Include validation of transaction inputs and maintenance of indexes. Exclude generation, full audits, serialization, setup and file writes from inner timings. No city throughput or live scheduler inference.
