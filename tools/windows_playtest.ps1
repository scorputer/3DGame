# Build and test only in a disposable Windows Actions runner.
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if (-not $IsWindows -or $env:GITHUB_ACTIONS -ne 'true') {
    throw 'Run this script on the repository Windows Actions runner.'
}
if (-not [Environment]::Is64BitOperatingSystem -or
    [Runtime.InteropServices.RuntimeInformation]::OSArchitecture -ne [Runtime.InteropServices.Architecture]::X64) {
    throw 'This playtest workflow requires Windows x64.'
}

$releaseRoot = 'https://github.com/godotengine/godot/releases/download/4.7.2-stable'
$officialSource = 'https://raw.githubusercontent.com/godotengine/godot/4.7.2-stable'
# Digests from the official release asset API, not from the downloaded archives.
$editorSha = '731980f9608d61333e5baf54a2ef17210acc7a538446c0cb9969f002aca1e953'
$templateSha = 'f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011'
$evidence = Join-Path $env:RUNNER_TEMP 'luca-win-evidence'
$work = Join-Path $env:RUNNER_TEMP ("luca-win-" + [Guid]::NewGuid().ToString('N'))
$source = Join-Path $work 'source'
$editorPath = Join-Path $work 'editor'
$stage = Join-Path $work 'LUCA Windows x64'
$unpack = Join-Path $work 'unpacked'
$exportAppData = Join-Path $work 'export-appdata'
$templateInstall = Join-Path $exportAppData 'Godot/export_templates/4.7.2.stable'
New-Item -ItemType Directory -Path $work,$evidence,$stage,$templateInstall | Out-Null
$env:APPDATA = $exportAppData
$env:LOCALAPPDATA = Join-Path $work 'export-local'
New-Item -ItemType Directory -Path $env:LOCALAPPDATA | Out-Null

function Get-VerifiedArtifact([string]$Name, [string]$Expected, [string]$Source = $releaseRoot) {
    $dest = Join-Path $work $Name
    & curl.exe --fail --location --retry 2 --retry-max-time 540 --connect-timeout 25 --max-time 480 --output $dest "$Source/$Name"
    if ($LASTEXITCODE -ne 0) { throw "Download failed: $Name ($LASTEXITCODE)" }
    $actual = (Get-FileHash -Algorithm SHA256 -LiteralPath $dest).Hash.ToLowerInvariant()
    if ($actual -cne $Expected) { throw "Official Godot artifact hash mismatch: $Name" }
    Add-Content -LiteralPath (Join-Path $evidence 'godot-downloads.sha256') -Value "$actual  $Name"
    return $dest
}

function Invoke-Godot([string]$Executable, [string]$Folder, [string[]]$CommandArgs,
                      [int]$TimeoutSeconds, [string]$Label) {
    $options = [Diagnostics.ProcessStartInfo]::new()
    $options.FileName = $Executable
    $options.WorkingDirectory = $Folder
    $options.UseShellExecute = $false
    $options.RedirectStandardOutput = $true
    $options.RedirectStandardError = $true
    $options.CreateNoWindow = $true
    foreach ($argument in $CommandArgs) { $options.ArgumentList.Add($argument) }
    $process = [Diagnostics.Process]::Start($options)
    if ($null -eq $process) { throw "$Label failed to start" }
    try {
        $stdout = $process.StandardOutput.ReadToEndAsync()
        $stderr = $process.StandardError.ReadToEndAsync()
        if (-not $process.WaitForExit($TimeoutSeconds * 1000)) {
            $process.Kill($true)
            [void]$process.WaitForExit(10000)
            throw "$Label timed out after $TimeoutSeconds seconds"
        }
        $stdout.GetAwaiter().GetResult() | Set-Content -LiteralPath (Join-Path $evidence "$Label.stdout.log")
        $stderr.GetAwaiter().GetResult() | Set-Content -LiteralPath (Join-Path $evidence "$Label.stderr.log")
        if ($process.ExitCode -ne 0) { throw "$Label returned $($process.ExitCode)" }
    } finally {
        $process.Dispose()
    }
}

