# Use the engine executable itself (the console wrapper has a different PID).
param(
    [Parameter(Mandatory)][string]$GodotPath,
    [ValidateRange(2,4000)][int[]]$Populations = @(1000,3000,4000),
    [int[]]$Seeds = @(4815),
    [ValidateSet('day','play','rest','sleep','ui-play','ui-rest','ui-sleep','late')]
    [string[]]$Cases = @('day','play','rest','sleep','ui-play','ui-rest','ui-sleep'),
    [ValidateSet('LEGACY','HYBRID')][string]$SimulationMode = 'LEGACY',
    [ValidateSet('PROJECT','FIXED','DEADLINE')][string]$ClockMode = 'PROJECT',
    [ValidateSet('PROJECT','STANDARD','ACCELERATED')][string]$SleepMode = 'PROJECT',
    [switch]$DisableWhack,
    [ValidateSet('ORIGINAL','REVISED')][string]$BehaviourPolicy = 'ORIGINAL',
    [ValidatePattern('^[a-zA-Z_][a-zA-Z_0-9]*$')][string]$ComparisonBatch,
    [switch]$AuditOwnership,
    [switch]$ProfileDistant
)
$ErrorActionPreference = 'Stop'
if (($Cases -contains 'late') -and (!$ComparisonBatch -or $Populations.Count -ne 1 -or $Populations[0] -ne 4000)) {
    throw 'The late case requires -ComparisonBatch and -Populations 4000.'
}
$engine = (Resolve-Path -LiteralPath $GodotPath).Path
if ($engine -like '*_console.exe') { throw 'Specify the non-console Godot executable.' }
$project = Split-Path $PSScriptRoot
$previousAppData = $env:APPDATA
$previousLocal = $env:LOCALAPPDATA
$previousWhack = $env:NPC_DISABLE_WHACK
$previousAudit = $env:NPC_S0_AUDIT
$script = 'world_simulation_baseline'
if ($ProfileDistant) {
    if ($Cases | Where-Object { $_ -notin 'day','late' }) { throw 'The distant profile supports day and late.' }
    $script = 'npc_s0_profile'
}
$batch = 'baseline_' + [guid]::NewGuid().ToString('N')
$summary = Join-Path $project ".runtime/$batch.jsonl"
Write-Output "Results in $summary"
try {
    if ($DisableWhack) { $env:NPC_DISABLE_WHACK = '1' }
    if ($AuditOwnership -or $ProfileDistant) { $env:NPC_S0_AUDIT = '1' }
    foreach ($seed in $Seeds) {
        foreach ($count in $Populations) {
            $outcomes = @{}
            foreach ($case in $Cases) {
                $mode = $case.Replace('ui-', '')
                $run = "${batch}_${seed}_${count}_" + $case.Replace('-', '_')
                $dir = (New-Item -ItemType Directory -Path (Join-Path $project ".runtime/$run")).FullName
                $env:APPDATA = $dir
                $env:LOCALAPPDATA = Join-Path $dir 'local'
                $flags = if ($case -like 'ui-*') { '--disable-vsync --max-fps 60 --resolution 1536x864' } else { '--headless' }
                $arguments = "$flags --audio-driver Dummy --log-file .runtime/$run/engine.log --script res://tests/$script.gd -- $run $mode $count $seed $SimulationMode $ClockMode $SleepMode $BehaviourPolicy"
                if ($mode -eq 'late') { $arguments += " $ComparisonBatch" }
                $engineProcess = Start-Process -FilePath $engine -WorkingDirectory $project -WindowStyle Hidden -ArgumentList $arguments -PassThru
                $timer = [Diagnostics.Stopwatch]::StartNew()
                $ready = Join-Path $dir 'ready'
                $done = Join-Path $dir 'done'
                while ((![IO.File]::Exists($ready) -or [IO.FileInfo]::new($ready).Length -eq 0) -and
                       !$engineProcess.HasExited -and $timer.Elapsed.TotalSeconds -lt 90) {
                    Start-Sleep -Milliseconds 20
                }
                if ($engineProcess.HasExited -or !(Test-Path $ready) -or [int](Get-Content $ready) -ne $engineProcess.Id) {
                    throw "Engine failed to start, see $dir/engine.log"
                }
                $engineProcess.Refresh()
                $peak = $engineProcess.PrivateMemorySize64
                $start = $engineProcess.TotalProcessorTime
                [IO.File]::WriteAllText((Join-Path $dir 'go'), '')
                while (![IO.File]::Exists($done) -and !$engineProcess.HasExited -and $timer.Elapsed.TotalSeconds -lt 420) {
                    $engineProcess.Refresh()
                    $peak = [Math]::Max($peak, $engineProcess.PrivateMemorySize64)
                    Start-Sleep -Milliseconds 25
                }
                $cpu = ($engineProcess.TotalProcessorTime - $start).TotalSeconds
                if (!$engineProcess.WaitForExit(90000) -or $engineProcess.ExitCode -ne 0 -or
                    !(Test-Path $done) -or (Select-String -Path "$dir/engine.log" -Pattern 'SCRIPT ERROR|^ERROR:')) {
                    throw "Benchmark failed, see $dir/engine.log"
                }
                $row = Get-Content -Raw "$dir/result.json" | ConvertFrom-Json
                $row | Add-Member cpu_s $cpu
                $row | Add-Member peak_private_bytes $peak
                $row | ConvertTo-Json -Compress -Depth 12 | Add-Content -Encoding utf8 $summary
                Write-Output "$seed $count $case $($row.clock_mode) $($row.wall_us) us, $cpu CPU seconds, $($row.actions) actions, $($row.skipped_steps) skipped"
                # Compare outcomes whenever both presentations were requested.
                $outcome = $row | Select-Object steps,player_end_ap,rng,planner_calls,actions,routes,astar,ap_updates,ap_grants,initial,final |
                    ConvertTo-Json -Compress -Depth 5
                if ($outcomes.ContainsKey($mode) -and $outcomes[$mode] -ne $outcome) {
                    throw "Headless and rendered outcomes differ for $seed $count $mode. See $summary"
                }
                $outcomes[$mode] = $outcome
            }
        }
    }
} finally {
    $env:APPDATA = $previousAppData
    $env:LOCALAPPDATA = $previousLocal
    $env:NPC_DISABLE_WHACK = $previousWhack
    $env:NPC_S0_AUDIT = $previousAudit
}
