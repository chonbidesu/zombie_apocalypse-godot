param(
    [Parameter(Mandatory)][string]$GodotPath,
    [Parameter(Mandatory)][ValidateSet('Clean','Audit','Profile')][string]$Pass,
    [Parameter(Mandatory)][string]$Output,
    [ValidatePattern('^[a-zA-Z_][a-zA-Z_0-9]*$')][string]$ComparisonBatch = 'b11_full'
)

$ErrorActionPreference = 'Stop'
$outputFile = [IO.Path]::GetFullPath($Output)
# Opening and mature series have different archived seed sets.
$series = [ordered]@{ day = @(4815, 23); late = @(4815, 10973) }
$runner = Join-Path $PSScriptRoot 'world_simulation_baseline.ps1'
$outputStream = [IO.StreamWriter]::new([IO.FileStream]::new($outputFile, [IO.FileMode]::CreateNew))
try {
    foreach ($window in $series.Keys) {
        foreach ($seed in $series[$window]) {
            $arms = @('LEGACY ORIGINAL','HYBRID REVISED','HYBRID ORIGINAL','LEGACY REVISED')
            if ($seed -ne 4815) { [array]::Reverse($arms) }
            foreach ($arm in $arms) {
                $mode, $policy = $arm.Split(' ')
                $options = @{GodotPath=$GodotPath; Populations=4000; Seeds=$seed; Cases=$window
                    SimulationMode=$mode; BehaviourPolicy=$policy}
                if ($window -eq 'late') { $options.ComparisonBatch = $ComparisonBatch }
                if ($Pass -eq 'Audit') { $options.AuditOwnership = $true }
                if ($Pass -eq 'Profile') { $options.ProfileDistant = $true }
                $result = & $runner @options
                $result | Write-Output
                $path = ($result | Where-Object { $_ -like 'Results in *' }).Substring(11)
                $outputStream.WriteLine((Get-Content -LiteralPath $path -Raw).TrimEnd())
                $outputStream.Flush()
            }
        }
    }
} finally {
    $outputStream.Dispose()
}
