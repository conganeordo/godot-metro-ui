[CmdletBinding()]
param([string]$Godot,[switch]$WithLog)
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\..')).Path
$fixture=Join-Path $root ('validation/phone-portrait-' + [guid]::NewGuid().ToString('N'))
$marker=Join-Path $fixture '.metro-test'
$null=New-Item -Path $fixture -ItemType Directory -Force
[IO.File]::WriteAllText($marker,'Native portrait Movie Maker fixture; source copied from local Metro root')
foreach($name in @( 'addons','demo','tests','Play-Metro-Full.cmd')) {
 Copy-Item -LiteralPath (Join-Path $root $name) -Destination $fixture -Recurse -Force
}
$ini=[IO.File]::ReadAllText((Join-Path $root 'project.godot'))
$ini=[regex]::Replace($ini,'(?m)^window/size/viewport_width=\d+','window/size/viewport_width=360')
$ini=[regex]::Replace($ini,'(?m)^window/size/viewport_height=\d+','window/size/viewport_height=690')
[IO.File]::WriteAllText((Join-Path $fixture 'project.godot'),$ini,[Text.UTF8Encoding]::new($false))
. (Join-Path $root 'tools/launch/Godot.ps1')
$Godot = Resolve-MetroGodot -Override $Godot -Root $root
$launchDir = Join-Path $fixture 'tools/launch'
$null = New-Item -ItemType Directory -Path $launchDir -Force
foreach ($file in @('Godot.ps1','Play-Metro.ps1')) {
    Copy-Item -LiteralPath (Join-Path $root ('tools/launch/' + $file)) -Destination $launchDir
}
$cli=Get-MetroGodotConsole -Executable $Godot
$pre=Invoke-MetroGodot -Executable $cli -Root $fixture -EngineArguments @('--headless','--path',$fixture,'--import') -Capture
if($pre.Code -ne 0 -or $pre.Output -match 'SCRIPT ERROR|Failed to load script'){Write-Output $pre.Output;throw 'Portrait copy import failed'}
$previous=@{}
$launchFlags=@{GODOT_BIN=$Godot;METRO_NO_PICKER=1;METRO_PHONE_POLISH='1';METRO_PHONE_RECORD='1'}
foreach($flag in $launchFlags.Keys){
    $previous[$flag]=[Environment]::GetEnvironmentVariable($flag,'Process')
    [Environment]::SetEnvironmentVariable($flag,$launchFlags[$flag],'Process')
}
try {
    $stamp=Get-Date
    & (Join-Path $fixture 'Play-Metro-Full.cmd')
    if ($LASTEXITCODE -ne 0) { throw 'Portrait launcher failed' }
} finally {
    foreach($flag in $launchFlags.Keys){[Environment]::SetEnvironmentVariable($flag,$previous[$flag],'Process')}
}
$log=Join-Path $fixture 'validation\metro-phone-portrait-record.log'
$end=(Get-Date).AddSeconds(150);$h=$null
do{
 Start-Sleep -Milliseconds 400
 if((Test-Path -LiteralPath $log) -and (Get-Item -LiteralPath $log).LastWriteTime -gt $stamp){
  $h=Select-String -LiteralPath $log -Pattern '^METRO_PHONE_POLISH_RESULT '|Select-Object -Last 1
  if($h){break}
  if(Select-String -LiteralPath $log -Pattern 'SCRIPT ERROR' -Quiet){Get-Content $log -Tail 35;throw 'Portrait movie script error'}
 }
}while((Get-Date) -lt $end)
if(!$h){throw 'No portrait movie result'}
$hit=$h.Line.Substring('METRO_PHONE_POLISH_RESULT '.Length)|ConvertFrom-Json
if(@($hit.fail|Where-Object{$_}).Count){Get-Content $log -Tail 42;throw 'Movie interaction did not complete'}
$avi=Join-Path $fixture 'validation\metro-phone-portrait-native.avi'
for($i=0;$i -lt 24;$i++){try{$f=[IO.File]::Open($avi,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::Read);$f.Dispose();break}catch{Start-Sleep -Milliseconds 250}}
Write-Output "Native movie: $avi"
Write-Output "Validation log: $log"
if ($WithLog) { Get-Content -LiteralPath $log }
Select-String -LiteralPath $log -Pattern 'Movie Maker mode enabled|METRO_PHONE_CLIP_MARK|METRO_PHONE_POLISH_RESULT' | ForEach-Object {$_.Line}
