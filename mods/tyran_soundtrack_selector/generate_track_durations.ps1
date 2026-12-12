<#
  Soundtrack Selector - track length generator.

  Reads the length of every music track directly from the game's catalogue files (.cat/.dat),
  without extracting anything, and writes ui\tyran_ss_durations.lua next to this script.
  The mod uses these lengths to move on to the next track automatically.

  The mod ships with track lengths already. Run this only after a game update that changes music files:
    Right-click this file > "Run with PowerShell"
  or from a PowerShell window:
    powershell -ExecutionPolicy Bypass -File .\generate_track_durations.ps1
  If the game is not in the default Steam folder, pass it:
    powershell -ExecutionPolicy Bypass -File .\generate_track_durations.ps1 -GamePath "E:\SteamLibrary\steamapps\common\X4 Foundations"

  It only reads game files. The only file it writes is ui\tyran_ss_durations.lua in this mod.
#>
param(
    [string]$GamePath = ""
)

$ErrorActionPreference = "Stop"

function Find-GamePath {
    $candidates = @()
    # The mod is normally installed at <game>\extensions\tyran_soundtrack_selector
    $candidates += (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent)
    $candidates += "C:\Program Files (x86)\Steam\steamapps\common\X4 Foundations"
    $candidates += "C:\Program Files\Steam\steamapps\common\X4 Foundations"
    foreach ($c in $candidates) {
        if ($c -and (Test-Path (Join-Path $c "01.cat"))) { return $c }
    }
    return $null
}

if (-not $GamePath) { $GamePath = Find-GamePath }
if (-not $GamePath -or -not (Test-Path (Join-Path $GamePath "01.cat"))) {
    Write-Host "Could not find the X4 game folder. Run again with -GamePath ""<your X4 Foundations folder>""." -ForegroundColor Red
    exit 1
}
Write-Host "Game folder: $GamePath"

