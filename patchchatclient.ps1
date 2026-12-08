$ErrorActionPreference = "Stop"
$file = Join-Path $PSScriptRoot "chatclient.ps1"
if (-not (Test-Path $file)) { throw "chatclient.ps1 not found next to this script." }

$src = Get-Content -LiteralPath $file -Raw

# already patched? bail.
if ($src -match 'config\.json') {
    Write-Host "Already patched — config.json loader present. Nothing to do."
    return
}

# the exact block we expect to replace
$old = @'
$script:DesiredPhysWidth  = 914
$script:DesiredPhysHeight = 1312
$script:DesiredPhysLeft   = 72
$script:DesiredPhysTop    = 20
$script:StubPhys          = 64
'@

if (-not $src.Contains($old)) {
    throw "Could not find the geometry block to replace. Aborting (file unchanged)."
}

$new = @'
# --- geometry: load config.json if present, else safe defaults ---
$script:DesiredPhysWidth  = 914
$script:DesiredPhysHeight = 1312
$script:DesiredPhysLeft   = 72
$script:DesiredPhysTop    = 20
$script:StubPhys          = 64

$cfgPath = Join-Path $env:APPDATA 'VintageStoryChat\config.json'
if (Test-Path $cfgPath) {
    try {
        $cfg = Get-Content -LiteralPath $cfgPath -Raw | ConvertFrom-Json
        if ($cfg.desiredPhysWidth)  { $script:DesiredPhysWidth  = [int]$cfg.desiredPhysWidth }
        if ($cfg.desiredPhysHeight) { $script:DesiredPhysHeight = [int]$cfg.desiredPhysHeight }
        if ($null -ne $cfg.desiredPhysLeft) { $script:DesiredPhysLeft = [int]$cfg.desiredPhysLeft }
        if ($null -ne $cfg.desiredPhysTop)  { $script:DesiredPhysTop  = [int]$cfg.desiredPhysTop }
        if ($cfg.stubPhys)          { $script:StubPhys          = [int]$cfg.stubPhys }
        Write-Host ("[geom] config: {0}x{1} @ {2},{3}" -f $script:DesiredPhysWidth,$script:DesiredPhysHeight,$script:DesiredPhysLeft,$script:DesiredPhysTop)
    } catch {
        Write-Warning "config.json unreadable, using defaults: $($_.Exception.Message)"
    }
} else {
    Write-Host "[geom] no config.json; using built-in defaults (run setup.ps1 to tune)"
}
'@

Copy-Item -LiteralPath $file -Destination "$file.bak" -Force
$patched = $src.Replace($old, $new)
Set-Content -LiteralPath $file -Value $patched -Encoding UTF8 -NoNewline

Write-Host "Patched: $file  (backup: $file.bak)"