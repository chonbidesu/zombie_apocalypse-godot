# PDS progress and handoff · Stage 3 is ready

Stage 2 passed on both pinned Godot builds. Read the [Stage 2 record](#2027-01-01-stage-2-attempt-1), [protocol](protocol.md) and [Stage 1 audit](stage-1-audit.md). The next eligible request is Stage 3, isolated danger and topology fixtures. No PDS runtime activation or save migration yet.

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
| 1 | [Audit and instrument](../population-dynamics-implementation-plan.md#stage-1-audit-and-instrument) | Stage request | [Passed](#2027-01-01-stage-1-attempt-1) | [Rule matrix and scans](stage-1-audit.md), type census, guards, runner, timing overhead and [protocol](protocol.md) |
| 2 | [Ledger and ownership](../population-dynamics-implementation-plan.md#stage-2-ledger-and-ownership) | 1 | [Passed](#2027-01-01-stage-2-attempt-1) | Seven-state census, conserved budgets, stable membership, anchors and fuzz tests |
| 3 | [Danger and topology](../population-dynamics-implementation-plan.md#stage-3-danger-and-topology) | 2 | Ready to start | Five bands, pressure and exposure, directed access, slow census agreement |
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

### 2027-01-01 Stage 1 attempt 1

**Status** Passed. **Next eligible request** Stage 2, ledger and ownership. All Stage 1 gates have evidence. No later stage started.

#### Scope and starting state

The Stage 1 request was the only prerequisite. Started at `6043c86435b094b6879b49af64e0720f1d3f299a` with existing changes to `godot/docs/statistical-simulation-prompts.md` and an untracked `godot/Malton Reborn/`. Left both untouched. The shared implementation matched the planning reference. Godot import produced 440 unrelated report sidecars and test UIDs. Moved just those new files created during the import to ignored `godot/.runtime/pds-checks/import-sidecars/`. Kept the new PDS UIDs.

Added [config](../../scripts/pds/config.gd), [metrics](../../scripts/pds/metrics.gd), [recording fixture](../../tests/pds/fixture.gd), [census and catalog audit](../../tests/pds/audit.gd), [contract tests](../../tests/pds/contract_test.gd), [headless entry](../../tests/pds/run.gd) and [PowerShell runner](../../tools/pds/run.ps1). The [protocol](protocol.md) was written before timing. The [rule audit](stage-1-audit.md) records exceptions, proposed action handling and scan hazards. No changes to the implementation decisions, ordinary game, settings, controller implementations, UI or public save schema.

#### Verification from repository root

PowerShell 7.7.0, Windows 11 Home build 26300, i5-13400F, 16 logical processors, 16,604,980 KiB usable memory, Balanced power, RTX 4060 driver 32.0.16.1088, .NET SDK 11.0.100. Both official Godot 4.7.2 editor builds at ed1daf0bf, headless debug, imported cache. See the protocol for binary hashes. The runner launches the actual engine binary to measure its process, uses the project as working directory and gives every invocation its own `.runtime/pds/<build>/<run-id>/<case>` application data root. No broad test switch.

```powershell
$Godot = 'C:\Program Files (x86)\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64_console.exe'
$Standard = "$env:USERPROFILE\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe"
$env:APPDATA = Join-Path $PWD 'godot\.runtime\pds-checks'
$env:LOCALAPPDATA = Join-Path $env:APPDATA 'local'
New-Item -ItemType Directory -Path $env:LOCALAPPDATA -Force | Out-Null
# Once for a checkout that needs import
& $Godot --headless --path godot --editor --import --quit *> godot/.runtime/pds-checks/import.log
# The recorded final verification, sequentially
& .\godot\tools\pds\run.ps1 -GodotPath $Standard -Suite Stage1
& .\godot\tools\pds\run.ps1 -GodotPath $Godot -Suite Stage1 -CommonRules
```

The model entry takes `--headless --path godot --script res://tests/pds/run.gd -- --scenario=pds --through=1 --suite=model --case=contract`. Use the wrapper to retain a manifest, test malformed inputs and measure the probe with its CPU sampler. Development fixture seed 731021, profile `audit-v1`. Full parameter lists, environment, Git state and file hashes are in the [standard manifest](../../reports/pds/audit-v1/standard/20270101-232542-bf440117/manifest.json) and [.NET manifest](../../reports/pds/audit-v1/mono/20270101-232613-449edcf4/manifest.json). Both input digests are `B4160BAF788FD0F1E802684283FD8F433D073A686D1BC95A87D133B7DF5DA274`. All raw reports and the sealed input are ignored, machine-local data in `godot/reports/pds/audit-v1/`. Preserve that directory on this machine.

#### Results

- [Standard](../../reports/pds/audit-v1/standard/20270101-232542-bf440117/contract/checks.json) and [.NET](../../reports/pds/audit-v1/mono/20270101-232613-449edcf4/contract/checks.json) each passed 1,433 checks across 36 fixtures run four times. Each repetition has 357 assertions plus one worker observer check when enabled. Three additional replay comparisons per build. Each wrapper rejected nine malformed invocations and a duplicate output directory with exit 2, preserving the earlier result. No unexpected script errors, invalid states, missing classifications or alternate dispatches.
- Each pass recorded 2,714 trace rows and 1,632 shared world RNG draws. All eight [checkpoint](../../reports/pds/audit-v1/mono/20270101-232613-449edcf4/contract/on1/checkpoints.json) SHA-256 values were `686f193d9f25a211197a82eaeec638642bf2536fa4b4e239573ffe48bc69eb47`. All eight [traces](../../reports/pds/audit-v1/mono/20270101-232613-449edcf4/contract/on1/trace.json) were `1715efefa6fda86e2b99715d429dbc5a93ab39a819fd9dd57a586e70dc36df13`. No first divergence. [Assertions](../../reports/pds/audit-v1/mono/20270101-232613-449edcf4/contract/on1/assertions.json), [metrics](../../reports/pds/audit-v1/mono/20270101-232613-449edcf4/contract/on1/metrics.json) and [fixture save](../../reports/pds/audit-v1/mono/20270101-232613-449edcf4/contract/on1/debt.json) are retained for each pass.
- The [matrix](../../reports/pds/audit-v1/mono/20270101-232613-449edcf4/contract/matrix.json) reconciled 57 actions, 54 items and 46 skills. Per pass there were 119 executions, 35 player denials, 11 NPC denials, 23 combat misses, four planner turns, two scored offers, one route search and one cache hit. The negative control blocked remote turns, direct planning, preparation, scoring, routes, scheduling and an unlabelled population scan. The intentional shared-rule audits logged 37 AP walks, two midnight walks, two population queries, one scout invalidation walk and one GPS walk. These are future activation hazards.
- The [census](../../reports/pds/audit-v1/mono/20270101-232613-449edcf4/contract/census.json) reproduced 10,000 blocks, 46 types, 100 suburbs, 200 exterior markers, **5,201 susceptible sites** (37–63 per suburb) and **2,678 summed strict majorities**. Sandbox gave 68 and 35. The shelterless 23×17 fixture had six districts with undefined majorities and zero susceptible sites. These measurements establish static feasibility only.
- All 12 [.NET common rule checks](../../reports/pds/audit-v1/mono/20270101-232613-449edcf4/) passed. World 51, NPC balance 99, NPC recovery 52, sleep 15, ruin debt 126, fort 108, Free Running 39, barricade 236, search 358, survival 65 and encumbrance 38 give 1,187 assertions. The [neighbourhood regression](../../reports/pds/audit-v1/mono/20270101-232613-449edcf4/npc_neighborhood.log) reported 16,398 visibility and 16,400 light checks with zero differences. These are independent shared-rule regressions.

#### Observer cost

Five samples per mode per engine, each 100,000 movement cost queries after 1,000 warm-up queries per mode. Each process completed 20/20 samples with identical state and RNG. Times are milliseconds per sample. CPU is Windows user plus kernel time across the engine process. Inner wall is Godot elapsed time. Outer wall includes synchronization and buffer teardown. With n=5, nearest-rank p95 and p99 equal the maximum. Raw [standard samples](../../reports/pds/audit-v1/standard/20270101-232542-bf440117/cpu.csv), [.NET samples](../../reports/pds/audit-v1/mono/20270101-232613-449edcf4/cpu.csv), [standard summary](../../reports/pds/audit-v1/standard/20270101-232542-bf440117/timings.json) and [.NET summary](../../reports/pds/audit-v1/mono/20270101-232613-449edcf4/timings.json) retain the clocks separately.

| Mode | Median CPU on each build | Standard inner median / max | .NET inner median / max | Standard / .NET outer median |
|---|---:|---:|---:|---:|
| Plain query | 125.000 | 133.476 / 133.720 | 131.317 / 132.968 | 141.505 / 141.354 |
| Disabled observer calls | 187.500 | 192.399 / 215.025 | 189.767 / 192.757 | 205.480 / 203.272 |
| Counter and exclusive scope | 578.125 | 588.636 / 590.580 | 582.368 / 599.938 | 597.430 / 586.040 |
| Same plus buffered event | 687.500 | 666.821 / 670.703 | 662.924 / 673.101 | 697.230 / 698.163 |

Relative to the plain median, disabled calls added 0.625 µs of process CPU per iteration, counters and scopes added 4.531 µs, and the buffered trace added 5.625 µs including counters. CPU increments observed at 15.625 ms granularity. Standard and .NET whole-process peak working sets through the probe were 206.98 and 227.53 MiB with 26 and 29–30 process threads respectively. One simulation writer. Pre-probe load samples saw only two accessible processes, 78.125 CPU ms over 303.562 wall ms and 93.750 over 316.173 respectively. Host-wide contention and allocation churn are unknown. These are instrumentation costs for one query shape. Exclude heavy tracing from future lightweight budget captures. No city CPU, FPS, balance, victory, exploit resistance or playtest claim.

#### Failed evidence and validation custody

The early direct .NET runs used the model entry above with a fresh `PDS_RUN_ROOT` each time. Kept [initial parse failure](../../reports/pds/audit-v1/mono/dev-20270101-231830/dev.log), [first failed contract](../../reports/pds/audit-v1/mono/dev-20270101-231837/contract/checks.json), [corrected subset](../../reports/pds/audit-v1/mono/dev-20270101-231930/contract/checks.json), [first wrapped subset](../../reports/pds/audit-v1/mono/20270101-232152-27f7ffc4/manifest.json) and [expanded danger failure](../../reports/pds/audit-v1/mono/dev-20270101-232441/contract/checks.json). Corrected a GDScript inference error, the punctuation in the resolver list extraction, the scaled population (59 + 59 plus player), the distinction between ongoing sleep and a final wake publication, and the danger fixture's ally denominator. Shared rules did not change.

The one-time command `& .\godot\tools\pds\run.ps1 -GodotPath $Godot -Suite Stage1 -SealValidation -CommonRules` encrypted 32 distinct validation seeds, then [failed writing the receipt](../../reports/pds/audit-v1/mono/20270101-232136-d77ff2f3/manifest.json) because Set-Content lacks -NoClobber. Corrected the writer to Out-File. Recovered the [receipt](../../reports/pds/audit-v1/sealed/receipt.json) from the generation code, creation time and encrypted file hash. No plaintext digest was recoverable. The original Windows CurrentUser DPAPI envelope at `reports/pds/audit-v1/sealed/validation.dpapi` stayed sealed. Both final manifests verified ciphertext SHA-256 `8E385C02EF08ECC4A83E501D1F9C9B3A2273E2697C7EF3F268B3D83D09A4D105`. Do not reseal. Retain this Windows account and envelope until the Stage 11 freeze. No validation cases or previous campaigns were opened.

#### Handoff

The player dropped out of the human census at death and counted again on injection while still down. Preserve that boundary, observed facts, paid failures, exact UID transfers and real ruin age. The test-only v10 reload used its own fresh file. Removing the standalone test path leaves ordinary game behavior unchanged. No live saves, release, Git operations that change history or default switches. Stage 2 can now build its isolated ledger and stub ownership checks against the live registry, including the required ≥100,000 seeded operations and whole-roster guard. Keep the observer cost separate and do not activate a distant scheduler.

### 2027-01-01 Stage 2 attempt 1

**Status** Passed. **Next eligible request** Stage 3, danger and topology. No later stage started.

#### Scope and starting state

Started at `4b698ca4066815033260224a0748494c34ac12e7` with the pre-existing modified `godot/docs/statistical-simulation-prompts.md` and untracked `godot/Malton Reborn/` untouched. Checked the [Stage 1 evidence](#2027-01-01-stage-1-attempt-1), both passing manifests, their full input inventories against disk, probe sample counts, checkpoint and trace hashes, and the two pinned engine versions and hashes. The existing import cache was present. Generated only the eight new script sidecars with Godot ResourceUID. Local date 1 January in UTC−04, run IDs use UTC on 2 January.

#### Changes

- [Ledger](../../scripts/pds/ledger.gd) builds from generated records using the live [seven-state classifier](../../scripts/population_registry.gd). Each NPC has one stable ID. The player stays exact in the source world, with a site, human flag and reserved item references in the fixture. Ordered spatial lists include zero. NPC bins exclude zero. The constant-time human count includes player and revivifying humans. State changes and simultaneous moves accept synthetic completed effects. Validate the whole batch, withdraw in ID order and attach once. No travel authorization, action resolution or city clock runs here.
- [Sites](../../scripts/pds/sites.gd) keeps one tier per real site, owner area and population totals, counts by compartment, state and seeking, and sparse ordered occupancy. Site mask changes preserve population and location. The effective generation is the later of the site and resident revisions. Between remote tiers a remap moves the site's seven counters into or out of the unresolved 10×10 census without touching IDs. Local crossings update only occupants and revoke or issue [stub tickets](../../scripts/pds/calendar.gd) with stand, busy, think and offline restrictions. No distant tickets. This is fixture accounting, with no interest manager, topology or scheduler activation.
- [Cohorts](../../scripts/pds/cohorts.gd) maintains two inverse-indexed pools per physical site, compartment and state, sparse opening AP/XP and wound distributions, fixed stock counts and joint technician/dose and builder/tool access. Generation records are cold evidence. A UID handover changes the two indexed contributions. No per-resident refill, XP or inventory loop runs at distance. Unbound exposure, work and search counts split with seeded integer rounding. Exact claims follow their selected token. [Random v1](../../scripts/pds/random.gd) uses a fixed 32-bit integer mix with high-word vectors, sorted rank and ID tie-break, then a seeded episode offset. A small withdrawal probes just the requested number. Slot order cannot affect draws.
- [Continuity](../../scripts/pds/continuity.gd) separates historical identification, demotion and the resolved cursor. Synthetic kit finds reserve deterministic UIDs before the first read. The same allocation survives a split, handover or reload. A repeat cannot spend it again. [Codec](../../scripts/pds/codec.gd) stores a checksummed, object-free Godot Variant relative to the same generated world, validates in a detached ledger and reconstructs secondary indexes and tickets. Scope is internal checkpoints only. No ordinary saves or converter. The [config](../../scripts/pds/config.gd), [entry](../../tests/pds/run.gd) and [wrapper](../../tools/pds/run.ps1) retain the Stage 1 profile.

#### Verification from repository root

PowerShell 7.7.0, Windows 11 Home build 26300, i5-13400F, 16 logical processors, 17,003,499,520 usable bytes, Balanced, RTX 4060 driver 32.0.16.1088, .NET SDK 11.0.100. [Stage 2 protocol](protocol.md#stage-2-addendum--2027-01-01), profile `audit-v1`, seed 731021, imported editor cache, Godot 4.7.2 ed1daf0bf debug, dummy display, one writer. The wrapper uses `godot/` as working directory with a distinct `.runtime/pds/<build>/<run-id>/<case>` root per invocation. Both manifests retain commands, input hashes, process clocks and host details. The envelope remained sealed.

```powershell
$Godot = 'C:\Program Files (x86)\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64_console.exe'
$Standard = "$env:USERPROFILE\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe"
& .\godot\tools\pds\run.ps1 -GodotPath $Standard -Suite Stage2
& .\godot\tools\pds\run.ps1 -GodotPath $Godot -Suite Stage2 -CommonRules
```

The wrapper runs the earlier contract and observer fixtures followed by `--headless --path godot --script res://tests/pds/run.gd -- --scenario=pds --through=2 --suite=model --case=ledger`. For model-only runs omit `--case` to include the contract and ledger in one invocation. Use the wrapper for CPU measurements. Reports under `godot/reports/pds/audit-v1/` are ignored and machine-local.

#### Checks and replay

[Standard manifest](../../reports/pds/audit-v1/standard/20270102-034550-99ac6ab0/manifest.json) and [.NET manifest](../../reports/pds/audit-v1/mono/20270102-034728-dddb8640/manifest.json) have input digest `1EBE319DC9246E9F29D3BD4C1B5773767242D6B39C87F01DAFD1D45289FBC8FA`. Rechecked manifest file hashes against the final implementation. See the [standalone ledger test](../../tests/pds/ledger_test.gd), [standard checks](../../reports/pds/audit-v1/standard/20270102-034550-99ac6ab0/ledger/checks.json) and [.NET checks](../../reports/pds/audit-v1/mono/20270102-034728-dddb8640/ledger/checks.json).

- Each build passed 101,246 ledger assertions. The 32-NPC random hospital fixture ran exactly 100,000 successful seeded operations. There were 30,253 state updates, 14,924 transfers of three known UIDs, 19,835 single moves, 14,940 simultaneous two-ID batches, 19,948 owner changes and 100 exact round trips. In registry order the state updates numbered 4,319 / 4,362 / 4,391 / 4,241 / 4,397 / 4,219 / 4,324. Total counted affected IDs 185,966 including local handoffs. Cohort insertions plus removals 163,148 including initialization, identification and rebuilds up to the final reload.
- The independent slow oracle rebuilt the ordinary registry and scanned the actor records every 250 operations. Zero differences in 400 checkpoints per build across ownership, masks, seven bins, seekers, player-inclusive humans, location, ticket constraints, ordered spatial IDs, anchors, UID holdings, AP/XP/HP histograms, supplies and joint roles. No fast-path roster passes. The deliberate unlabelled scan was blocked. A separate zero-NPC world retained the player. Rejected 17 malformed loads and 100 additional seeded duplicate-UID loads per build, including intact checksums over invalid content. The 100 negative batches also exercised inverse-slot damage, stale epochs, zero, empty requests and duplicate withdrawals. Source encodings stayed byte-identical.
- Five synthetic finds from seven searches reserved IDs 2, 7, 6, 16 and 9 across named and unseen pools. Reverse reads after a split and rejoin gave the same UIDs and historical observations. Repeats, duplicate episodes and overdrafts failed to add items. A second episode, withdrawal of the last member, promotion and reload closed six total claims. No live loot or gameplay rewards.
- The [standard checkpoint series](../../reports/pds/audit-v1/standard/20270102-034550-99ac6ab0/ledger/ledger-checkpoints.json) and [.NET series](../../reports/pds/audit-v1/mono/20270102-034728-dddb8640/ledger/ledger-checkpoints.json) have SHA-256 `8A4DD86438F96B1686564BBB3642B16D00F50215D36D2BA215D38F4763D4DE4D`. Both [pending claims](../../reports/pds/audit-v1/mono/20270102-034728-dddb8640/ledger/pending-claims.bin) and [final ledger](../../reports/pds/audit-v1/mono/20270102-034728-dddb8640/ledger/final-ledger.bin) files matched byte for byte between builds. Final payload digest `3486099d6bb949fe24f13d97308ff57b6f0cf50ffd03a163837526424426cb48`. No first divergence.
- Both [standard](../../reports/pds/audit-v1/standard/20270102-034550-99ac6ab0/contract/checks.json) and [.NET](../../reports/pds/audit-v1/mono/20270102-034728-dddb8640/contract/checks.json) again passed 1,433 contract checks with the Stage 1 state and RNG trace hashes, 20 observer samples, eleven invalid-argument cases and a collision rejection. No alternate dispatches. Median CPU ms per 100,000 queries for plain, disabled, counter and trace modes were 343.750 / 500 / 1,546.875 / 1,828.125 on standard and 328.125 / 500 / 1,515.625 / 1,812.500 on .NET. [Standard](../../reports/pds/audit-v1/standard/20270102-034550-99ac6ab0/cpu.csv) and [.NET](../../reports/pds/audit-v1/mono/20270102-034728-dddb8640/cpu.csv) raw samples separate CPU from elapsed time.
- [Standard](../../reports/pds/audit-v1/standard/20270102-034550-99ac6ab0/checks.json) passed 15/15 runner commands and [.NET](../../reports/pds/audit-v1/mono/20270102-034728-dddb8640/checks.json) passed 27/27. The 12 independent .NET rule scripts repeated the earlier 1,187 assertions plus [16,398 visibility and 16,400 light checks](../../reports/pds/audit-v1/mono/20270102-034728-dddb8640/npc_neighborhood.log) with zero differences.

#### Standalone measurements

Natural Malton generation, equal opening H/Z. Live size is the Godot static allocator delta across ledger construction on top of the existing world. Encoded size includes the mask, player references, generation evidence and checksum. Both include fixed map costs. Counts are per opening, with one seed. A physical group is a site, compartment and life-state slice. The neighbourhood denominator counts only nonempty unresolved areas.

| NPCs | Occupied NPC sites | Singleton physical groups | Single-resident neighbourhoods | Encoded bytes / NPC | Live bytes / NPC |
|---:|---:|---:|---:|---:|---:|
| 250 | 247 | 248 / 249 (99.60%) | 15 / 88 | 1,602.54 | 10,140.50 |
| 4,000 | 3,295 | 3,505 / 3,746 (93.57%) | 0 / 100 | 966.58 | 8,302.43 |

Transfer fixture after generation. Placed 32 IDs at one of two otherwise vacant adjacent sites. Warmed each mode with 128 units. Five rotated samples per density and mode. The mask-only sample changes remote ownership 32,768 times, touching zero IDs. Each other sample moves 4,096 IDs in batches of 1, 8 or 32, returning to the starting site. Each changed ID costs two cohort and two spatial bucket operations. Per build 40/40 samples passed with 122,880 affected IDs and 245,760 operations on each index. No unrelated membership work, routine full scans or game RNG, AP, inventory or planner callbacks. These are counts of index changes. Sorted arrays can shift within a busy site.

Microseconds per transaction, total sample time divided by transactions. CPU is median Windows user plus kernel time for the engine process across all threads. Inner wall is median / maximum by Godot ticks. With five samples nearest-rank p95 and p99 equal the maximum. Outer Stopwatch wall includes handshake overhead. The [standard CSV](../../reports/pds/audit-v1/standard/20270102-034550-99ac6ab0/ledger-cpu.csv), [.NET CSV](../../reports/pds/audit-v1/mono/20270102-034728-dddb8640/ledger-cpu.csv), [standard summary](../../reports/pds/audit-v1/standard/20270102-034550-99ac6ab0/ledger-timings.json) and [.NET summary](../../reports/pds/audit-v1/mono/20270102-034728-dddb8640/ledger-timings.json) retain all three clocks.

| NPCs | IDs per transaction | Standard CPU | Standard wall | .NET CPU | .NET wall |
|---:|---:|---:|---:|---:|---:|
| 250 | 0 | 9.06 | 9.25 / 9.57 | 9.54 | 9.75 / 9.78 |
| 250 | 1 | 83.92 | 86.11 / 97.06 | 83.92 | 86.91 / 88.68 |
| 250 | 8 | 579.83 | 598.10 / 627.10 | 549.32 | 607.70 / 680.88 |
| 250 | 32 | 2,319.34 | 2,330.13 / 2,468.31 | 2,197.27 | 2,310.28 / 2,402.30 |
| 4,000 | 0 | 9.54 | 9.70 / 10.13 | 8.58 | 8.61 / 9.38 |
| 4,000 | 1 | 87.74 | 86.17 / 90.73 | 80.11 | 80.54 / 81.16 |
| 4,000 | 8 | 579.83 | 599.78 / 627.64 | 549.32 | 557.91 / 582.26 |
| 4,000 | 32 | 2,441.41 | 2,503.55 / 2,527.72 | 2,197.27 | 2,191.50 / 2,220.99 |

Godot reported the same live and encoded sizes on both builds, including about 31.67 MiB live at 4,000 IDs. Peak working sets through the ledger samples, including generation, checks and the world, were 353.14 MiB standard and 376.32 MiB .NET. Observed process threads 26–27 and 29–30 respectively. CPU granularity 15.625 ms. Two accessible processes accounted for 15.625 CPU ms each sample over 300.269 and 314.292 ms of pre-ledger wall time respectively. Host-wide contention and allocation churn are unknown. The separate observer probes showed higher costs than the earlier Stage 1 record. Use these descriptive timings only for this capture. No confirmation of later live performance gates.

#### Development evidence and handoff

Direct .NET development invocations used the ledger arguments above with `--quit-after 5`, fresh runtime directories and `PDS_RUN_ROOT=res://reports/pds/audit-v1/mono/<id>`. Retained the [smoke subset](../../reports/pds/audit-v1/mono/dev-20270102-033825-43c4a2/ledger/checks.json), [first parse failure](../../reports/pds/audit-v1/mono/dev-20270102-034032-cab164/dev.log), [fuzz pass with incomplete timing gate](../../reports/pds/audit-v1/mono/dev-20270102-034041-7624ac/ledger/checks.json), [measurement parse failure](../../reports/pds/audit-v1/mono/dev-20270102-034134-57cd4b/dev.log), [first direct measurements](../../reports/pds/audit-v1/mono/dev-20270102-034147-64a5fb/ledger/checks.json) and [expanded checks](../../reports/pds/audit-v1/mono/dev-20270102-034432-a40bb3/ledger/checks.json). Fixed two inferred Variant types. High physical singleton counts prompted the incremental unresolved census. Added kit reconciliation, more UID and corruption cases, and retained binary checkpoints. Changed test inputs explain the earlier fuzz digest. No change to shared rules or plan decisions.

The original game, defaults and saves are unchanged. Omit the standalone runner to leave the experiment inactive. The Stage 1 suite remains selectable. No deployment, conversion, commit or release. No play, balance, campaign, legal migration, live reconstruction or city CPU claim. Stage 3 can now start from the generated ledger and independent census. Use real district and structure rules for the new danger and topology fixtures. Keep physical singletons as indexes, avoid a per-site decision loop and verify the zero-idle-work requirement when scheduling becomes eligible.
