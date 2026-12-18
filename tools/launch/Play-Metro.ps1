[CmdletBinding()]
param([Parameter(Mandatory)][ValidateSet('Full','Phone','LiveTiles')][string]$Mode)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Godot.ps1')
$root = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../..')).Path
$headless = $env:METRO_HEADLESS -eq '1'
$interactive = [Environment]::UserInteractive -and !$headless -and !$env:CI -and $env:METRO_NO_PICKER -ne '1'
try {
    $exe = Resolve-MetroGodot -Root $root -AllowPicker:$interactive
    if (!$exe) { exit 0 }
    $cli = Get-MetroGodotConsole -Executable $exe
    $version = Invoke-MetroGodot -Executable $cli -Root $root -EngineArguments @('--version') -Capture
    if ($version.Code -ne 0 -or $version.Output -notmatch '(?m)^4\.(?:[89]|[1-9]\d+)(?:\.|$)') {
        throw ('Expected Godot 4.8 or newer 4.x. Godot reported: ' + $version.Output.Trim())
    }

    $scene = 'res://demo/main.tscn'
    $logName = 'metro-full-play.log'
    $options = @()
    $userArgs = @()
    if ($Mode -eq 'Phone') {
        $logName = 'metro-phone-play.log'
        $options += @('--windowed','--resolution','360x690')
        $userArgs += @('--','--phone-start')
    } elseif ($Mode -eq 'LiveTiles') {
        $scene = 'res://demo/scenes/live_tiles_play.tscn'
        $logName = 'live-tile-play.log'
    }
    if (!(Test-Path -LiteralPath (Join-Path $root 'project.godot') -PathType Leaf) -or
        !(Test-Path -LiteralPath (Join-Path $root $scene.Substring(6)) -PathType Leaf)) {
        throw 'Missing project.godot or demo scene. Keep the launchers with the full checkout.'
    }
    $validation = Join-Path $root 'validation'
    $null = New-Item -ItemType Directory -Path $validation -Force
    if (!(Test-Path -LiteralPath (Join-Path $root '.godot/imported') -PathType Container)) {
        Write-Host 'Preparing Godot assets for the first launch...'
        $importLog = Join-Path $validation 'first-import.log'
        $import = Invoke-MetroGodot -Executable $cli -Root $root -EngineArguments @('--headless','--path',$root,'--import','--log-file',$importLog) -Wait
        if ($import -ne 0 -or !(Test-Path -LiteralPath $importLog -PathType Leaf) -or
            (Select-String -LiteralPath $importLog -Pattern 'SCRIPT ERROR:|ERROR: Failed to load' -Quiet)) {
            throw "Godot could not import the project. See $importLog"
        }
    }

    $log = if ($env:METRO_QA_LOG) { $env:METRO_QA_LOG } else { Join-Path $validation $logName }
    if ($Mode -eq 'Full' -and !$headless) {
        $recordings = @(
            @('METRO_PHONE_RECORD','360x690','metro-phone-portrait-native.avi','metro-phone-portrait-record.log'),
            @('METRO_LAUNCH_RECORD','1140x760','metro-launch-capture.avi','metro-launch-movie.log'),
            @('METRO_CLASSIC_RECORD','1140x760','metro-classic-nav-native.avi','metro-classic-nav-record.log'),
            @('METRO_MOTION_RECORD','1140x760','metro-rewrite-native.avi','metro-rewrite-record.log')
        )
        foreach ($entry in $recordings) {
            if ([Environment]::GetEnvironmentVariable($entry[0], 'Process')) {
                $options += @('--resolution',$entry[1],'--fixed-fps','60','--write-movie',(Join-Path $validation $entry[2]))
                $log = Join-Path $validation $entry[3]
                break
            }
        }
    }
    if ($headless) {
        $options += '--headless'
        if ($env:METRO_QUIT_AFTER -match '^[1-9]\d{0,5}$') { $options += @('--quit-after',$env:METRO_QUIT_AFTER) }
    }

    $engineArgs = @('--path',$root,'--log-file',$log) + $options + @($scene) + $userArgs
    if ($headless) {
        exit (Invoke-MetroGodot -Executable $cli -Root $root -EngineArguments $engineArgs -Wait)
    }
    Invoke-MetroGodot -Executable $exe -Root $root -EngineArguments $engineArgs
} catch {
    $message = $_.Exception.Message
    [Console]::Error.WriteLine($message)
    if ($interactive) {
        Add-Type -AssemblyName System.Windows.Forms
        $null = [System.Windows.Forms.MessageBox]::Show($message, 'Metro demo')
    }
    exit 1
}
