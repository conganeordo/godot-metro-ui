# Dot-source this file in developer tools that need Godot.
function Resolve-MetroGodot {
    param([string]$Override, [string]$Root, [switch]$AllowPicker)

    $path = $Override
    if (!$path) { $path = $env:GODOT_BIN }
    if (!$path) { $path = $env:METRO_GODOT_EXE } # legacy compatibility
    if ($path) {
        if (Test-Path -LiteralPath $path -PathType Leaf) {
            return (Resolve-Path -LiteralPath $path).Path
        }
        $command = Get-Command -Name $path -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($command) { return $command.Source }
        throw 'The Godot executable was not found. Check -Godot or GODOT_BIN (use a path without embedded quote marks).'
    }

    $preference = Join-Path $Root '.godot-path'
    if (Test-Path -LiteralPath $preference -PathType Leaf) {
        $path = [IO.File]::ReadAllText($preference).Trim()
        if (![string]::IsNullOrWhiteSpace($path)) {
            if (![IO.Path]::IsPathRooted($path)) { $path = Join-Path $Root $path }
            if (Test-Path -LiteralPath $path -PathType Leaf) { return (Resolve-Path -LiteralPath $path).Path }
            Write-Warning 'Ignoring a stale path in .godot-path.'
        }
    }
    $names = @('godot.exe','godot4.exe','godot','godot4')
    foreach ($arch in @('win64','win32','windows_arm64')) {
        $names += @("Godot_v4.8-stable_$arch.exe", "Godot_v4.8-stable_$($arch)_console.exe")
    }
    foreach ($name in $names) {
        $command = Get-Command -Name $name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($command) { return $command.Source }
    }

    if ($AllowPicker) {
        Add-Type -AssemblyName System.Windows.Forms
        $dialog = New-Object System.Windows.Forms.OpenFileDialog
        try {
            $dialog.Title = 'Select the Godot 4.8 executable'
            $dialog.Filter = 'Windows executable (*.exe)|*.exe'
            $dialog.CheckFileExists = $true
            $dialog.Multiselect = $false
            if ($dialog.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) { return $dialog.FileName }
            return $null
        } finally { $dialog.Dispose() }
    }
    throw 'Godot not found. Install Godot 4.8, put godot on PATH or set GODOT_BIN to the executable.'
}

function Get-MetroGodotConsole {
    param([string]$Executable)
    $console = [IO.Path]::Combine([IO.Path]::GetDirectoryName($Executable),
        [IO.Path]::GetFileNameWithoutExtension($Executable) + '_console.exe')
    if (Test-Path -LiteralPath $console -PathType Leaf) { return $console }
    return $Executable
}

function Invoke-MetroGodot {
    param([string]$Executable, [string]$Root, [string[]]$EngineArguments,
        [switch]$Wait, [switch]$Capture)
    # Windows PowerShell 5.1 lacks ProcessStartInfo.ArgumentList. Escape Windows argv
    # directly; never pass engine arguments back through cmd.exe.
    $quoted = foreach ($arg in $EngineArguments) {
        '"' + [regex]::Replace([regex]::Replace($arg, '(\\*)"', '$1$1\"'), '(\\+)$', '$1$1') + '"'
    }
    $si = New-Object System.Diagnostics.ProcessStartInfo
    $si.FileName = $Executable
    $si.WorkingDirectory = $Root
    $si.Arguments = $quoted -join ' '
    $si.UseShellExecute = $false
    $si.CreateNoWindow = $true
    $si.RedirectStandardOutput = [bool]$Capture
    $si.RedirectStandardError = [bool]$Capture
    $process = [Diagnostics.Process]::Start($si)
    try {
        if ($Capture) {
            $out = $process.StandardOutput.ReadToEndAsync()
            $err = $process.StandardError.ReadToEndAsync()
            $process.WaitForExit()
            return @{ Code=$process.ExitCode; Output=($out.Result + $err.Result) }
        }
        if ($Wait) { $process.WaitForExit(); return $process.ExitCode }
    } finally { $process.Dispose() }
}
