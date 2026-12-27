param(
    [Parameter(Mandatory)][string]$GodotPath,
    [Parameter(Mandatory)][ValidateSet('HYBRID','LEGACY')][string]$Mode,
    [int[]]$Seeds = @(4815,23,307),
    [ValidateSet('control','random100','random200','specialists','specialists_syringe','priority',
        'fresh','mixed','stock','fresh_whack','mixed_whack','survivors','fresh_hunt',
        'stock_routes','stock_keep','stock_both')]
    [string[]]$Policies = @('control','random200'),
    [ValidateRange(1,50)][int]$Days = 10,
    [ValidateRange(1,8)][int]$Workers = 3
)
$ErrorActionPreference = 'Stop'
$engine = (Resolve-Path -LiteralPath $GodotPath).Path
if ($engine -like '*_console.exe') { throw 'Use the engine executable directly.' }
$project = Split-Path $PSScriptRoot
$study = @('fresh','mixed','stock','fresh_whack','mixed_whack','survivors','fresh_hunt',
    'stock_routes','stock_keep','stock_both')
$experienced = $Policies[0] -in $study
foreach ($policy in $Policies) {
    if (($policy -in $study) -ne $experienced) { throw 'Run the two studies in separate batches.' }
}
$scriptName = if ($experienced) { 'experienced_city_trial' } else { 'starting_xp_trial' }
$batch = $(if ($experienced) { 'experienced_city_trial_' } else { 'xp_' }) + [guid]::NewGuid().ToString('N')
$root = (New-Item -ItemType Directory -Path (Join-Path $project ".runtime/$batch")).FullName
Write-Output "Trial directory $root"
$jobs = [System.Collections.Queue]::new()
foreach ($policy in $Policies) {
    foreach ($seed in $Seeds) {
        $jobs.Enqueue(@{Name="${Mode}_${seed}_$policy";Arguments="$Mode $seed $policy $Days"})
    }
}
$active = @{}
$errors = @()
$originalData = $env:APPDATA
$originalLocal = $env:LOCALAPPDATA
try {
    while ($jobs.Count -or $active.Count) {
        while ($jobs.Count -and $active.Count -lt $Workers) {
            $job = $jobs.Dequeue()
            $name = $job.Name
            $env:APPDATA = (New-Item -ItemType Directory -Path (Join-Path $root $name)).FullName
            $env:LOCALAPPDATA = Join-Path $env:APPDATA 'local'
            $argsLine = "--headless --audio-driver Dummy --log-file .runtime/$batch/$name/engine.log --script res://tests/$scriptName.gd -- $($job.Arguments)"
            $active[$name] = Start-Process -FilePath $engine -WorkingDirectory $project -WindowStyle Hidden -ArgumentList $argsLine -PassThru
        }
        Start-Sleep -Milliseconds 750
        foreach ($name in @($active.Keys)) {
            if (!$active[$name].HasExited) { continue }
            $log = Join-Path $root "$name/engine.log"
            $trial = Join-Path $root "$name/Malton Reborn/trial.jsonl"
            if ($active[$name].ExitCode -ne 0 -or !(Test-Path -LiteralPath $trial) -or
                (Select-String -Path $log -Pattern 'SCRIPT ERROR|^ERROR:') -or
                @(Get-Content -LiteralPath $trial).Count -ne $Days) {
                $errors += $name
                Write-Output "FAILED $name, see $log"
            } else {
                Write-Output "Complete $name"
            }
            $active.Remove($name)
        }
    }
} finally {
    $env:APPDATA = $originalData
    $env:LOCALAPPDATA = $originalLocal
}
if ($errors.Count) { throw "Incomplete trials $errors" }
