[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Archive,
    [string]$Godot
)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../..')).Path
$zipPath = (Resolve-Path -LiteralPath $Archive).Path
$expected = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
foreach ($path in (git -C $root ls-files -- addons/metro)) { $null = $expected.Add($path) }
if ($LASTEXITCODE -ne 0 -or $expected.Count -eq 0) { throw 'Could not read the tracked add-on manifest' }

$required = @(
    'addons/metro/metro.gd',
    'addons/metro/LICENSE.txt',
    'addons/metro/fonts/OFL.txt',
    'addons/metro/fonts/NotoSansSC-OFL.txt',
    'addons/metro/fonts/Lato-Light.ttf',
    'addons/metro/fonts/Lato-Regular.ttf',
    'addons/metro/fonts/NotoSansSC-Variable.ttf'
)
$seen = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [IO.Compression.ZipFile]::OpenRead($zipPath)
try {
    foreach ($entry in $zip.Entries) {
        $path = $entry.FullName
        if (!$expected.Contains($path) -or !$seen.Add($path)) {
            throw "Unexpected or duplicate entry in add-on archive: $path"
        }
        $expectedHash = (Get-FileHash -LiteralPath (Join-Path $root $path)).Hash
        $stream = $entry.Open()
        try {
            if ((Get-FileHash -InputStream $stream).Hash -ne $expectedHash) {
                throw "Archive does not match the checked-out add-on: $path"
            }
        } finally { $stream.Dispose() }
    }
    if (!$seen.SetEquals($expected)) { throw 'Add-on archive is missing tracked runtime files' }
    foreach ($path in $required) {
        if (!$seen.Contains($path)) { throw "Missing entry or distribution notice: $path" }
    }
} finally { $zip.Dispose() }
Write-Output "METRO_ADDON_ARCHIVE $($seen.Count) files verified (including all MIT and OFL notices)"

$extract = Join-Path $root ('validation/verified-addon-' + [guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $extract
Expand-Archive -LiteralPath $zipPath -DestinationPath $extract
$params = @{ AddonRoot = (Join-Path $extract 'addons/metro') }
if ($Godot) { $params.Godot = $Godot }
& (Join-Path $PSScriptRoot 'test-consumer.ps1') @params