function Read-EngineLog([string]$Label) {
    $path = Join-Path $evidence "$Label.engine.log"
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Missing engine log for $Label" }
    $engine = Get-Content -Raw -LiteralPath $path
    if ([string]::IsNullOrWhiteSpace($engine)) { throw "Empty engine log for $Label" }
    foreach ($suffix in @('engine','stdout','stderr')) {
        $stream = Join-Path $evidence "$Label.$suffix.log"
        if (Select-String -LiteralPath $stream -Pattern '^\s*(SCRIPT ERROR:|ERROR:|FATAL:)' -Quiet) {
            throw "Engine error in $Label.$suffix.log; inspect Windows evidence"
        }
    }
    return $engine
}

$sha = (& git rev-parse HEAD).Trim()
if ($LASTEXITCODE -ne 0 -or $sha -notmatch '^[0-9a-f]{40}$') { throw 'Cannot identify the checked-out commit' }
$short = $sha.Substring(0, 12)
$name = "LUCA-windows-x64-playtest-$short"
Set-Content -LiteralPath (Join-Path $evidence 'source-commit.txt') -Value $sha

$sourceArchive = Join-Path $work 'source.zip'
& git archive --format=zip "--output=$sourceArchive" HEAD
if ($LASTEXITCODE -ne 0) { throw 'Could not create clean source export workspace' }
[IO.Compression.ZipFile]::ExtractToDirectory($sourceArchive, $source)
# This repository historically tracked Linux-generated editor caches. Reimport
# from source on Windows; the checkout itself is never changed by this script.
$staleCache = Join-Path $source '.godot'
if (Test-Path -LiteralPath $staleCache) {
    Remove-Item -LiteralPath $staleCache -Force -Recurse
}

$editorZip = Get-VerifiedArtifact 'Godot_v4.7.2-stable_win64.exe.zip' $editorSha
$templateZip = Get-VerifiedArtifact 'Godot_v4.7.2-stable_export_templates.tpz' $templateSha
[IO.Compression.ZipFile]::ExtractToDirectory($editorZip, $editorPath)
$editors = @(Get-ChildItem -LiteralPath $editorPath -Recurse -File -Filter 'Godot_v4.7.2-stable_win64_console.exe')
if ($editors.Count -ne 1) { throw 'Expected exactly one official Godot Windows console editor' }
$editor = $editors[0].FullName
$tpz = [IO.Compression.ZipFile]::OpenRead($templateZip)
try {
    # Only the required x64 release binary, never the whole multi-platform TPZ.
    $entry = $tpz.GetEntry('templates/windows_release_x86_64.exe')
    if ($null -eq $entry) { throw 'Expected Windows x64 release template missing' }
    [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, (Join-Path $templateInstall 'windows_release_x86_64.exe'))
} finally {
    $tpz.Dispose()
}

$importLog = Join-Path $evidence 'import.engine.log'
Invoke-Godot $editor $source @('--headless','--verbose','--path',$source,'--log-file',$importLog,'--import') 240 'import'
[void](Read-EngineLog 'import')
$movementLog = Join-Path $evidence 'desktop-movement.engine.log'
Invoke-Godot $editor $source @('--headless','--path',$source,'--log-file',$movementLog,
    '--fixed-fps','60','res://tests/desktop_movement.tscn') 180 'desktop-movement'
[void](Read-EngineLog 'desktop-movement')
if (-not (Select-String -LiteralPath (Join-Path $evidence 'desktop-movement.stdout.log') -Pattern '=== DESKTOP MOVEMENT: [1-9]\d* passed, 0 failed ===' -Quiet)) {
    throw 'Missing successful desktop movement summary'
}
$partsLog = Join-Path $evidence 'body-plans.engine.log'
Invoke-Godot $editor $source @('--headless','--path',$source,'--log-file',$partsLog,
    '--fixed-fps','60','res://tests/body_plans.tscn') 180 'body-plans'
[void](Read-EngineLog 'body-plans')
if (-not (Select-String -LiteralPath (Join-Path $evidence 'body-plans.stdout.log') -Pattern '=== BODY PLANS: [1-9]\d* passed, 0 failed ===' -Quiet)) {
    throw 'Missing successful body plan summary'
}
$cycleLog = Join-Path $evidence 'life-cycle.engine.log'
Invoke-Godot $editor $source @('--headless','--path',$source,'--log-file',$cycleLog,
    '--fixed-fps','60','res://tests/life_cycle.tscn') 180 'life-cycle'
