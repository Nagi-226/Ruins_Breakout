#Requires -Version 5.1
<#
.SYNOPSIS
    Install a desktop launcher for this live Snuffers Godot workspace.
.DESCRIPTION
    The GUI Godot executable starts the project's configured title/menu scene.
    An existing shortcut with a different destination is preserved.
    Readback verifies target, arguments, working directory and original icon.
#>
[CmdletBinding()]
param(
    [string]$GodotExecutable = 'D:\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64.exe',
    [string]$ProjectDirectory = (Split-Path -Parent $PSScriptRoot),
    [string]$IconPath = (Join-Path $PSScriptRoot '../assets/branding/snuffers_icon.ico'),
    [string]$DesktopDirectory = [Environment]::GetFolderPath('Desktop'),
    [string]$ShortcutName = 'Snuffers'
)

$ErrorActionPreference = 'Stop'
$enginePath = [System.IO.Path]::GetFullPath($GodotExecutable)
$projectPath = [System.IO.Path]::GetFullPath($ProjectDirectory)
$launcherIcon = [System.IO.Path]::GetFullPath($IconPath)
$desktopPath = [System.IO.Path]::GetFullPath($DesktopDirectory)
if (-not (Test-Path -LiteralPath $enginePath -PathType Leaf)) { throw "Godot GUI executable missing: $enginePath" }
if (-not (Test-Path -LiteralPath (Join-Path $projectPath 'project.godot') -PathType Leaf)) { throw "Godot project missing: $projectPath" }
if (-not (Test-Path -LiteralPath $launcherIcon -PathType Leaf)) { throw "Launcher icon missing: $launcherIcon" }
if (-not (Test-Path -LiteralPath $desktopPath -PathType Container)) { throw "Desktop directory missing: $desktopPath" }
if ([string]::IsNullOrWhiteSpace($ShortcutName) -or $ShortcutName.IndexOfAny([System.IO.Path]::GetInvalidFileNameChars()) -ge 0) {
    throw 'ShortcutName must be a single valid filename.'
}
$arguments = '--path "' + $projectPath + '"'
$shortcutPath = Join-Path $desktopPath ($ShortcutName + '.lnk')
$shell = New-Object -ComObject WScript.Shell
try {
    $shortcut = $shell.CreateShortcut($shortcutPath)
    if (Test-Path -LiteralPath $shortcutPath) {
        if ($shortcut.TargetPath -ne $enginePath -or $shortcut.Arguments -ne $arguments) {
            throw "A different launcher already exists and was preserved: $shortcutPath"
        }
    }
    $shortcut.TargetPath = $enginePath
    $shortcut.Arguments = $arguments
    $shortcut.WorkingDirectory = $projectPath
    $shortcut.IconLocation = $launcherIcon + ',0'
    $shortcut.Description = 'Snuffers | classified anomaly response'
    $shortcut.WindowStyle = 1
    $shortcut.Save()
    $check = $shell.CreateShortcut($shortcutPath)
    if ($check.TargetPath -ne $enginePath -or $check.Arguments -ne $arguments -or $check.WorkingDirectory -ne $projectPath -or $check.IconLocation -ne ($launcherIcon + ',0')) {
        throw "Shortcut readback failed: $shortcutPath"
    }
    [PSCustomObject]@{
        ShortcutPath = $shortcutPath
        TargetPath = $check.TargetPath
        Arguments = $check.Arguments
        WorkingDirectory = $check.WorkingDirectory
        IconLocation = $check.IconLocation
    }
}
finally {
    [void][Runtime.InteropServices.Marshal]::FinalReleaseComObject($shell)
}
