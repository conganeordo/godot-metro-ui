[CmdletBinding()]
param(
    [ValidateSet('desktop-gamepad','phone-gamepad','desktop-dialog','phone-dialog','phone-pointer','desktop-pointer','launch-variants','live-tiles',
        'phone-panorama','route-audit','manipulation','standard-launches','full','classic','android-layout','android-touch')]
    [string[]]$Suite = @('desktop-pointer','phone-pointer','launch-variants','live-tiles'),
    [ValidateRange(15,480)][int]$TimeoutSeconds = 210
)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../..')).Path
$checks = @{
    'android-layout'    = @('Play-Metro-Full.cmd','METRO_ANDROID_SELFTEST','metro-full-play.log','METRO_ANDROID_WINDOW_RESULT')
    'android-touch'     = @('Play-Metro-Full.cmd','METRO_ANDROID_SELFTEST','metro-full-play.log','METRO_TOUCH_QA_RESULT','METRO_ANDROID_TOUCH_QA')
    'desktop-gamepad'   = @('Play-Metro-Full.cmd','METRO_GAMEPAD_SELFTEST','metro-full-play.log','METRO_GAMEPAD_RESULT')
    'phone-gamepad'     = @('Play-Metro-Phone.cmd','METRO_GAMEPAD_SELFTEST','metro-phone-play.log','METRO_GAMEPAD_RESULT')
    'desktop-dialog'    = @('Play-Metro-Full.cmd','METRO_DIALOG_SELFTEST','metro-full-play.log','METRO_DIALOG_RESULT')
    'phone-dialog'      = @('Play-Metro-Phone.cmd','METRO_DIALOG_SELFTEST','metro-phone-play.log','METRO_DIALOG_RESULT')
    'phone-pointer'     = @('Play-Metro-Phone.cmd','METRO_POINTER_SELFTEST','metro-phone-play.log','METRO_POINTER_RESULT')
    'desktop-pointer'   = @('Play-Metro-Full.cmd','METRO_POINTER_SELFTEST','metro-full-play.log','METRO_POINTER_RESULT')
    'launch-variants'   = @('Play-Metro-Full.cmd','METRO_LAUNCH_VARIANTS','metro-full-play.log','METRO_VARIANTS_RESULT')
    'live-tiles'        = @('Play-Live-Tiles.cmd','METRO_LIVE_SELFTEST','live-tile-play.log','METRO_LIVE_INTERACTIVE_SMOKE')
    'phone-panorama'    = @('Play-Metro-Full.cmd','METRO_PHONE_POLISH','metro-full-play.log','METRO_PHONE_POLISH_RESULT')
    'route-audit'       = @('Play-Metro-Full.cmd','METRO_AUDIT_SELFTEST','metro-full-play.log','METRO_AUDIT_RESULT')
    'manipulation'      = @('Play-Metro-Full.cmd','METRO_MANIPULATION_SELFTEST','metro-full-play.log','METRO_MANIPULATION_RESULT')
    'standard-launches' = @('Play-Metro-Full.cmd','METRO_LAUNCH_SELFTEST','metro-full-play.log','METRO_LAUNCH_RESULT')
    'full'              = @('Play-Metro-Full.cmd','METRO_FULL_SELFTEST','metro-full-play.log','METRO_FULL_SMOKE')
    'classic'           = @('Play-Metro-Full.cmd','METRO_CLASSIC_SELFTEST','metro-full-play.log','METRO_CLASSIC_NAV_RESULT')
}
$flags = @($checks.Values | ForEach-Object { $_[1] } | Select-Object -Unique)
$flags += @('METRO_SELFTEST_AUTOEXIT','METRO_QA_LOG','METRO_WIDGETS_ONLY','METRO_EDGE_WIDGETS_ONLY','METRO_MOTION_SELFTEST','METRO_LAUNCH_PERF','METRO_PHONE_RECORD',
    'METRO_LAUNCH_RECORD','METRO_CLASSIC_RECORD','METRO_MOTION_RECORD','METRO_REORDER_PROOF','METRO_ANDROID_TOUCH_QA','METRO_ANDROID_ENTRY_QA','METRO_HEADLESS','METRO_NO_PICKER')
$saved = @{}
foreach ($key in $flags) {
    $saved[$key] = [Environment]::GetEnvironmentVariable($key, 'Process')
    [Environment]::SetEnvironmentVariable($key, $null, 'Process')
}
[Environment]::SetEnvironmentVariable('METRO_SELFTEST_AUTOEXIT','1','Process')
[Environment]::SetEnvironmentVariable('METRO_NO_PICKER','1','Process')
try {
    $reports = Join-Path $root ('validation/smoke-' + [guid]::NewGuid().ToString('N'))
    $null = New-Item -ItemType Directory -Path $reports
    Write-Output "Windows smoke logs: $reports"
    foreach ($name in $Suite) {
        $launcher,$flag,$logName,$marker,$extraFlag = $checks[$name]
        $log = Join-Path $reports ($name + '-' + $logName)
        [Environment]::SetEnvironmentVariable('METRO_QA_LOG', $log, 'Process')
        [Environment]::SetEnvironmentVariable($flag, '1', 'Process')
        if ($extraFlag) { [Environment]::SetEnvironmentVariable($extraFlag, '1', 'Process') }
        try {
            $started = [DateTime]::UtcNow
            & (Join-Path $root $launcher)
            if ($LASTEXITCODE -ne 0) { throw "$launcher exited with $LASTEXITCODE" }
            $end = [DateTime]::UtcNow.AddSeconds($TimeoutSeconds)
            $receipt = $null
            do {
                Start-Sleep -Milliseconds 350
                if ((Test-Path -LiteralPath $log) -and
                    (Get-Item -LiteralPath $log).LastWriteTimeUtc -ge $started) {
                    $lines = Get-Content -Encoding UTF8 -LiteralPath $log
                    $errors = $lines | Where-Object { $_ -match '^SCRIPT ERROR:|^ERROR: Failed to load script' }
                    if ($errors) { throw "$name reported Godot script errors: $($errors -join '; ') ($log)" }
                    $receipt = $lines | Where-Object { $_ -match ('^' + [regex]::Escape($marker) + '( |$)') } | Select-Object -Last 1
                    if ($receipt) { break }
                }
            } while ([DateTime]::UtcNow -lt $end)
            if (!$receipt) { throw "$name did not report ${marker}: $log" }
            $text = $receipt.Substring($marker.Length).Trim()
            if ($text -match '^[{\[]') {
                $result = ConvertFrom-Json -InputObject $text -NoEnumerate
                if (($result -is [array] -and $result.Count -gt 0) -or
                    (($result -isnot [array]) -and (@($result.fail + $result.failures | Where-Object { $_ }).Count -gt 0))) {
                    throw "$name did not pass: $receipt"
                }
            } elseif ($text -match '(?i)\bfail\b|\berror\b|[1-9]\d*\s+failures?\b') { throw "$name did not pass: $receipt" }
            Write-Output "[$name] $receipt"
        } finally {
            [Environment]::SetEnvironmentVariable($flag, $null, 'Process')
            if ($extraFlag) { [Environment]::SetEnvironmentVariable($extraFlag, $null, 'Process') }
        }
    }
} finally {
    foreach ($key in $flags) { [Environment]::SetEnvironmentVariable($key, $saved[$key], 'Process') }
}
