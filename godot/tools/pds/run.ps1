#requires -Version 7.2
[CmdletBinding(PositionalBinding=$false)]
param(
    [Parameter(Mandatory)][string]$GodotPath,
    [ValidateSet('Stage1','Stage2')][string]$Suite = 'Stage1',
    [switch]$CommonRules,
    [switch]$SealValidation
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$project = (Resolve-Path "$PSScriptRoot/../..").Path
$protocol = 'audit-v1'
$launcher = (Resolve-Path -LiteralPath $GodotPath).Path
# The Windows console launcher spawns a second process. Measure the engine directly.
$engine = (Resolve-Path -LiteralPath ($launcher -replace '_console\.exe$', '.exe')).Path
$build = if ($engine -match 'mono') { 'mono' } else { 'standard' }
$runId = [datetime]::UtcNow.ToString('yyyyMMdd-HHmmss') + '-' + [guid]::NewGuid().ToString('N').Substring(0,8)
$relative = "reports/pds/$protocol/$build/$runId"
$root = Join-Path $project $relative
$runtime = Join-Path $project ".runtime/pds/$build/$runId"
New-Item -ItemType Directory -Path $root -ErrorAction Stop | Out-Null
Write-Host "PDS evidence $root"

function Write-PdsJson([string]$Name, $Value) {
    $Value | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath (Join-Path $root $Name) -Encoding utf8
}

function Get-PdsDigest([byte[]]$Bytes) {
    return [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($Bytes))
}

function New-PdsValidationEnvelope {
    # The envelope is shared across builds. No read/decrypt option in this runner.
    $directory = Join-Path $project "reports/pds/$protocol/sealed"
    New-Item -ItemType Directory -Path $directory -Force | Out-Null
    $path = Join-Path $directory 'validation.dpapi'
    $receipt = Join-Path $directory 'receipt.json'
    if ([IO.File]::Exists($path) -or [IO.File]::Exists($receipt)) { throw 'Validation already sealed' }
    $seen = [Collections.Generic.HashSet[int]]::new()
    foreach ($n in @(4815, 10973, 84239) + @(0..11 | ForEach-Object { 731021 + 101 * $_ })) {
        [void]$seen.Add($n)
    }
    $seeds = [Collections.Generic.List[long]]::new()
    while ($seeds.Count -lt 32) {
        $low = [Security.Cryptography.RandomNumberGenerator]::GetInt32(1000000000, 2000000000)
        if ($seen.Add($low)) { $seeds.Add(0x100000000L + $low) }
    }
    $payload = [Text.Encoding]::UTF8.GetBytes((@{protocol=$protocol; seeds=$seeds} | ConvertTo-Json -Compress))
    $sealed = [Security.Cryptography.ProtectedData]::Protect($payload, $null, 'CurrentUser')
    $file = [IO.File]::Open($path, 'CreateNew', 'Write', 'None')
    try { $file.Write($sealed) } finally { $file.Dispose() }
    $record = @{protocol=$protocol; generatedBy=$runId; count=32; uniqueLowWords=32
        format='Windows DPAPI CurrentUser'; payloadSha256=Get-PdsDigest $payload
        envelopeSha256=Get-PdsDigest $sealed; createdUtc=[datetime]::UtcNow}
    $record | ConvertTo-Json | Out-File -LiteralPath $receipt -NoClobber
    return $record
}

function Get-PdsBackgroundSample {
    # Visible processes only, immediately before launch. No per-process names in evidence.
    $before = @{}
    foreach ($p in [Diagnostics.Process]::GetProcesses()) {
        if ($p.Id -gt 0) { try { $before[$p.Id] = $p.TotalProcessorTime.TotalMilliseconds } catch {} }
    }
    $timer = [Diagnostics.Stopwatch]::StartNew()
    Start-Sleep -Milliseconds 300
    $cpu = 0.0
    foreach ($p in [Diagnostics.Process]::GetProcesses()) {
        if ($before.ContainsKey($p.Id)) {
            try { $cpu += [Math]::Max(0.0, $p.TotalProcessorTime.TotalMilliseconds - $before[$p.Id]) } catch {}
        }
    }
    return @{sampleMs=$timer.Elapsed.TotalMilliseconds; visibleProcesses=$before.Count; cpuMs=$cpu}
}

function Wait-PdsBoundary($Process, [string]$Marker) {
    $limit = [datetime]::UtcNow.AddSeconds(90)
    while (-not [IO.File]::Exists($Marker)) {
        if ($Process.HasExited) { throw "Engine exited before $Marker" }
        if ([datetime]::UtcNow -gt $limit) { throw "Timeout waiting for $Marker" }
        [Threading.Thread]::Sleep(1)
    }
}

function Measure-PdsProbes($Process, [string]$Name) {
    $dir = Join-Path $root $Name
    $count = if ($Name -eq 'ledger') { 40 } else { 20 }
    $samples = @()
    foreach ($index in 0..($count - 1)) {
        $key = Join-Path $dir ('{0:d2}' -f $index)
        Wait-PdsBoundary $Process "$key.ready"
        $Process.Refresh()
        $user = $Process.UserProcessorTime
        $kernel = $Process.PrivilegedProcessorTime
        $timer = [Diagnostics.Stopwatch]::StartNew()
        [IO.File]::WriteAllText("$key.go", '')
        Wait-PdsBoundary $Process "$key.done"
        $timer.Stop()
        $Process.Refresh()
        $userMs = ($Process.UserProcessorTime - $user).TotalMilliseconds
        $kernelMs = ($Process.PrivilegedProcessorTime - $kernel).TotalMilliseconds
        $samples += [pscustomobject]@{index=$index; userMs=$userMs; kernelMs=$kernelMs
            cpuMs=$userMs+$kernelMs; outerMs=$timer.Elapsed.TotalMilliseconds
            threads=$Process.Threads.Count; workingSet=$Process.WorkingSet64; peakBytes=$Process.PeakWorkingSet64}
        [IO.File]::WriteAllText("$key.ack", '')
    }
    return $samples
}

function Invoke-PdsEngine([string]$Name, [string[]]$Arguments, [string]$Reject = '') {
    $info = [Diagnostics.ProcessStartInfo]::new()
    $info.FileName = $engine
    $info.WorkingDirectory = $project
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    $userRoot = Join-Path $runtime $Name
    New-Item -ItemType Directory -Path "$userRoot/local" | Out-Null
    $info.Environment['APPDATA'] = $userRoot
    $info.Environment['LOCALAPPDATA'] = "$userRoot/local"
    $info.Environment['PDS_RUN_ROOT'] = "res://$relative"
    $timed = $Name -in 'probe','ledger'
    $info.Environment['PDS_CPU_HANDSHAKE'] = if ($timed) { '1' } else { '0' }
    foreach ($arg in @('--headless','--path',$project,'--quit-after','5') + $Arguments) {
        $info.ArgumentList.Add($arg)
    }
    $entry = [ordered]@{name=$Name; exe=$engine; arguments=@($info.ArgumentList); appdata=$userRoot
        startedUtc=[datetime]::UtcNow; expectedRejection=$Reject; passed=$false}
    $manifest.commands += $entry
    Write-PdsJson 'manifest.json' $manifest
    $process = [Diagnostics.Process]::Start($info)
    $stdout = $process.StandardOutput.ReadToEndAsync()
    $stderr = $process.StandardError.ReadToEndAsync()
    try {
        if ($timed) { $samples = Measure-PdsProbes $process $Name }
        if (-not $process.WaitForExit(180000)) { throw "$Name timed out" }
    } finally {
        if (-not $process.HasExited) { $process.Kill(); $process.WaitForExit() }
        $log = $stdout.Result + $stderr.Result
        $log | Set-Content -LiteralPath "$root/$Name.log"
        $entry.exitCode = $process.ExitCode
        $entry.finishedUtc = [datetime]::UtcNow
        $process.Dispose()
    }
    if ($log -match '(?im)^\s*(SCRIPT ERROR|ERROR|FATAL|Parse Error):') { throw "Engine error in $Name.log" }
    if ($Reject) {
        if ($entry.exitCode -ne 2 -or $log -notmatch $Reject) { throw "Expected rejection missing in $Name" }
    } elseif ($entry.exitCode -ne 0) {
        throw "$Name exited with $($entry.exitCode)"
    } elseif ($Name -in 'contract','probe','ledger') {
        $result = Get-Content -Raw -LiteralPath "$root/$Name/checks.json" | ConvertFrom-Json -AsHashtable
        if (-not $result.passed -or $result.checks -le 0 -or $result.config.case -cne $Name -or
            $result.config.protocol -cne $protocol -or $log -notmatch "PDS_RESULT $Name ") {
            throw "Invalid or missing $Name results"
        }
        $entry.checks = $result.checks
        if ($Name -eq 'probe') { Write-PdsMeasurements $samples $result }
        if ($Name -eq 'ledger') {
            if (-not $result.ledger.complete -or $result.ledger.operations -lt 100000) { throw 'Incomplete ledger' }
            Write-PdsMeasurements $samples $result.ledger 'ledger-'
        }
    } elseif ($log -notmatch 'CHECKS:\s*[1-9]\d*') { throw "No checks ran for $Name" }
    $entry.passed = $true
    Write-Host "$Name passed"
}

function Get-PdsDistribution([double[]]$Values) {
    $sorted = @($Values | Sort-Object)
    $out = [ordered]@{}
    foreach ($pct in 50,95,99,100) {
        $out["p$pct"] = $sorted[[int][Math]::Ceiling($pct * $sorted.Count / 100) - 1]
    }
    return $out
}

function Write-PdsMeasurements($Samples, $Result, [string]$Prefix = '') {
    $modes = if ($Prefix) {
        foreach ($n in 250,4000) { foreach ($batch in 0,1,8,32) { "$n-$batch" } }
    } else { 'plain','disabled','counts','trace' }
    if ($Samples.Count -ne 5 * $modes.Count -or $Result.samples.Count -ne $Samples.Count) { throw 'Incomplete measurement set' }
    $rows = foreach ($sample in $Samples) {
        $data = $Result.samples[$sample.index]
        if ($Prefix) {
            $sample | Add-Member -NotePropertyMembers @{
                affected=$data.affected; cohortOps=$data.bucket_ops; spatialOps=$data.spatial_ops; batch=$data.batch
            }
        }
        $sample | Add-Member -NotePropertyMembers @{
            mode=$data.mode; iterations=$data.n; innerMs=$data.usec/1000.0; traceRows=$data.rows
        } -PassThru
    }
    $rows | Export-Csv -LiteralPath "$root/${Prefix}cpu.csv"
    $stats = [ordered]@{}
    foreach ($mode in $modes) {
        $group = @($rows | Where-Object mode -EQ $mode)
        if ($group.Count -ne 5 -or ($group.cpuMs | Measure-Object -Sum).Sum -le 0) { throw "Missing $mode CPU data" }
        $stats[$mode] = @{innerMs=Get-PdsDistribution $group.innerMs; cpuMs=Get-PdsDistribution $group.cpuMs
            outerMs=Get-PdsDistribution $group.outerMs; iterations=$group[0].iterations}
    }
    Write-PdsJson "${Prefix}timings.json" $stats
}

$gpu = Get-Item -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}\0000'
$inputs = [ordered]@{}
$paths = @('project.godot','scripts/simulation.gd','scripts/world_builder.gd','scripts/catalog.gd',
    'scripts/extended_rules.gd','scripts/sleep_simulation.gd','scripts/population_registry.gd',
    'scripts/npc_ai.gd','scripts/npc_utility/planner.gd','scripts/npc_utility/action_gate.gd',
    'scripts/npc_utility/scheduler.gd','assets/maps/malton.json','assets/tables/search_tables.json',
    'tools/pds/run.ps1','docs/pds/protocol.md')
