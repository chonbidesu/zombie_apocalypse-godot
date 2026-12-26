# Malton Reborn Windows launcher

The launcher is a standalone, self-contained WinForms application. Velopack installs it alongside the complete Windows x64 Godot .NET export. The launcher checks for updates, offers to install them, and starts `MaltonReborn.exe` from the current install. Players can use **Play** while a check is in progress or when the feed is unreachable. Install updates after exiting the game.

## Build the 0.2.4 installer

Use the installed .NET 11 SDK and the Godot .NET editor with matching Windows export templates. Export from the repository root. The Windows preset has a stable name, `MaltonReborn-Windowsx64`.

```powershell
$godot = 'C:\Program Files (x86)\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64_console.exe'
New-Item -ItemType Directory -Force .\godot\.runtime\releases\0.2.4 | Out-Null
& $godot --headless --path godot --export-release 'MaltonReborn-Windowsx64'
if ($LASTEXITCODE -ne 0) { throw 'Godot export failed.' }

.\launcher\Build-Release.ps1 -Version '0.2.4' -GameExport .\godot\.runtime\releases\0.2.4
```

The script installs the pinned `vpk` tool in `launcher/.artifacts/tools` on first use. It stages the launcher and export in a temporary directory, packages them, and writes the website artifacts to `launcher/.artifacts/website/`. Distribute `MaltonReborn-win-x64-beta.msi` for the public build. Its per-user wizard offers **Change install folder** on the Ready to Install screen. Velopack also generates its one-click `Setup.exe`, which is used for the local-test channel. For a signed public build, put `signtool.exe` on `PATH` and pass your Authenticode SignTool arguments with `-SignParams`. If an unsigned candidate for that version already exists, use `-OutputDirectory .\launcher\.artifacts\website-signed` and publish the signed set only. Use the same output directory for later signed builds to retain their delta base packages.

## Test an update locally

Both packages below use the same `0.2.4` Godot export. Their test version suffixes advance the launcher package without introducing gameplay changes. The test app has its own package ID and channel. When started by the test launcher, the game also uses a separate profile under `%LOCALAPPDATA%\MaltonRebornLocalTestData\Malton Reborn`.

```powershell
$gameExport = '.\godot\.runtime\releases\0.2.4'
.\launcher\Build-Release.ps1 -Version '0.2.4-test.2' -GameExport $gameExport -LocalTest
```

Run `launcher/.artifacts/local-test/MaltonRebornLocalTest-win-x64-local-test-Setup.exe` now, while it still contains `0.2.4-test.2`. It installs the local test app and opens its launcher. Then build the second package and serve the directory from a PowerShell window:

```powershell
.\launcher\Build-Release.ps1 -Version '0.2.4-test.3' -GameExport $gameExport -LocalTest
python -m http.server 48731 --bind 127.0.0.1 --directory .\launcher\.artifacts\local-test
```

In the installed launcher, click **Check for updates**, then **Install update**. It should restart with `Installed version 0.2.4-test.3`. Check that **Play** opens the game and that a test save or setting survives the update. Stop the server and check that **Play** and the bundled **Release notes** still work offline. The setup EXE is overwritten by each package build. Use an archived older setup or fresh test version numbers to repeat the sequence.

For a smoke test from PowerShell, close the test launcher first and run the installed `current/MaltonLauncher.exe` with `--verify-update` to check and install in one step. Use `--verify-play` for a short headless game launch after the feed check. These flags are available in the local test build.

## Publish on CanSpace

Follow the [CanSpace publishing guide](CANSPACE.md) for the file list, hosting verification, invitation download, and future releases. The launcher reads `release-notes.txt` from the update directory and displays its bundled copy when offline. Add each version at the top of [release-notes.txt](release-notes.txt) before packaging.