function Read-Bytes([string]$file, [long]$offset, [int]$count) {
    $fs = [System.IO.File]::Open($file, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
    try {
        [void]$fs.Seek($offset, [System.IO.SeekOrigin]::Begin)
        $buf = New-Object byte[] $count
        $read = 0
        while ($read -lt $count) {
            $n = $fs.Read($buf, $read, $count - $read)
            if ($n -le 0) { break }
            $read += $n
        }
        return $buf
    } finally {
        $fs.Close()
    }
}

function Find-Pattern([byte[]]$data, [byte[]]$pattern, [bool]$last) {
    # Uses the native Array.IndexOf/LastIndexOf on the first byte, then verifies the rest.
    $first = $pattern[0]
    $limit = $data.Length - $pattern.Length
    if ($limit -lt 0) { return -1 }
    if ($last) { $i = [Array]::LastIndexOf($data, $first, $limit) } else { $i = [Array]::IndexOf($data, $first, 0) }
    while ($i -ge 0 -and $i -le $limit) {
        $match = $true
        for ($j = 1; $j -lt $pattern.Length; $j++) {
            if ($data[$i + $j] -ne $pattern[$j]) { $match = $false; break }
        }
        if ($match) { return $i }
        if ($last) {
            if ($i -eq 0) { return -1 }
            $i = [Array]::LastIndexOf($data, $first, $i - 1)
        } else {
            if ($i + 1 -gt $limit) { return -1 }
            $i = [Array]::IndexOf($data, $first, $i + 1)
        }
    }
    return -1
}

$OggS   = [byte[]](0x4F, 0x67, 0x67, 0x53)                   # "OggS"
$Vorbis = [byte[]](0x01, 0x76, 0x6F, 0x72, 0x62, 0x69, 0x73) # "\x01vorbis"
$Opus   = [System.Text.Encoding]::ASCII.GetBytes("OpusHead")

function Get-OggDuration([byte[]]$head, [byte[]]$tail) {
    $rate = 0; $preskip = 0
    $v = Find-Pattern $head $Vorbis $false
    if ($v -ge 0) {
        $rate = [BitConverter]::ToUInt32($head, $v + 12)
    } else {
        $o = Find-Pattern $head $Opus $false
        if ($o -ge 0) { $rate = 48000; $preskip = [BitConverter]::ToUInt16($head, $o + 10) }
    }
    if ($rate -le 0) { return $null }
    $p = Find-Pattern $tail $OggS $true
    if ($p -lt 0 -or ($p + 14) -gt $tail.Length) { return $null }
    $granule = [BitConverter]::ToInt64($tail, $p + 6)
    if ($granule -le 0) { return $null }
    return ($granule - $preskip) / $rate
}

function Get-WavDuration([byte[]]$head, [long]$size) {
    if ([System.Text.Encoding]::ASCII.GetString($head, 0, 4) -ne "RIFF") { return $null }
    $pos = 12; $byteRate = 0
    while ($pos + 8 -le $head.Length) {
        $id = [System.Text.Encoding]::ASCII.GetString($head, $pos, 4)
        $len = [BitConverter]::ToUInt32($head, $pos + 4)
        if ($id -eq "fmt ") { $byteRate = [BitConverter]::ToUInt32($head, $pos + 16) }
        elseif ($id -eq "data") {
            if ($byteRate -le 0) { return $null }
            $dataLen = [Math]::Min([long]$len, $size - $pos - 8)
            return $dataLen / $byteRate
        }
        $pos += 8 + $len + ($len % 2)
    }
    return $null
}

# Catalogues: base game first, then each DLC. Later catalogues override earlier ones.
$catalogues = @()
Get-ChildItem -Path $GamePath -Filter "*.cat" | Where-Object { $_.Name -match '^\d+\.cat$' } | Sort-Object Name |
    ForEach-Object { $catalogues += [pscustomobject]@{ Cat = $_.FullName; Prefix = "" } }
$extDir = Join-Path $GamePath "extensions"
if (Test-Path $extDir) {
    Get-ChildItem -Path $extDir -Directory | Where-Object { $_.Name -like "ego_dlc_*" } | Sort-Object Name | ForEach-Object {
        $dlc = $_
        Get-ChildItem -Path $dlc.FullName -Filter "*.cat" | Where-Object { $_.Name -match '^ext_\d+\.cat$' } | Sort-Object Name |
            ForEach-Object { $catalogues += [pscustomobject]@{ Cat = $_.FullName; Prefix = "extensions\" + $dlc.Name.ToLower() + "\" } }
    }
}

$entries = @{}   # key -> @{ Dat; Offset; Size; Ext }
foreach ($c in $catalogues) {
    $dat = [System.IO.Path]::ChangeExtension($c.Cat, ".dat")
    if (-not (Test-Path $dat)) { continue }
    $offset = [long]0
    foreach ($line in [System.IO.File]::ReadLines($c.Cat)) {
        # "<path with possible spaces> <size> <timestamp> <md5>"
        $parts = $line.TrimEnd().Split(' ')
        if ($parts.Length -lt 4) { continue }
        $size = [long]$parts[$parts.Length - 3]
        $path = ($parts[0..($parts.Length - 4)] -join ' ').Replace('/', '\')
        $lower = $path.ToLower()
        if ($lower.StartsWith("music\")) {
            $ext = [System.IO.Path]::GetExtension($lower)
            $key = $c.Prefix + $lower.Substring(0, $lower.Length - $ext.Length)
            $entries[$key] = @{ Dat = $dat; Offset = $offset; Size = $size; Ext = $ext }
        }
        $offset += $size
    }
}
Write-Host ("Music files found in catalogues: " + $entries.Count)

$results = New-Object System.Collections.Generic.List[string]
$failed = New-Object System.Collections.Generic.List[string]
$i = 0
foreach ($key in ($entries.Keys | Sort-Object)) {
    $i++
    Write-Progress -Activity "Reading track lengths" -Status $key -PercentComplete (100 * $i / $entries.Count)
    $e = $entries[$key]
    $duration = $null
    try {
        $headLen = [int][Math]::Min($e.Size, 65536)
        $head = Read-Bytes $e.Dat $e.Offset $headLen
        if ($e.Ext -eq ".ogg" -or $e.Ext -eq ".opus") {
            $tailLen = [int][Math]::Min($e.Size, 131072)
            $tail = Read-Bytes $e.Dat ($e.Offset + $e.Size - $tailLen) $tailLen
            $duration = Get-OggDuration $head $tail
        } elseif ($e.Ext -eq ".wav") {
            $duration = Get-WavDuration $head $e.Size
        }
    } catch {
        $duration = $null
    }
    if ($duration -and $duration -gt 0) {
        $luaKey = $key.Replace('\', '\\').Replace('"', '\"')
        $results.Add(('	["{0}"] = {1},' -f $luaKey, [Math]::Round($duration, 2).ToString([System.Globalization.CultureInfo]::InvariantCulture)))
    } else {
        $failed.Add($key + $e.Ext)
    }
}
Write-Progress -Activity "Reading track lengths" -Completed

$outDir = Join-Path $PSScriptRoot "ui"
if (-not (Test-Path $outDir)) { New-Item -ItemType Directory -Path $outDir | Out-Null }
$outFile = Join-Path $outDir "tyran_ss_durations.lua"
$lua = @()
$lua += "-- Generated by generate_track_durations.ps1 on " + (Get-Date -Format "yyyy-MM-dd HH:mm") + ". Track lengths in seconds."
$lua += "TyranSS_Durations = {"
$lua += $results
$lua += "}"
[System.IO.File]::WriteAllLines($outFile, $lua, (New-Object System.Text.UTF8Encoding($false)))

Write-Host ("Track lengths written: " + $results.Count + " -> " + $outFile) -ForegroundColor Green
if ($failed.Count -gt 0) {
    Write-Host ("Could not read " + $failed.Count + " file(s):") -ForegroundColor Yellow
    $failed | Select-Object -First 20 | ForEach-Object { Write-Host ("  " + $_) }
}
Write-Host "Restart the game (or load a save) for the mod to pick up the new lengths."
if ($Host.Name -eq "ConsoleHost" -and -not $env:TYRAN_NO_PAUSE) { Read-Host "Press Enter to close" | Out-Null }
