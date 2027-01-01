# Statistical simulation progress

[Agent instructions](../../AGENTS.md) · [Fresh-chat prompts](statistical-simulation-prompts.md) · [Plan and decision gates](statistical-simulation-plan.md) · [Feasibility study](statistical-simulation-study.md)

**S0 complete.** The site-based track has its B11 reference, distant workload measurements and evaluation protocol. The parallel suburb track has a reproducible offline forecast. S1 has its reference prerequisites for both tracks. The game still uses B11.

| Stage | Status | Evidence to hand to the following chat |
| --- | --- | --- |
| [S0 · Reference and cost](statistical-simulation-prompts.md#s0) | Verified | [Reproduced controls](world-simulation-baseline.md#s0-measurements) · [Evaluation protocol](statistical-simulation-s0-protocol.md) · [Seed registry](../reports/statistical-s0-seeds.json) · [Suburb prototype](statistical-neighbourhood-alternative.md#s0-prototype-results) |
| [S1 · Ownership and time](statistical-simulation-prompts.md#s1) | Prerequisites met | Shadow scheduler, ownership and save schema, exact handoff and continuation checks. The parallel track tests the border ledger and order-independent materialization. |
| [S2 · One district encounter](statistical-simulation-prompts.md#s2) | Pending S1 | Matched rescue and siege outcomes, distribution checks and integrated scaling costs |
| [S3 · Distant city](statistical-simulation-prompts.md#s3) | Pending S2 | Opt-in city implementation, coverage, performance and correctness by level |
| [S4 · Autonomy and player influence](statistical-simulation-prompts.md#s4) | Pending S3 | Frozen candidate, development comparisons, intervention replays and outstanding risks |
| [S5 · Independent comparison](statistical-simulation-prompts.md#s5) | Pending S4 | Six configurations, validation evidence, limitations and a recommendation |

## Starting evidence

1 January 2027 · [B11 at `3023dce`](npc-behaviour-comparison.md) supplies four controls, [matched campaign records](../reports/npc-behaviour-b11-campaigns.jsonl.gz) and [timing cases](world-simulation-baseline.md#b11-measurements). Keep the original benchmark files reproducible. [Eight profiles](../reports/npc-statistical-profile.jsonl) put 88.5% of HYBRID / REVISED opening elapsed time inside distant block resolution. The [36 isolated trials](../reports/npc-statistical-trials.jsonl) cover first finds and breaches. [District forecasts](../reports/npc-statistical-forecasts.csv) expose impossible changes from drawing unconstrained population deltas. Whole-city costs and balance under a statistical resolver remain unknown.

**Seeds at the start of S0.** B11 used 23, 307, 4815, 10973 and 84239. Use them for development or regression. The [S0 registry](../reports/statistical-s0-seeds.json) records the later validation allocation and the [protocol](statistical-simulation-s0-protocol.md) defines when to open it. If a validation result informs tuning, mark that set as observed and reserve a fresh one for the next independent claim.

**Known limitations.** Track the transient exhausted-rest scheduling difference on load, the v3 name changes and the absence of genuine v1/v2 saves in the [B11 continuity results](npc-behaviour-comparison.md#integrity-and-compatibility). The original local `b11_full` save directory is outside Git. Use the [B11 reproduction instructions](npc-behaviour-baseline.md#b11-measurements) when equivalent saves are needed on another checkout.

## Handoff after a stage

Update the current stage and status table above. Append one dated entry per stage or material retry. Retain earlier results. Record the following so another chat can resume without relying on chat history.

- Scope, implementation files, active settings, fallback, migration and changes to the proposed design.
- Exact commands, environment, code revision or working-tree changes, test totals and failed checks.
- Seeds by purpose, configuration, input saves, completed horizons, incomplete runs and links to raw results. Identify the last verified checkpoint for long runs.
- Paired measurements, uncertainty, outliers and integrity checks. Distinguish isolated timings, instrumented elapsed time and end-to-end process CPU.
- Decision on each relevant criterion, remaining risks and the next justified step. If a stage is incomplete, record how to resume it. Keep prerequisites visible when a result is inconclusive.

## S0 · Reference and cost · 1 January 2027

* Implemented test-only changes on `76a6afd`. The production scripts and project settings match B11 at `3023dce`. The [architecture record](world-simulation-design.md#s0-measurement-architecture) specifies the inputs, scopes, fallback and continuity. Save format stays v10.
* Verified the B11 archive and the complete local `b11_full` batch. The 4,016 archived daily observations and 92 terminal saves matched the local files. Checked 32 archived timings including eight frame traces, the archived 102 regression processes and 420 opportunities, eight split replays with 18,998 ordered commands and purchases, eight feasibility profiles and 36 probability trials.
* Repeated eight opening and eight warm 120-minute windows three ways. All 48 rows matched archived non-timing outcomes including the late source hashes. The 16 plain-audit and instrumented pairs matched the initial and final ownership and route fingerprints and final saves. The [clean timing](../reports/statistical-s0-clean.jsonl), [audit](../reports/statistical-s0-audit.jsonl) and [exclusive profile](../reports/statistical-s0-profile.jsonl) are separate. HYBRID / REVISED averaged 25.38 clean opening CPU seconds and 2.20 late. Its two openings issued 173,260 distant route requests and made 257,013 distant block calls. [Measurement breakdown](world-simulation-baseline.md#attributed-distant-work)
* Re-ran [102 regression processes](../reports/statistical-s0-regression.jsonl) including 12 rendered processes. The [ORIGINAL](../reports/statistical-s0-original.jsonl) and [REVISED](../reports/statistical-s0-revised.jsonl) opportunity traces and all eight [continuation replays](../reports/statistical-s0-replay.jsonl) matched their B11 references. The existing transient exhausted-rest ticket difference reproduced without changing ordered work. The B11 historical v3 naming discrepancy and missing authentic v1/v2 files carry forward.
* Ran 46 fresh [plain and observed campaign pairs](../reports/statistical-s0-campaigns.jsonl.gz) in `s0_campaign`, with 842 paired daily records and 46 matching terminal save pairs. The archived subset reproduced 748 B11 observations and 16 terminal hashes. No observer-induced differences. Covered matched stationarity and ordinary movement from both player forms under all four controls in Medium. Added all four HYBRID profiles on Malton and six natural absent comparisons across the two maps. The absent cities used the ordinary release, completed their full fixed horizons and had zero player contacts, active NPCs or detailed turns. Checked generated geography and per-level census and command coverage. [Presence results and limitations](npc-behaviour-baseline.md#matched-player-presence-and-movement)
* Registered 12 primary and 12 reserve seeds per setting across four settings. All 96 IDs are distinct, unused and closed through S4. Checked against 325 tracked historical text and gzip files and accessible local run names. This establishes independence from recorded work. The [protocol](statistical-simulation-s0-protocol.md) fixes the definitions, pairing, budgets and stopping criteria before any candidate runs.
* Built the separate [suburb-level S0 prototype](statistical-neighbourhood-alternative.md#s0-prototype-results) and mapped its S1–S5 gates to the site-based plan. On 23,440 archived comparison suburb-days, adding dwell to local state lowered mean per-city Brier from 0.274721 to 0.272522. Adjacent state alone gave 0.275260. The categorical sampler and repeat backtest reproduced deterministically. The available GREY records are sparse and its predicted exits were poorly calibrated. This is an offline forecast and the next experiment would test conserved border movement and identity materialization.
* S0 meets its reproduction, workload and protocol criteria. The longest absent campaign was 30 days, and the mature timing windows were headless with different naturally evolved populations. Complete conversion, long-horizon autonomy, intervention effects and live candidate performance remain unmeasured.

### S0 follow-up · Two-way suburb exchange · 1 January 2027

The [separate prototype](statistical-neighbourhood-alternative.md#two-way-exchange-and-a-contested-frontier) now tests signed net movement across every traversable border and stronger retention in maintained, occupied endpoints. S1 still owns the traveller ledger, paid effort and deterministic materialization. S4 compares adjoining and separated fronts at matched player effort, with autonomous runs as the control. Established hunter-held RED districts and deserted GREY districts have different capacities.

Ran `python -B godot/tools/study_suburb_exchange.py` twice. The five [synthetic fixtures](../reports/neighbourhood-s0-exchange.jsonl) reproduced exactly and the three invalid crossing checks passed. The illustrative opposed-border inward chance fell from 60.0% to 15.8% after seven maintained windows. Those values come from the chosen fixture parameters. This exercise supplied completed crossings and measured no Godot runtime cost or live effect. The S0 seed registry and archived B11 measurements are untouched.

## Reproduce S0

From the repository root use the Godot 4.7.2 .NET Debug project and engine in the [Stage 0 reproduction](world-simulation-baseline.md#reproduction). Use Python 3.13 and PowerShell 7. The archived B11 hashes are verified before interpretation. An existing complete `b11_full` batch permits verification of the actual 92 saved cities in addition to the tracked evidence.

```powershell
$engine = 'C:\Program Files (x86)\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64.exe'
$batch = 's0_' + [guid]::NewGuid().ToString('N')
$results = (New-Item -ItemType Directory -Path "godot/.runtime/$batch").FullName
$sources = 'b11_full'
python -B godot/tools/run_statistical_s0.py archive
python -B godot/tools/run_statistical_s0.py seeds

# Only when the eight day-30 save sources are missing.
# $sources = $batch + '_sources'
# python -B godot/tools/run_statistical_s0.py source-saves --engine $engine --batch $sources --workers 8

# Wait for any campaign jobs to finish before these three serial passes.
foreach ($pass in 'Clean','Audit','Profile') {
    $outputFile = Join-Path $results "statistical-s0-$($pass.ToLowerInvariant()).jsonl"
    ./godot/tools/run_statistical_s0.ps1 -GodotPath $engine -Pass $pass -ComparisonBatch $sources -Output $outputFile
}
python -B godot/tools/run_statistical_s0.py timings --results $results
python -B godot/tools/run_statistical_s0.py campaigns --engine $engine --batch ${batch}_campaign --workers 8 --results $results
python -B godot/tools/run_statistical_s0.py verify-campaigns --results $results
python -B godot/tools/run_statistical_s0.py regression --engine $engine --batch ${batch}_regression --results $results
python -B godot/tools/run_statistical_s0.py verify-regression --results $results
```

Use `archive --archive-batch b11_full` for an existing complete local batch. The reconstruction command writes only new untracked sources under `godot/.runtime` and verifies the daily outcomes and terminal fingerprints against B11. S0 never rewrites archived B11 outputs. Use `campaigns --resume` with the same batch and source versions to reuse verified subprocess results after interruption. Each engine log, uncompressed daily record and terminal save is in the named runtime directory for its case.
