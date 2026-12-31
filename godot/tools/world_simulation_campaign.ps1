# Balance diagnostics only. Use world_simulation_baseline.ps1 alone for timings.
param(
    [Parameter(Mandatory)][string]$GodotPath,
    [ValidateRange(1,16)][int]$Workers = 1,
    [switch]$SurvivorDiagnostics,
    [string[]]$Cases,
    [switch]$BehaviourDiagnostics,
    [switch]$DisableWhack,
    [switch]$Holdout,
    [ValidateSet('ORIGINAL','REVISED')][string]$BehaviourPolicy = 'ORIGINAL',
    [ValidateSet('control','labs','cold','xp','skills')][string]$CollapseStudy,
    [switch]$StrategicOnly,
    [switch]$StopOnCollapse,
    [ValidateRange(100,5000)][int]$FullReleaseXP = 100
)
$ErrorActionPreference = 'Stop'
$engine = (Resolve-Path -LiteralPath $GodotPath).Path
$project = Split-Path $PSScriptRoot
if ($Holdout -and $Cases) { throw 'Choose either the reserved holdout matrix or explicit cases.' }
if ($Holdout) { $BehaviourDiagnostics = $true }
if (!$Cases) {
    # Keep validation seeds out of ordinary replays and tuning.
    $malton = if ($Holdout) { 10973,84239 } else { 4815,23 }
    $custom = if ($Holdout) { 10973,84239 } else { 307,4815 }
    $presets = if ($BehaviourDiagnostics -and !$Holdout) { 'medium' } else { 'medium','easy','hard' }
    $Cases = foreach ($mode in 'LEGACY','HYBRID') {
        foreach ($seed in $malton) {
            "$mode $seed malton 4000 7"
        }
        foreach ($seed in $custom) {
            foreach ($preset in $presets) {
                "$mode $seed random $preset 60"
            }
        }
    }
}
$scriptName = if ($BehaviourDiagnostics) { 'npc_behaviour_diagnostic' } elseif ($SurvivorDiagnostics) { 'survivor_diagnostic' } else { 'world_simulation_campaign' }
if ($CollapseStudy) { $scriptName = 'npc_collapse_study' }
if ($StopOnCollapse -and !$StrategicOnly) { throw 'Early stop requires -StrategicOnly.' }
if ($FullReleaseXP -ne 100 -and (!$StrategicOnly -or $CollapseStudy -ne 'skills')) { throw 'Release experiments require -StrategicOnly -CollapseStudy skills.' }
if ($StrategicOnly) {
    if (!$CollapseStudy -or $Holdout -or ($Cases -match '^LEGACY ')) {
        throw 'Use -StrategicOnly with -CollapseStudy and explicit HYBRID cases.'
    }
    $scriptName = 'npc_strategic_study'
}
$batch = 'campaign_' + [guid]::NewGuid().ToString('N')
$results = Join-Path $project ".runtime/$batch.jsonl"
Write-Output "Results in $results"
$files = 0..($Cases.Count-1) | ForEach-Object -ThrottleLimit $Workers -Parallel {
    $ErrorActionPreference = 'Stop'
    $case = ($using:Cases)[$_]
    if ($case -notmatch '^(LEGACY|HYBRID) \d+ (malton|random) (4000|easy|medium|hard) [1-9]\d*$') {
        throw "Invalid campaign $case"
    }
    $id = "${using:batch}_$_"
    $dir = (New-Item -ItemType Directory -Path "$using:project/.runtime/$id").FullName
    # Each child has a private environment even when the workers share a process.
    $info = [Diagnostics.ProcessStartInfo]::new($using:engine)
    $info.WorkingDirectory = $using:project
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    $info.Environment['APPDATA'] = $dir
    $info.Environment['LOCALAPPDATA'] = Join-Path $dir 'local'
    if ($using:DisableWhack) { $info.Environment['NPC_DISABLE_WHACK'] = '1' }
    if ($using:CollapseStudy) { $info.Environment['NPC_COLLAPSE_STUDY'] = $using:CollapseStudy }
    if ($using:StopOnCollapse) { $info.Environment['NPC_STOP_ON_COLLAPSE'] = '1' }
    $info.Environment['NPC_FULL_RELEASE_XP'] = [string]$using:FullReleaseXP
    $info.Arguments = "--headless --audio-driver Dummy --log-file .runtime/$id/engine.log --script res://tests/$using:scriptName.gd -- $case $id $using:BehaviourPolicy"
    $process = [Diagnostics.Process]::Start($info)
    $process.WaitForExit()
    $path = Join-Path $dir 'daily.jsonl'
    $days = [int]$case.Split(' ')[4]
    if ($using:StopOnCollapse -and (Test-Path $path)) {
        $last = Get-Content $path -Tail 1 | ConvertFrom-Json
        if ($last.collapsed -and $last.save_sha256 -and $last.day -lt $days) { $days = $last.day }
    }
    if ($process.ExitCode -ne 0 -or (Select-String -Path "$dir/engine.log" -Pattern 'SCRIPT ERROR|^ERROR:') -or
        !(Test-Path $path) -or (Get-Content $path).Count -ne 1 + $days) {
        throw "Campaign failed for $case, see $dir"
    }
    Write-Host "Verified $case"
    $path
}
if ($files.Count -ne $Cases.Count) { throw 'Incomplete campaign batch' }
foreach ($file in ($files | Sort-Object)) {
    Get-Content $file | Add-Content -Encoding utf8 $results
}
