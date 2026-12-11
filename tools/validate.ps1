param(
    [string]$Godot = 'godot_console',
    [string]$AssetZip,
    [switch]$Full,
    [switch]$Rendered,
    [switch]$Export,
    [switch]$Offline
)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$root = Split-Path $PSScriptRoot -Parent
$engine = (Get-Command $Godot -CommandType Application).Source
$previousZip = $env:RR_ASSET_ZIP
$resolvedZip = if ($AssetZip) { (Resolve-Path -LiteralPath $AssetZip).Path }
$runId = [DateTime]::UtcNow.ToString('yyyyMMdd_HHmmss_fff')
$logs = Join-Path $root "build/validation/$runId"
New-Item -ItemType Directory -Path $logs | Out-Null
$failurePattern = '(?i)\b(?:SCRIPT ERROR|PARSE ERROR|COMPILE ERROR|ERROR:)'

function Assert-Log([string]$Log, [int]$ExitCode, [string]$Expected) {
    $hasError = Select-String -LiteralPath $Log -Pattern $failurePattern -Quiet
    $hasExpected = -not $Expected -or (Select-String -LiteralPath $Log -Pattern $Expected -Quiet)
    if ($ExitCode -ne 0 -or $hasError -or -not $hasExpected) {
        Get-Content -LiteralPath $Log -Tail 30 | Write-Host
        throw "Validation failed with exit code $ExitCode. See $Log"
    }
}

function Invoke-Check([string]$Name, [string]$Program, [string[]]$CommandArgs, [string]$Expected = '') {
    $log = Join-Path $logs "$Name.log"
    & $Program @CommandArgs *> $log
    Assert-Log $log $LASTEXITCODE $Expected
    Write-Host "$Name passed"
}

function Invoke-Slice([string]$Mode, [string]$Expected) {
    $command = @('--headless','--path',$root,'--disable-render-loop','--fixed-fps','60',
        '--quit-after','300000','--script','res://tests/run_vertical_slice.gd')
    if ($Mode) {
        $command += @('--',"--$Mode")
    }
    $name = if ($Mode) { "slice-$Mode" } else { 'slice-quick-race' }
    Invoke-Check $name $engine $command $Expected
}

Push-Location $root
try {
    if ($resolvedZip) { $env:RR_ASSET_ZIP = $resolvedZip }
    Invoke-Check 'godot-version' $engine @('--version') '^4\.7\.1\.stable\.official\.a13da4feb'
    Invoke-Check 'python-tools' 'python' @('-m','unittest','discover','-s','tests','-p','test_tools.py','-v') '^OK\b'
    Invoke-Check 'godot-import' $engine @('--headless','--path',$root,'--editor','--import')
    Invoke-Check 'godot-unit' $engine @('--headless','--path',$root,'--quit-after','300000',
        '--script','res://tests/run_all.gd') 'RR unit checks \d+; failures 0'
    Invoke-Slice '' 'Vertical slice:'

    if ($Full) {
        foreach ($matrix in @('core','extended','launch_circuits','launch_stages')) {
            $command = @('--headless','--path',$root,'--disable-render-loop','--fixed-fps','60',
                '--quit-after','900000','--script','res://tests/run_ai.gd')
            if ($matrix -ne 'core') { $command += @('--',$matrix) }
            Invoke-Check "ai-$matrix" $engine $command 'AI matrix: \d+ scenarios, 0 below minimum'
        }
        Invoke-Slice 'ghost' 'Time-trial ghost: .*passed=true'
        Invoke-Slice 'championship' 'Redline Cup standings:'
        Invoke-Slice 'career' 'endurance: .*FINISHED'
        Invoke-Slice 'drag' 'Drag: .*passed=true'
        Invoke-Slice 'elimination' 'Elimination: .*passed=true'
        Invoke-Slice 'rally' 'Rally: .*passed=true'
        Invoke-Slice 'editor-rally' 'Editor rally: .*passed=true'
        Invoke-Slice 'max-grid' 'Maximum grid: .*passed=true'
        Invoke-Slice 'split-race' 'Split race: .*passed=true'
        Invoke-Check 'licenses' $engine @('--headless','--path',$root,'--disable-render-loop','--fixed-fps','60',
            '--quit-after','300000','--script','res://tests/run_license.gd') 'Club_C .*medal=3'
    }

    if ($Rendered) {
        Invoke-Check 'audio-output' $engine @('--path',$root,'--resolution','800x450','--quit-after','12000',
            '--script','res://tests/run_audio_output.gd') 'Overlap peak=.*passed=true'
        Invoke-Check 'render-performance' $engine @('--path',$root,'--resolution','1920x1080','--quit-after','30000',
            '--script','res://tests/run_render_performance.gd') '"passed":true.*"scenario":"split"'
    }

    if ($Export) {
        $executable = Join-Path $root 'build/RetroRedline.exe'
        Invoke-Check 'windows-export' $engine @('--headless','--path',$root,'--export-release','Windows Desktop',$executable)
        $standalone = Join-Path $logs 'standalone'
        New-Item -ItemType Directory -Path $standalone | Out-Null
        $copy = Join-Path $standalone 'RetroRedline.exe'
        Copy-Item -LiteralPath $executable -Destination $copy
        $log = Join-Path $logs 'windows-content.log'
        try {
            $arguments = @('--headless','--quit-after','3600','--log-file',('"' + $log + '"'),'--','--verify-content')
            $process = Start-Process -FilePath $copy -WorkingDirectory $standalone -ArgumentList $arguments -WindowStyle Hidden -Wait -PassThru
            Assert-Log $log $process.ExitCode 'Retro Redline content check: stock=true, custom=true'
            Assert-Log $log $process.ExitCode 'Retro Redline packaged inventory: 557 vehicles, 755 textures, 726 liveries, 41 courses'
            Assert-Log $log $process.ExitCode 'Retro Redline supplied one-shots: ([1-9]\d*)/\1\s*$'
            Assert-Log $log $process.ExitCode 'Retro Redline soundtrack: 30 tracks, sedan loops: 4/4'
            Get-FileHash -LiteralPath $executable -Algorithm SHA256 | Format-List | Out-File (Join-Path $logs 'windows-sha256.log')
            Write-Host 'windows-content passed'
        } finally {
            Remove-Item -LiteralPath $copy -ErrorAction SilentlyContinue
            Remove-Item -LiteralPath $standalone -ErrorAction SilentlyContinue
        }
    }
    if ($Offline) {
        Invoke-Check 'windows-offline' 'python' @('tools/verify_offline.py','--exe',
            (Join-Path $root 'build/RetroRedline.exe'),'--log',(Join-Path $logs 'windows-offline-game.log')) 'Windows AppContainer token: yes, capabilities: 0'
        Assert-Log (Join-Path $logs 'windows-offline-game.log') 0 'Retro Redline packaged inventory: 557 vehicles, 755 textures, 726 liveries, 41 courses'
    }
    Write-Host "Validation passed. Logs are in $logs"
} finally {
    $env:RR_ASSET_ZIP = $previousZip
    Pop-Location
}
