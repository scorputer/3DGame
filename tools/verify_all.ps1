# tools/verify_all.ps1
$ErrorActionPreference = "Stop"
$Godot = if ($env:GODOT_BIN) { $env:GODOT_BIN } else { "godot" }

Write-Host "=== [1/4] Static & Structural Validation ===" -ForegroundColor Cyan
python tools/validate_project.py
if ($LASTEXITCODE -ne 0) { exit 1 }

Write-Host "=== [2/4] Godot 4.7.2 Headless Resource Import ===" -ForegroundColor Cyan
& $Godot --headless --path . --editor --quit-after 2
if ($LASTEXITCODE -ne 0) { exit 1 }

Write-Host "=== [3/4] Headless Unit, Regression & Limits Smoke Tests ===" -ForegroundColor Cyan
& $Godot --headless --path . res://tests/run_tests.tscn
if ($LASTEXITCODE -ne 0) { exit 1 }

Write-Host "=== [4/4] GPU Visual Controls, 3D Geometry & Variety Matrix QA ===" -ForegroundColor Cyan
& $Godot --path . res://tools/visual_creator_qa.tscn
if ($LASTEXITCODE -ne 0) { exit 1 }

$ShotDir = Join-Path (Get-Location) "qa_screenshots\creator_matrix"
Write-Host "=== ALL GATES PASSED ===" -ForegroundColor Green
Write-Host "Rendered screenshots saved directly to repo: $ShotDir"