[void](Read-EngineLog 'life-cycle')
if (-not (Select-String -LiteralPath (Join-Path $evidence 'life-cycle.stdout.log') -Pattern '=== LIFE CYCLE: [1-9]\d* passed, 0 failed ===' -Quiet)) {
    throw 'Missing successful life cycle summary'
}
$familyLog = Join-Path $evidence 'inheritance.engine.log'
Invoke-Godot $editor $source @('--headless','--path',$source,'--log-file',$familyLog,
    '--fixed-fps','60','res://tests/inheritance.tscn') 180 'inheritance'
[void](Read-EngineLog 'inheritance')
if (-not (Select-String -LiteralPath (Join-Path $evidence 'inheritance.stdout.log') -Pattern '=== INHERITANCE: [1-9]\d* passed, 0 failed ===' -Quiet)) {
    throw 'Missing successful inheritance summary'
}
$exportLog = Join-Path $evidence 'export.engine.log'
$target = Join-Path $stage 'LUCA.exe'
Invoke-Godot $editor $source @('--headless','--verbose','--path',$source,'--log-file',$exportLog,
    '--export-release','Windows x86_64 Playtest',$target) 240 'export'
[void](Read-EngineLog 'export')
foreach ($required in @('LUCA.exe','LUCA.pck')) {
    $path = Join-Path $stage $required
    if (-not (Test-Path -LiteralPath $path -PathType Leaf) -or (Get-Item -LiteralPath $path).Length -le 0) {
        throw "Missing export: $required"
    }
}

# Keep Godot's redistribution notices with the player-facing bundle.
$notices = Join-Path $stage 'Godot licensing'
New-Item -ItemType Directory -Path $notices | Out-Null
$license = Get-VerifiedArtifact 'LICENSE.txt' 'b0435e3b3e4e55238f05f4b306f30524a1b2e20147810d436eaa554fa6855c80' $officialSource
$copyright = Get-VerifiedArtifact 'COPYRIGHT.txt' 'cb1980c88089573bcacd7221d777c689bb8bbd778799f24c27fca0fe5f774d6d' $officialSource
Copy-Item -LiteralPath $license,$copyright -Destination $notices

@"
LUCA: Genesis to Cosmos - Windows x64 playtest
Source commit: $sha
Build type: unsigned test build; not a GitHub Release.

Extract this whole folder before running. Keep LUCA.pck beside LUCA.exe.
Open LUCA.exe; no Godot editor is required.
In Early Ocean or Devonian Shore, left-drag to move and release to coast.
Left-click your creature to see mint brackets. Right-click the shore or
seabed to travel to the gold marker. Right-click again to redirect.
WASD or left-drag takes over. Press Esc to cancel and deselect.
With nothing selected, right-click for rear-view steering. Turn the mouse
and hold left to move. W/S move forward/back and A/D strafe.
Press Esc or right-click again to release the cursor.

Start a new generation
- Tap Call mate, then Mate when your relative arrives. Stay close briefly.
- For an asexual lineage choose Budding in the Lab, then tap Bud in the world.
- Watch the embryo grow or tap to skip. The family panel shows inherited traits.
- Tap a swatch to choose the parent, mate or a returning grandparent trait.
- Keep or decline a mutation. Edit your offspring and press Hatch.
- Return to world keeps the visit available and discards uncommitted edits.
- Greet gives a friendship and a chance to exchange DNA with other swimmers.
- Switch on Chases in Free Play Sanctuary for a harmless bump. Swim away to escape.

Try the new creatures
- Open 3D Creature Sculpting Lab from the lobby for all 42 parts.
- Choose Octopus, Moon jelly, Sea star or Tide snail on the right.
- Use Preview swim to watch the motion. Stop to edit and drag parts.
- In Sea star, change arm count and reach above the example grid.
- Return to my creature restores your draft during this Lab visit.
- Orders check both sides of nearby rocks. Redirect if there is no clear path.