foreach ($dir in 'scripts/pds','tests/pds') {
    $paths += Get-ChildItem -File -Path "$project/$dir" -Filter '*.gd' | ForEach-Object { "$dir/$($_.Name)" }
}
foreach ($path in $paths) { $inputs[$path] = (Get-FileHash -LiteralPath "$project/$path").Hash }
$manifest = [ordered]@{
    protocol=$protocol; build=$build; run=$runId; suite=$Suite; cwd=$project; seed=731021
    seedClass='development fixture'; commonRules=$CommonRules.IsPresent
    commit=(git -C $project rev-parse HEAD); dirty=@(git -C $project status --short)
    inputs=$inputs; inputDigest=Get-PdsDigest ([Text.Encoding]::UTF8.GetBytes(($inputs | ConvertTo-Json -Compress)))
    launcher=$launcher; launcherHash=(Get-FileHash -LiteralPath $launcher).Hash
    engine=$engine; engineHash=(Get-FileHash -LiteralPath $engine).Hash
    version=(& $launcher --version | Out-String).Trim()
    os=[Environment]::OSVersion.VersionString; logicalProcessors=[Environment]::ProcessorCount
    cpu=(Get-Item 'HKLM:\HARDWARE\DESCRIPTION\System\CentralProcessor\0').GetValue('ProcessorNameString')
    gpu=$gpu.GetValue('DriverDesc'); driver=$gpu.GetValue('DriverVersion')
    memoryBytes=[GC]::GetGCMemoryInfo().TotalAvailableMemoryBytes; power=(powercfg /getactivescheme)
    powershell=$PSVersionTable.PSVersion.ToString(); sdk=(dotnet --version)
    renderer='headless, no frames'; cache='existing import, 1000 queries per mode warm-up'
    clocks='Godot ticks_usec, Stopwatch, Windows process user + kernel'; stopwatchHz=[Diagnostics.Stopwatch]::Frequency
    commands=@(); passed=$false; startedUtc=[datetime]::UtcNow
}
try {
    # The shared simulation contains dormant alternatives. PDS must have no
    # direct dependency on their controllers or any benchmark harness.
    $allowed = @('catalog.gd','extended_rules.gd','npc_ai.gd','npc_utility/location_memory.gd',
        'simulation.gd','sleep_simulation.gd','world_builder.gd','population_registry.gd')
    $dependencies = foreach ($path in $paths | Where-Object { $_ -match '^(scripts|tests)/pds/' }) {
        $code = Get-Content -LiteralPath "$project/$path" -Raw
        foreach ($match in [regex]::Matches($code, '(?:\bextends\s+|\b(?:pre)?load\s*\(\s*)["'']res://([^"'']+)')) {
            $dependency = $match.Groups[1].Value
            if ($dependency -notmatch '^(scripts|tests)/pds/' -and
                ($dependency -notmatch '^scripts/' -or $dependency.Substring(8) -notin $allowed)) {
                throw "Unexpected dependency in $path on $dependency"
            }
            $dependency
        }
    }
    $manifest.directDependencies = @($dependencies | Sort-Object -Unique)
    if ('scripts/simulation.gd' -notin $manifest.directDependencies) { throw 'Shared resolver missing' }
    if ($SealValidation -and $Suite -ne 'Stage1') { throw 'Only Stage 1 establishes validation custody' }
    if ($SealValidation) { $manifest.seal = New-PdsValidationEnvelope }
    $sealedDir = Join-Path $project "reports/pds/$protocol/sealed"
    if (Test-Path -LiteralPath "$sealedDir/receipt.json") {
        $receipt = Get-Content -Raw -LiteralPath "$sealedDir/receipt.json" | ConvertFrom-Json
        if ($receipt.count -ne 32 -or $receipt.uniqueLowWords -ne 32 -or $receipt.protocol -ne $protocol -or
            $receipt.envelopeSha256 -ne (Get-FileHash -LiteralPath "$sealedDir/validation.dpapi").Hash) {
            throw 'Invalid validation receipt or damaged sealed file'
        }
        $manifest.validationCommitment = $receipt.envelopeSha256
    } elseif (Test-Path -LiteralPath "$sealedDir/validation.dpapi") {
        throw 'Missing validation receipt'
    }
    $scriptArgs = @('--script','res://tests/pds/run.gd','--')
    $model = @('--scenario=pds','--through=1','--suite=model')
    $invalid = @(
        @('--through=1','--suite=model'),
        @('--scenario=other','--through=1','--suite=model'),
        @('--scenario=pds','--suite=model','--through=9A'),
        @('--scenario=pds','--through=1','--suite=integration'),
        ($model + '--case=campaign'),
        ($model + '--scenario=pds'),
        ($model + '--mode=other'),
        ($model + '--case='),
        ($model + '--case=contract=extra')
    )
    for ($i=0; $i -lt $invalid.Count; $i++) {
        Invoke-PdsEngine "invalid-$i" ($scriptArgs + $invalid[$i]) 'PDS_INVALID_ARGUMENTS'
    }
    Invoke-PdsEngine 'contract' ($scriptArgs + $model + '--case=contract')
    $oldHash = (Get-FileHash "$root/contract/checks.json").Hash
    Invoke-PdsEngine 'collision' ($scriptArgs + $model) 'PDS_OUTPUT_EXISTS_OR_UNAVAILABLE'
    if ((Get-FileHash "$root/contract/checks.json").Hash -ne $oldHash) { throw 'Collision damaged prior evidence' }
    $manifest.loadBeforeProbe = Get-PdsBackgroundSample
    Invoke-PdsEngine 'probe' ($scriptArgs + $model + '--case=probe')
    if ($Suite -eq 'Stage2') {
        $ledger = @('--scenario=pds','--through=2','--suite=model')
        Invoke-PdsEngine 'invalid-ledger' ($scriptArgs + $model + '--case=ledger') 'PDS_INVALID_ARGUMENTS'
        Invoke-PdsEngine 'invalid-probe' ($scriptArgs + $ledger + '--case=probe') 'PDS_INVALID_ARGUMENTS'
        $manifest.loadBeforeLedger = Get-PdsBackgroundSample
        Invoke-PdsEngine 'ledger' ($scriptArgs + $ledger + '--case=ledger')
    }
    if ($CommonRules) {
        foreach ($name in 'world','npc_balance','npc_neighborhood','npc_recovery','sleep','ruin_debt',
                'fort_rules','free_running','barricade','search','survival','encumbrance') {
            Invoke-PdsEngine $name @('--script', ('res://tests/{0}_test.gd' -f $name))
        }
    }
    $manifest.passed = $true
} catch {
    $manifest.failure = $_.Exception.Message
    throw
} finally {
    $manifest.finishedUtc = [datetime]::UtcNow
    Write-PdsJson 'manifest.json' $manifest
    Write-PdsJson 'checks.json' @{passed=$manifest.passed; commands=$manifest.commands.Count
        succeeded=@($manifest.commands | Where-Object { $_.passed }).Count}
}
