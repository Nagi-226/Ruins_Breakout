#Requires -Version 5.1
<#
.SYNOPSIS
    Bundle Godot-rasterised PNG icon frames into a Windows ICO file.
.DESCRIPTION
    Uses only .NET BinaryWriter; PNG layers keep alpha and avoid GDI handles.
    First run tools/bake_launcher_icon.gd to create the seven size frames.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$FramesDirectory,
    [string]$OutputPath = (Join-Path $PSScriptRoot '../assets/branding/snuffers_icon.ico')
)

$ErrorActionPreference = 'Stop'
$sizes = @(16, 24, 32, 48, 64, 128, 256)
$frames = @()
foreach ($size in $sizes) {
    $framePath = Join-Path $FramesDirectory ('snuffers_{0}.png' -f $size)
    $bytes = [System.IO.File]::ReadAllBytes($framePath)
    if ($bytes.Length -lt 24 -or $bytes[0] -ne 137 -or $bytes[1] -ne 80 -or $bytes[2] -ne 78 -or $bytes[3] -ne 71) {
        throw "Not a PNG icon frame: $framePath"
    }
    $width = ([int]$bytes[16] -shl 24) -bor ([int]$bytes[17] -shl 16) -bor ([int]$bytes[18] -shl 8) -bor [int]$bytes[19]
    $height = ([int]$bytes[20] -shl 24) -bor ([int]$bytes[21] -shl 16) -bor ([int]$bytes[22] -shl 8) -bor [int]$bytes[23]
    if ($width -ne $size -or $height -ne $size) { throw "Unexpected frame dimensions: $framePath" }
    $frames += ,$bytes
}

$iconStream = New-Object System.IO.MemoryStream
$writer = New-Object System.IO.BinaryWriter($iconStream)
try {
    $writer.Write([UInt16]0)
    $writer.Write([UInt16]1)
    $writer.Write([UInt16]$sizes.Count)
    $offset = [UInt32](6 + 16 * $sizes.Count)
    for ($index = 0; $index -lt $sizes.Count; $index++) {
        $dimension = if ($sizes[$index] -eq 256) { 0 } else { $sizes[$index] }
        $writer.Write([byte]$dimension)
        $writer.Write([byte]$dimension)
        $writer.Write([byte]0)
        $writer.Write([byte]0)
        $writer.Write([UInt16]1)
        $writer.Write([UInt16]32)
        $writer.Write([UInt32]$frames[$index].Length)
        $writer.Write([UInt32]$offset)
        $offset += [UInt32]$frames[$index].Length
    }
    foreach ($frame in $frames) { $writer.Write([byte[]]$frame) }
    $writer.Flush()
    $resolvedOutput = [System.IO.Path]::GetFullPath($OutputPath)
    [System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($resolvedOutput)) | Out-Null
    [System.IO.File]::WriteAllBytes($resolvedOutput, $iconStream.ToArray())
    Write-Output "ICON_ICO $resolvedOutput"
    Write-Output ('ICON_LAYERS ' + ($sizes -join ','))
}
finally {
    $writer.Dispose()
    $iconStream.Dispose()
}