Other controls
- In Creature Creator, drag a part near the centerline to snap it as a single.
- Select a leg and open Shape limb & rotate to adjust Knee bend.
- In motion, the rear of the body sways behind the last leg or torso taper.
- Early Ocean food pods now clear terrain and outcrop surfaces at spawn.
- Habitat Sandbox is still available from the lobby and does not affect saves.
Changelog and QA: https://github.com/scorputer/3DGame/blob/$sha/docs/DEVELOPMENT_JOURNAL.md

Native headless startup is required; hosted rendered evidence is advisory.
Audio, controls, and Windows device interactions still need a hands-on
playtest. Follow your organization's security policy for this unsigned build.
"@ | Set-Content -LiteralPath (Join-Path $stage 'PLAYTEST.txt')

$archive = Join-Path $work "$name.zip"
Compress-Archive -LiteralPath $stage -DestinationPath $archive -CompressionLevel Optimal
[IO.Compression.ZipFile]::ExtractToDirectory($archive, $unpack)
$smokeDir = Join-Path $unpack 'LUCA Windows x64'
if (Test-Path -LiteralPath (Join-Path $smokeDir 'project.godot')) { throw 'Packaged bundle looks like a source project' }

# An entirely separate profile for the packaged game, with no real saves or
# settings and no checkout on its resource path.
$env:APPDATA = Join-Path $work 'smoke-appdata'
$env:LOCALAPPDATA = Join-Path $work 'smoke-local'
New-Item -ItemType Directory -Path $env:APPDATA,$env:LOCALAPPDATA | Out-Null
$smokeLog = Join-Path $evidence 'standalone.engine.log'
Invoke-Godot (Join-Path $smokeDir 'LUCA.exe') $smokeDir @('--headless','--verbose','--log-file',$smokeLog,
    '--fixed-fps','60','--quit-after','180') 45 'standalone'
$log = Read-EngineLog 'standalone'
# Godot release exports remap text scenes to compiled .scn files. Match the
# canonical resource path on completed load, not the remapped loading line.
if ($log -notmatch "Completed load for: 'res://scenes/main/main\.tscn'" -or
    $log -notmatch "Completed load for: 'res://scripts/main/main_menu\.gd'") {
    throw 'Normal lobby scene and script did not complete loading in the standalone log'
}
foreach ($saveDirectory in @('worlds','creatures')) {
    $observed = Get-ChildItem -LiteralPath $env:APPDATA -Directory -Recurse |
        Where-Object { $_.Name -eq $saveDirectory } | Select-Object -First 1
    if ($null -eq $observed) { throw "Expected project startup directory $saveDirectory not found in isolated profile" }
}

