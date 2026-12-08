Add-Type -AssemblyName System.Windows.Forms

if (-not ("ScreenInfo2" -as [type])) {
Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class ScreenInfo2 {
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] public static extern int GetSystemMetrics(int n);
    [DllImport("user32.dll")] public static extern IntPtr GetDC(IntPtr h);
    [DllImport("gdi32.dll")]  public static extern int GetDeviceCaps(IntPtr hdc, int idx);
    [DllImport("user32.dll")] public static extern int ReleaseDC(IntPtr h, IntPtr dc);
    public const int SM_CXSCREEN = 0;
    public const int SM_CYSCREEN = 1;
    public const int LOGPIXELSX  = 88;
    public static double DpiScale() {
        IntPtr dc = GetDC(IntPtr.Zero);
        int dpi = GetDeviceCaps(dc, LOGPIXELSX);
        ReleaseDC(IntPtr.Zero, dc);
        return dpi / 96.0;
    }
}
"@
}

[ScreenInfo2]::SetProcessDPIAware() | Out-Null

$physW = [ScreenInfo2]::GetSystemMetrics([ScreenInfo2]::SM_CXSCREEN)
$physH = [ScreenInfo2]::GetSystemMetrics([ScreenInfo2]::SM_CYSCREEN)
$dpiScale = [ScreenInfo2]::DpiScale()

Write-Host "Detected physical screen: ${physW}x${physH}  DPI scale: $dpiScale"

$winW = [int]($physW * 0.27)
$winH = [int]($physH * 0.86)
$left = [int]($physW * 0.01)
$top  = [int]($physH * 0.02)
$stub = [int][Math]::Max(48, [int]($physH * 0.05))

$cfg = [ordered]@{
    desiredPhysWidth  = $winW
    desiredPhysHeight = $winH
    desiredPhysLeft   = $left
    desiredPhysTop    = $top
    stubPhys          = $stub
    detectedScreenW   = $physW
    detectedScreenH   = $physH
    dpiScale          = $dpiScale
}

$dir = Join-Path $env:APPDATA 'VintageStoryChat'
if (!(Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
$file = Join-Path $dir 'config.json'
$cfg | ConvertTo-Json | Set-Content -LiteralPath $file -Encoding UTF8

Write-Host "Wrote config: $file"
$cfg | ConvertTo-Json