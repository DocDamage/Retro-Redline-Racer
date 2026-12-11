param([Parameter(Mandatory=$true)][string]$AssetZip, [Parameter(Mandatory=$true)][string]$Godot)
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot -Parent)
function Run-Checked([string]$Exe, [string[]]$Arguments) {
    & $Exe @Arguments
    if ($LASTEXITCODE -ne 0) { throw "Failed ($LASTEXITCODE): $Exe $Arguments" }
}
Run-Checked 'python' @('-m','pip','install','-r','requirements.txt')
Run-Checked 'python' @('tools/import_assets.py',$AssetZip)
$topDownArchive = 'assets/Top-Down Cars 500+.zip'
$iconicArchive = 'assets/free_iconic_cars.zip'
if ((Test-Path -LiteralPath $topDownArchive) -and (Test-Path -LiteralPath $iconicArchive)) {
    Run-Checked 'python' @('tools/import_extra_vehicles.py',$topDownArchive,$iconicArchive)
}
Run-Checked 'python' @('tools/build_tracks.py')
Run-Checked 'python' @('tools/build_lab.py')
Run-Checked 'python' @('tools/build_registry.py')
$env:RR_ASSET_ZIP = (Resolve-Path $AssetZip).Path
Run-Checked 'python' @('-m','unittest','discover','-s','tests','-p','test_tools.py','-v')
$characterAssets = 'assets/Wheels_in_pixels/character'
if ((Test-Path -LiteralPath $characterAssets -PathType Container) -and
    -not (Test-Path -LiteralPath (Join-Path $characterAssets '.gdignore'))) {
    New-Item -ItemType File -Path (Join-Path $characterAssets '.gdignore') | Out-Null
}
Run-Checked $Godot @('--version')
Run-Checked $Godot @('--headless','--path','.','--editor','--import')
Run-Checked $Godot @('--headless','--path','.','--script','res://tests/run_all.gd')
Write-Host 'Setup and tests passed. Start Godot with --path . or open project.godot.'