# Advisory GPU/desktop evidence, never a replacement for the required smoke.
function Invoke-RenderedLobby([string]$Executable, [string]$Folder) {
    $notes = [Collections.Generic.List[string]]::new()
    foreach ($mode in @('default','compatibility')) {
        $label = "rendered-$mode"
        try {
            $env:APPDATA = Join-Path $work "$label-appdata"
            $env:LOCALAPPDATA = Join-Path $work "$label-local"
            $frames = Join-Path $work "$label-frames"
            New-Item -ItemType Directory -Path $env:APPDATA,$env:LOCALAPPDATA,$frames | Out-Null
            $renderLog = Join-Path $evidence "$label.engine.log"
            $movie = Join-Path $frames 'lobby.png'
            $options = @('--verbose','--windowed','--resolution','960x540','--audio-driver','Dummy',
                '--log-file',$renderLog,'--write-movie',$movie,'--fixed-fps','24','--quit-after','24')
            if ($mode -eq 'compatibility') {
                $options += @('--rendering-method','gl_compatibility')
            }
            Invoke-Godot $Executable $Folder $options 30 $label
            $renderText = Read-EngineLog $label
            if ($renderText -notmatch "Completed load for: 'res://scenes/main/main\.tscn'" -or
                $renderText -notmatch "Completed load for: 'res://scripts/main/main_menu\.gd'") {
                throw 'Rendered process did not finish loading the expected lobby'
            }
            $pngs = @(Get-ChildItem -LiteralPath $frames -File -Filter '*.png' | Sort-Object Name)
            if ($pngs.Count -lt 12) { throw "Expected at least 12 movie frames; observed $($pngs.Count)" }
            # Use the final Godot-written frame, not a screenshot of the hosted desktop.
            Add-Type -AssemblyName System.Drawing.Common
            $frame = $pngs[-1].FullName
            $image = [Drawing.Bitmap]::new($frame)
            try {
                $width = $image.Width
                $height = $image.Height
                if ($width -lt 640 -or $height -lt 360) { throw "Unexpected movie frame size: $width x $height" }
                $colors = [Collections.Generic.HashSet[int]]::new()
                $lit = 0
                for ($row = 1; $row -le 12; $row++) {
                    for ($col = 1; $col -le 20; $col++) {
                        $pixel = $image.GetPixel([int][Math]::Floor($width * $col / 21),
                            [int][Math]::Floor($height * $row / 13))
                        if ($pixel.A -gt 32 -and ([int]$pixel.R + [int]$pixel.G + [int]$pixel.B) -gt 60) {
                            $lit += 1
                            [void]$colors.Add($pixel.ToArgb())
                        }
                    }
                }
                if ($lit -lt 12 -or $colors.Count -lt 8) { throw 'Frame appears blank, transparent, or too flat' }
            } finally {
                $image.Dispose()
            }
            $capture = Join-Path $evidence 'rendered-lobby.png'
            Copy-Item -LiteralPath $frame -Destination $capture
            $frameHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $capture).Hash.ToLowerInvariant()
            $renderStatus = "PASS (advisory): Windows hosted $mode renderer, $width x $height lobby PNG, $($pngs.Count) captured frames. PNG SHA-256: $frameHash. No physical device or interactive playtest claim."
            $notes.Add($renderStatus)
            Set-Content -LiteralPath (Join-Path $evidence 'rendered-result.txt') -Value $notes
            return $renderStatus
        } catch {
            $notes.Add("$($mode): $($_.Exception.Message)")
        }
    }
    $renderStatus = 'UNVERIFIED (advisory): hosted Windows produced no validated rendered lobby frame. See rendered-result.txt and available engine logs; the required headless gate is separate.'
    $notes.Add($renderStatus)
    Set-Content -LiteralPath (Join-Path $evidence 'rendered-result.txt') -Value $notes
    return $renderStatus
}

$renderSummary = Invoke-RenderedLobby (Join-Path $smokeDir 'LUCA.exe') $smokeDir

# Capture the real part tiles and editable examples on the Windows runner.
# As with the lobby, this is advisory when the hosted graphics driver fails.
try {
    $env:LUCA_QA_OUTPUT = $evidence
    $tilesLog = Join-Path $evidence 'part-portraits.engine.log'
    Invoke-Godot $editor $source @('--path',$source,'--log-file',$tilesLog,
        '--rendering-method','gl_compatibility','--audio-driver','Dummy',
        '--fixed-fps','60','res://tools/visual_creator_qa.tscn','--','--parts-only') 120 'part-portraits'
    [void](Read-EngineLog 'part-portraits')
} catch {
    Write-Warning "Advisory part portrait capture failed. $($_.Exception.Message)"
}
$checksum = "$archive.sha256"
$zipHash = (Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash.ToLowerInvariant()
Set-Content -LiteralPath $checksum -Value "$zipHash  $name.zip"
Copy-Item -LiteralPath $checksum -Destination $evidence
$summary = "PASS: extracted Windows x64 export launched its normal lobby headlessly with a 180-iteration limit and exited with code 0. This required check is headless only."
Set-Content -LiteralPath (Join-Path $evidence 'standalone-result.txt') -Value "$summary [commit $sha]"
Add-Content -LiteralPath $env:GITHUB_STEP_SUMMARY -Value "### LUCA Windows x64 playtest", '', $summary, '', $renderSummary, '', "Commit: $sha", "ZIP SHA-256: $zipHash"
Add-Content -LiteralPath $env:GITHUB_OUTPUT -Value "name=$name", "archive=$archive", "checksum=$checksum"
Write-Host $summary
Write-Host $renderSummary
