[CmdletBinding()]
param(
    [string]$Godot,
    [string]$AddonRoot
)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../..')).Path
. (Join-Path $root 'tools/launch/Godot.ps1')
$Godot = Resolve-MetroGodot -Override $Godot -Root $root
if (!$AddonRoot) { $AddonRoot = Join-Path $root 'addons/metro' }
$AddonRoot = (Resolve-Path -LiteralPath $AddonRoot).Path
if (!(Test-Path -LiteralPath (Join-Path $AddonRoot 'metro.gd') -PathType Leaf)) {
    throw "Invalid addon folder: $AddonRoot"
}
$target = Join-Path $root ('validation/consumer-run-' + [guid]::NewGuid().ToString('N'))
$addons = Join-Path $target 'addons'
$null = New-Item -ItemType Directory -Path (Join-Path $addons 'metro') -Force
[IO.File]::WriteAllText((Join-Path $target '.metro-test'), 'Isolated consumer fixture')
foreach ($asset in (Get-ChildItem -LiteralPath $AddonRoot -Force)) {
    Copy-Item -LiteralPath $asset.FullName -Destination (Join-Path $addons 'metro') -Recurse
}
foreach ($file in @('consumer_main.gd','consumer.tscn')) {
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot $file) -Destination $target
}
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'consumer.project.txt') -Destination (Join-Path $target 'project.godot')
Write-Output "Isolated test project: $target"
$cli = Get-MetroGodotConsole -Executable $Godot
$import = Invoke-MetroGodot -Executable $cli -Root $target -EngineArguments @('--headless','--path',$target,'--import') -Capture
if ($import.Code -ne 0 -or $import.Output -match 'SCRIPT ERROR:|ERROR: Failed to load') {
    Write-Output $import.Output
    throw 'Consumer import failed'
}
$log = Join-Path $target 'consumer.log'
$run = Invoke-MetroGodot -Executable $cli -Root $target -EngineArguments @('--headless','--path',$target,'--log-file',$log,'--quit-after','600') -Capture
if ($run.Code -ne 0 -or $run.Output -notmatch '(?m)^METRO_CONSUMER_CHECKS \d+ FAILURES 0\s*$' -or $run.Output -match 'SCRIPT ERROR:|ERROR: Failed to load') {
    Write-Output $run.Output
    throw "Consumer test failed: $log"
}
($run.Output -split '\r?\n') | Where-Object { $_ -like 'METRO_CONSUMER_CHECKS*' }
