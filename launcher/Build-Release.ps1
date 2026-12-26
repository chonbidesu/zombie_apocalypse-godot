[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^\d+\.\d+\.\d+(-test\.\d+)?$')]
    [string] $Version,

    [Parameter(Mandatory)]
    [string] $GameExport,

    [switch] $LocalTest,
    [string] $SignParams,
    [string] $OutputDirectory
)

$ErrorActionPreference = 'Stop'
$gameVersion = ($Version -split '-')[0]
if ($LocalTest.IsPresent -ne $Version.Contains('-test.')) {
    throw 'Use a -test.N version for local test packages, and a plain version for the website.'
}

$releaseNotes = Join-Path $PSScriptRoot 'release-notes.txt'
if ((Get-Content -LiteralPath $releaseNotes -TotalCount 1) -ne 'Malton Reborn release history' -or
    $gameVersion -notin (Get-Content -LiteralPath $releaseNotes)) {
    throw "Add a heading for $gameVersion to release-notes.txt before packaging it."
}

$exportPath = (Resolve-Path -LiteralPath $GameExport).Path
$gameExe = Get-Item -LiteralPath (Join-Path $exportPath 'MaltonReborn.exe')
$pckPath = Join-Path $exportPath 'MaltonReborn.pck'
$runtime = @(Get-ChildItem -LiteralPath $exportPath -Directory -Filter 'data_*')
if (!(Test-Path -LiteralPath $pckPath -PathType Leaf) -or $runtime.Count -ne 1) {
    throw 'Supply the complete Windows x64 Godot .NET export, with its EXE, PCK, and data directory.'
}
$versionInfo = $gameExe.VersionInfo
$exportVersion = '{0}.{1}.{2}' -f $versionInfo.ProductMajorPart, $versionInfo.ProductMinorPart, $versionInfo.ProductBuildPart
if ($exportVersion -ne $gameVersion) {
    throw "The Godot export is version $exportVersion. Export version $gameVersion before packaging it."
}

$packId = 'MaltonReborn'
$packTitle = 'Malton Reborn'
$channel = 'win-x64-beta'
$profile = 'website'
$shortcuts = 'Desktop,StartMenuRoot'
if ($LocalTest) {
    $packId = 'MaltonRebornLocalTest'
    $packTitle = 'Malton Reborn (Local Update Test)'
    $channel = 'win-x64-local-test'
    $profile = 'local-test'
    $shortcuts = 'None'
}

$artifactRoot = (New-Item -ItemType Directory -Force (Join-Path $PSScriptRoot '.artifacts')).FullName
if (!$OutputDirectory) {
    $OutputDirectory = Join-Path $artifactRoot $profile
}
$feed = (New-Item -ItemType Directory -Force $OutputDirectory).FullName
$fullPackage = Join-Path $feed "$packId-$Version-$channel-full.nupkg"
if (Test-Path -LiteralPath $fullPackage) {
    throw "Version $Version is already packaged in $feed. Build a new version to keep published packages immutable."
}

$stage = (New-Item -ItemType Directory (Join-Path $artifactRoot "stage-$([Guid]::NewGuid())")).FullName
$toolPath = Join-Path $artifactRoot 'tools'
$vpk = Join-Path $toolPath 'vpk.exe'
$originalRollForward = $env:DOTNET_ROLL_FORWARD
try {
    if (!(Test-Path -LiteralPath $vpk -PathType Leaf)) {
        & dotnet tool install vpk --version 1.2.161 --tool-path $toolPath
        if ($LASTEXITCODE -ne 0) { throw 'Could not install the pinned Velopack packaging tool.' }
    }

    $localTestValue = $LocalTest.IsPresent.ToString().ToLowerInvariant()
    & dotnet publish (Join-Path $PSScriptRoot 'MaltonLauncher.csproj') -c Release -o $stage "-p:LocalUpdateTest=$localTestValue"
    if ($LASTEXITCODE -ne 0) { throw 'Launcher publish failed.' }

    Get-ChildItem -LiteralPath $exportPath -File |
        Where-Object { $_.Extension -notin '.zip', '.nupkg' } |
        Copy-Item -Destination $stage
    Copy-Item -LiteralPath $runtime[0].FullName -Destination $stage -Recurse

    $icon = Join-Path $PSScriptRoot '../godot/assets/terminal/necrotech_icon.ico'
    $packArgs = @(
        'pack', '--packId', $packId, '--packTitle', $packTitle, '--packAuthors', 'Jared Scratch',
        '--packVersion', $Version, '--runtime', 'win-x64', '--channel', $channel,
        '--packDir', $stage, '--outputDir', $feed, '--mainExe', 'MaltonLauncher.exe',
        '--icon', $icon, '--shortcuts', $shortcuts, '--noPortable'
    )
    if ($SignParams) { $packArgs += @('--signParams', $SignParams) }
    if (!$LocalTest) { $packArgs += @('--msi', '--instLocation', 'PerUser') }

    # vpk targets .NET 10. Allow it to use a newer installed SDK runtime on the packaging machine.
    $env:DOTNET_ROLL_FORWARD = 'Major'
    & $vpk @packArgs
    if ($LASTEXITCODE -ne 0) { throw 'Velopack packaging failed.' }
    if (!$LocalTest) {
        $msi = Join-Path $feed "$packId-$channel.msi"
        # Use a child PowerShell process so the Windows Installer COM database is closed before signing.
        $powershell = (Get-Process -Id $PID).Path
        & $powershell -NoProfile -File (Join-Path $PSScriptRoot 'Customize-Msi.ps1') -Path $msi
        if ($LASTEXITCODE -ne 0) { throw 'Customizing the installer wizard failed.' }
        if ($SignParams) {
            $signTool = (Get-Command signtool.exe -ErrorAction Stop).Source
            $sign = [Diagnostics.ProcessStartInfo]::new($signTool, "sign $SignParams `"$msi`"")
            $sign.UseShellExecute = $false
            $process = [Diagnostics.Process]::Start($sign)
            $process.WaitForExit()
            if ($process.ExitCode -ne 0) { throw 'Signing the finished installer wizard failed.' }
        }
    }
    Copy-Item -LiteralPath $releaseNotes -Destination (Join-Path $feed 'release-notes.txt')
    Write-Host "Installer and update feed: $feed"
}
finally {
    $env:DOTNET_ROLL_FORWARD = $originalRollForward
    $resolvedStage = (Resolve-Path -LiteralPath $stage).Path
    if ([IO.Path]::GetDirectoryName($resolvedStage) -eq $artifactRoot -and (Split-Path $resolvedStage -Leaf) -like 'stage-*') {
        Remove-Item -LiteralPath $resolvedStage -Recurse -Force
    }
}
