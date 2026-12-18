[CmdletBinding()]
param(
    [switch]$StageOnly,
    [ValidatePattern('^[A-Za-z0-9][A-Za-z0-9_.-]*$')]
    [string]$Name = 'metro-addon'
)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../..')).Path
$source = Join-Path $root 'addons/metro'
if (!(Test-Path -LiteralPath (Join-Path $source 'metro.gd') -PathType Leaf)) {
    throw "Missing runtime addon: $source"
}
$stage = Join-Path $root ('validation/package-' + [guid]::NewGuid().ToString('N'))
$parent = Join-Path $stage 'addons'
$null = New-Item -ItemType Directory -Path $parent -Force
$packageRoot = Join-Path $parent 'metro'
$runtimeExtensions = @('.gd','.gdshader','.uid','.import','.tscn','.tres','.svg','.png','.webp','.jpeg','.jpg','.ttf','.otf')
$notices = @('LICENSE.txt','fonts/OFL.txt','fonts/NotoSansSC-OFL.txt')
foreach ($notice in $notices) {
    if (!(Test-Path -LiteralPath (Join-Path $source $notice) -PathType Leaf)) { throw "Missing distribution notice: $notice" }
}
foreach ($file in Get-ChildItem -LiteralPath $source -File -Recurse) {
    $relative = $file.FullName.Substring($source.Length + 1).Replace('\','/')
    if ($relative -match '(^|/)\.' -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)) { continue }
    if (($relative -notin $notices) -and ($file.Extension -notin $runtimeExtensions)) { continue }
    $copied = Join-Path $packageRoot $relative
    $null = New-Item -ItemType Directory -Path (Split-Path -Parent $copied) -Force
    Copy-Item -LiteralPath $file.FullName -Destination $copied
}
Write-Output $stage
if ($StageOnly) { return }
$dist = Join-Path $root 'dist'
$null = New-Item -ItemType Directory -Path $dist -Force
$ignore = Join-Path $dist '.gdignore'
if (!(Test-Path -LiteralPath $ignore)) { [IO.File]::WriteAllText($ignore, '') }
$archive = Join-Path $dist ($Name + '.zip')
if (Test-Path -LiteralPath $archive) { throw "Will not overwrite existing package: $archive" }
Add-Type -AssemblyName System.IO.Compression.FileSystem
$pending = Join-Path $dist ($Name + '.' + [guid]::NewGuid().ToString('N') + '.tmp')
$zip = [IO.Compression.ZipFile]::Open($pending, [IO.Compression.ZipArchiveMode]::Create)
try {
    foreach ($file in (Get-ChildItem -LiteralPath $parent -File -Recurse | Sort-Object FullName)) {
        $relative = $file.FullName.Substring($stage.Length + 1).Replace('\', '/')
        if (!$relative.StartsWith('addons/metro/')) { throw "Unexpected file in addon staging: $relative" }
        $null = [IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
            $zip, $file.FullName, $relative, [IO.Compression.CompressionLevel]::Optimal
        )
    }
} finally { $zip.Dispose() }
Move-Item -LiteralPath $pending -Destination $archive
Get-FileHash -LiteralPath $archive -Algorithm SHA256
