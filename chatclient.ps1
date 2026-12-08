Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase

# ---------- Win32 P/Invokes ----------
if (-not ("VSOverlayWin32" -as [type])) {
    Add-Type @"
using System;
using System.Diagnostics;
using System.Runtime.InteropServices;

public static class VSOverlayWin32 {
    // Move/resize
    [DllImport("user32.dll", SetLastError=true)]
    public static extern bool SetWindowPos(IntPtr hWnd, IntPtr after, int x, int y, int cx, int cy, uint flags);
    [DllImport("user32.dll")]
    public static extern bool ReleaseCapture();
    [DllImport("user32.dll", SetLastError=true)]
    public static extern IntPtr SendMessage(IntPtr hWnd, int msg, IntPtr w, IntPtr l);

    // Low-level keyboard hook
    public delegate IntPtr LowLevelProc(int nCode, IntPtr wParam, IntPtr lParam);
    [DllImport("user32.dll", SetLastError=true)]
    public static extern IntPtr SetWindowsHookEx(int idHook, LowLevelProc lpfn, IntPtr hMod, uint dwThreadId);
    [DllImport("user32.dll", SetLastError=true)]
    public static extern bool UnhookWindowsHookEx(IntPtr hhk);
    [DllImport("user32.dll")]
    public static extern IntPtr CallNextHookEx(IntPtr hhk, int nCode, IntPtr wParam, IntPtr lParam);
    [DllImport("kernel32.dll", CharSet=CharSet.Unicode)]
    public static extern IntPtr GetModuleHandle(string name);

    public const int WH_KEYBOARD_LL = 13;
    public const int WM_KEYDOWN = 0x0100;
    public const int VK_F1 = 0x70;

    public static IntPtr HookId = IntPtr.Zero;
    public static LowLevelProc HookProc;
    public static Action OnF1;

    public static void StartHook() {
        if (HookId != IntPtr.Zero) return;
        HookProc = Callback;
        IntPtr hMod = GetModuleHandle(null);
        HookId = SetWindowsHookEx(WH_KEYBOARD_LL, HookProc, hMod, 0);
        if (HookId == IntPtr.Zero) {
            int err = Marshal.GetLastWin32Error();
            throw new Exception("SetWindowsHookEx failed, error " + err);
        }
    }

    public static void StopHook() {
        if (HookId == IntPtr.Zero) return;
        UnhookWindowsHookEx(HookId);
        HookId = IntPtr.Zero;
    }

    private static IntPtr Callback(int nCode, IntPtr wParam, IntPtr lParam) {
        try {
            if (nCode >= 0 && wParam == (IntPtr)WM_KEYDOWN) {
                int vk = Marshal.ReadInt32(lParam);
                if (vk == VK_F1) {
                    var f = OnF1;
                    if (f != null) { f(); return (IntPtr)1; }
                }
            }
        } catch {}
        return CallNextHookEx(HookId, nCode, wParam, lParam);
    }
}
"@
}

# ---------- Globals ----------
$script:Log        = "$env:APPDATA\VintagestoryData\Logs\client-chat.log"
$script:ColourFile = "$env:APPDATA\VintageStoryChat\player-colours.json"
$script:Outbox     = "$env:APPDATA\VintageStoryChat\outbox.txt"

# Desired physical-pixel geometry (what you measured)
# --- geometry: auto-detect on first run, load config otherwise ---
$cfgPath = Join-Path $env:APPDATA 'VintageStoryChat\config.json'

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

function New-GeometryConfig {
    [ScreenInfo2]::SetProcessDPIAware() | Out-Null
    $w = [ScreenInfo2]::GetSystemMetrics([ScreenInfo2]::SM_CXSCREEN)
    $h = [ScreenInfo2]::GetSystemMetrics([ScreenInfo2]::SM_CYSCREEN)
    $scale = [ScreenInfo2]::DpiScale()
    $c = [ordered]@{
        desiredPhysWidth  = [int]($w * 0.27)
        desiredPhysHeight = [int]($h * 0.86)
        desiredPhysLeft   = [int]($w * 0.01)
        desiredPhysTop    = [int]($h * 0.02)
        stubPhys          = [int][Math]::Max(48, [int]($h * 0.05))
        detectedScreenW   = $w
        detectedScreenH   = $h
        dpiScale          = $scale
    }
    $dir = Split-Path $cfgPath
    if (!(Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $c | ConvertTo-Json | Set-Content -LiteralPath $cfgPath -Encoding UTF8
    return $c
}

$cfg = $null
if (Test-Path $cfgPath) {
    try { $cfg = Get-Content -LiteralPath $cfgPath -Raw | ConvertFrom-Json } catch {}
}
if (-not $cfg) {
    Write-Host "[geom] first run - detecting screen and writing config"
    $cfg = New-GeometryConfig
}

$script:DesiredPhysWidth  = [int]$cfg.desiredPhysWidth
$script:DesiredPhysHeight = [int]$cfg.desiredPhysHeight
$script:DesiredPhysLeft   = [int]$cfg.desiredPhysLeft
$script:DesiredPhysTop    = [int]$cfg.desiredPhysTop
$script:StubPhys          = [int]$cfg.stubPhys
Write-Host ("[geom] {0}x{1} @ {2},{3}" -f $script:DesiredPhysWidth,$script:DesiredPhysHeight,$script:DesiredPhysLeft,$script:DesiredPhysTop)

$script:TextSize        = 12
$script:MinTextSize     = 9
$script:MaxTextSize     = 22
$script:Collapsed       = $false
$script:Visible         = $true
$script:FollowingBottom = $true
$script:ProgrammaticScroll = $false
$script:InitialLoad     = $true
$script:LastLines       = @()
$script:ScrollViewer    = $null
$script:Timer           = $null
$script:WindowHandle    = [IntPtr]::Zero
$script:Window          = $null
$script:ChatText        = $null
$script:ChatRow         = $null
$script:ChatInput       = $null
$script:PlayerRegistry  = @{}
$script:PlayerColours   = @()

for ($i = 0; $i -lt 120; $i++) {
    $hue = ($i * 137.508) % 360
    $s = 0.68; $l = 0.76
    $c = (1 - [Math]::Abs(2 * $l - 1)) * $s
    $h = $hue / 60
    $x = $c * (1 - [Math]::Abs(($h % 2) - 1))
    $m = $l - $c / 2
    if ($h -lt 1) { $r=$c; $g=$x; $b=0 }
    elseif ($h -lt 2) { $r=$x; $g=$c; $b=0 }
    elseif ($h -lt 3) { $r=0; $g=$c; $b=$x }
    elseif ($h -lt 4) { $r=0; $g=$x; $b=$c }
    elseif ($h -lt 5) { $r=$x; $g=0; $b=$c }
    else { $r=$c; $g=0; $b=$x }
    $red = [int](($r+$m)*255); $green = [int](($g+$m)*255); $blue = [int](($b+$m)*255)
    $script:PlayerColours += "#{0:X2}{1:X2}{2:X2}" -f $red,$green,$blue
}

$folder = Split-Path $script:ColourFile
if (!(Test-Path $folder)) { New-Item -ItemType Directory -Path $folder -Force | Out-Null }
if (Test-Path $script:ColourFile) {
    try {
        $saved = Get-Content -LiteralPath $script:ColourFile -Raw | ConvertFrom-Json
        foreach ($p in $saved.PSObject.Properties) { $script:PlayerRegistry[$p.Name] = $p.Value }
    } catch { Write-Warning "Could not load saved player colours." }
}

function Get-PlayerColour {
    param([string]$Name)
    $key = $Name.ToLowerInvariant()
    if (!$script:PlayerRegistry.ContainsKey($key)) {
        $used = @($script:PlayerRegistry.Values)
        $available = @($script:PlayerColours | Where-Object { $_ -notin $used })
        if ($available.Count -gt 0) { $colour = $available[0] }
        else { $colour = $script:PlayerColours[$script:PlayerRegistry.Count % 120] }
        $script:PlayerRegistry[$key] = $colour
        try { $script:PlayerRegistry | ConvertTo-Json | Set-Content -LiteralPath $script:ColourFile -Encoding UTF8 } catch {}
    }
    return $script:PlayerRegistry[$key]
}

if (!(Test-Path $script:Log)) {
    Write-Host "Chat log not found: $script:Log" -ForegroundColor Red
    Read-Host "Press Enter to exit"; return
}

# ---------- XAML ----------
[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Vintage Story Chat"
        Width="390" Height="500" MinWidth="64" MinHeight="30"
        WindowStyle="None" AllowsTransparency="True" Background="Transparent"
        Topmost="True" ResizeMode="CanResizeWithGrip" ShowInTaskbar="False"
        WindowStartupLocation="Manual">
    <Window.Resources>
        <Style TargetType="ScrollBar">
            <Setter Property="Width" Value="6"/>
            <Setter Property="Background" Value="Transparent"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="ScrollBar">
                        <Grid Background="Transparent">
                            <Track x:Name="PART_Track" IsDirectionReversed="True">
                                <Track.Thumb>
                                    <Thumb><Thumb.Template>
                                        <ControlTemplate TargetType="Thumb">
                                            <Border Background="#30FFFFFF" CornerRadius="3"/>
                                        </ControlTemplate>
                                    </Thumb.Template></Thumb>
                                </Track.Thumb>
                            </Track>
                        </Grid>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
    </Window.Resources>
    <Border Background="#D916202A" BorderBrush="#40546A" BorderThickness="1" CornerRadius="5">
        <Grid>
            <Grid.RowDefinitions>
                <RowDefinition Height="30"/>
                <RowDefinition x:Name="ChatRow" Height="*"/>
                <RowDefinition Height="Auto"/>
            </Grid.RowDefinitions>
            <Border Grid.Row="0" Background="#F0273445" CornerRadius="5,5,0,0" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="ClearType">
                <DockPanel LastChildFill="True" Margin="5,0">
                    <TextBlock Text="CHAT" Foreground="#8FC9FF" FontWeight="Bold" FontSize="10"
                               VerticalAlignment="Center" Margin="3,0"/>
                    <StackPanel Orientation="Horizontal" DockPanel.Dock="Right">
                        <Button x:Name="RestoreButton" Content="↕" FontFamily="Segoe UI Symbol" FontSize="16" ToolTip="Restore" Width="30" Background="Transparent" Foreground="#8FC9FF" BorderThickness="0"/>
                        <Button x:Name="BiggerButton" Content="A+" FontFamily="Segoe UI" FontSize="13" ToolTip="Bigger" Width="32" Background="Transparent" Foreground="White" BorderThickness="0" FontWeight="Bold"/>
                        <Button x:Name="SmallerButton" Content="A-" FontFamily="Segoe UI" FontSize="13" ToolTip="Smaller" Width="32" Background="Transparent" Foreground="White" BorderThickness="0" FontWeight="Bold"/>
                        <Button x:Name="HideButton" Content="×" FontFamily="Segoe UI Symbol" FontSize="19" ToolTip="Hide (F1)" Width="30" Background="Transparent" Foreground="#FF8888" BorderThickness="0"/>
                    </StackPanel>
                </DockPanel>
            </Border>
            <RichTextBox x:Name="ChatText" Grid.Row="1" Margin="7,4" Background="Transparent"
                         Foreground="#E8EDF5" BorderThickness="0" FontSize="12" FontFamily="Segoe UI"
                         IsReadOnly="True" IsDocumentEnabled="False"
                         VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled"/>
            <Border Grid.Row="2" Background="#F0273445" CornerRadius="0,0,5,5" Margin="0,2,0,0">
                <TextBox x:Name="ChatInput" Margin="6,4" Background="#FF1A2530" Foreground="#E8EDF5"
                         CaretBrush="#E8EDF5" BorderThickness="0" FontSize="12" FontFamily="Segoe UI" MaxLength="240"/>
            </Border>
        </Grid>
    </Border>
</Window>
'@

try {
    $reader = New-Object System.Xml.XmlNodeReader $xaml
    $script:Window = [Windows.Markup.XamlReader]::Load($reader)
} catch {
    Write-Host $_.Exception.Message -ForegroundColor Red; Read-Host "Enter to exit"; return
}

$script:ChatText    = $script:Window.FindName("ChatText")
$script:ChatRow     = $script:Window.FindName("ChatRow")
$script:ChatInput   = $script:Window.FindName("ChatInput")
$restoreButton      = $script:Window.FindName("RestoreButton")
$biggerButton       = $script:Window.FindName("BiggerButton")
$smallerButton      = $script:Window.FindName("SmallerButton")
$hideButton         = $script:Window.FindName("HideButton")

# ---------- DPI helpers ----------
function Get-DpiScale {
    $src = [System.Windows.PresentationSource]::FromVisual($script:Window)
    if ($null -eq $src) { return 1.0 }
    return $src.CompositionTarget.TransformToDevice.M11
}

function Get-PhysRect {
    # Returns current window position/size in physical pixels.
    $scale = Get-DpiScale
    return @{
        L = [int][Math]::Round($script:Window.Left   * $scale)
        T = [int][Math]::Round($script:Window.Top    * $scale)
        W = [int][Math]::Round($script:Window.Width  * $scale)
        H = [int][Math]::Round($script:Window.Height * $scale)
    }
}

function Set-PhysRect {
    param([int]$L, [int]$T, [int]$W, [int]$H)
    if ($script:WindowHandle -eq [IntPtr]::Zero) {
        Write-Host "[geom] window handle not ready"
        return
    }
    # SWP_NOZORDER=0x0004 | SWP_NOACTIVATE=0x0010
    $ok = [VSOverlayWin32]::SetWindowPos($script:WindowHandle, [IntPtr]::Zero, $L, $T, $W, $H, 0x0014)
    Write-Host ("[geom] SetWindowPos {0},{1} {2}x{3} -> {4}" -f $L,$T,$W,$H,$ok)
}

# ---------- Toggle ----------
function Set-OverlayCollapsed {
    if ($script:Collapsed) { return }

    $r = Get-PhysRect
    Write-Host ("[collapse] capturing expanded: {0},{1} {2}x{3}" -f $r.L,$r.T,$r.W,$r.H)
    if ($r.W -gt 100 -and $r.H -gt 40) {
        $script:DesiredPhysLeft   = $r.L
        $script:DesiredPhysTop    = $r.T
        $script:DesiredPhysWidth  = $r.W
        $script:DesiredPhysHeight = $r.H
    }

    $script:Collapsed = $true
    $script:ChatRow.Height = [System.Windows.GridLength]::new(0)
    $script:ChatInput.Visibility = [System.Windows.Visibility]::Collapsed
    $toolbar = $script:Window.Content.Child.Children[0]
    if ($null -ne $toolbar) { $toolbar.Visibility = [System.Windows.Visibility]::Collapsed }

    Set-PhysRect $script:DesiredPhysLeft $script:DesiredPhysTop $script:StubPhys $script:StubPhys
}

function Restore-Overlay {
    $script:Collapsed = $false
    $script:ChatRow.Height = [System.Windows.GridLength]::new(1, [System.Windows.GridUnitType]::Star)
    $script:ChatInput.Visibility = [System.Windows.Visibility]::Visible
    $toolbar = $script:Window.Content.Child.Children[0]
    if ($null -ne $toolbar) { $toolbar.Visibility = [System.Windows.Visibility]::Visible }

    Set-PhysRect $script:DesiredPhysLeft $script:DesiredPhysTop $script:DesiredPhysWidth $script:DesiredPhysHeight
}

function Invoke-F1Action {
    Write-Host ("[F1] fired, collapsed={0}" -f $script:Collapsed)
    if ($script:Collapsed) { Restore-Overlay } else { Set-OverlayCollapsed }
}

function Find-ScrollViewer {
    param($Control)
    if (!$Control) { return $null }
    if ($Control -is [System.Windows.Controls.ScrollViewer]) { return $Control }
    for ($i = 0; $i -lt [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($Control); $i++) {
        $child = [System.Windows.Media.VisualTreeHelper]::GetChild($Control, $i)
        $res = Find-ScrollViewer $child
        if ($res) { return $res }
    }
    return $null
}

function New-ChatParagraph {
    param([string]$Line)
    $p = New-Object System.Windows.Documents.Paragraph
    $p.Margin = New-Object System.Windows.Thickness(0,0,0,2)
    $timeMatch = [regex]::Match($Line, '^\d{1,2}\.\d{1,2}\.\d{4}\s+(\d{2}:\d{2}):\d{2}')
    $ts = if ($timeMatch.Success) { $timeMatch.Groups[1].Value } else { "--:--" }
    $timeRun = New-Object System.Windows.Documents.Run("$ts ")
    $timeRun.Foreground = [System.Windows.Media.Brushes]::Gray
    $timeRun.FontSize = 10
    $p.Inlines.Add($timeRun)
    $clean = $Line -replace '^\d{1,2}\.\d{1,2}\.\d{4}\s+\d{2}:\d{2}:\d{2}\s+\[Chat\]\s*', ''
    $clean = $clean -replace '\s+@\s+-?\d+\s*$', ''
    if ($clean -match 'Found \d+ traces of ore|No traces of ore') {
        $oreMatches = [regex]::Matches($clean, '(?:Poor|Very poor|Decent|High|Very high|Ultra high)?\s*<a href="handbook://[^"]+">(?<ore>[^<]+)</a>\s*<font[^>]*>\s*\((?<amount>[\d.]+‰)\)')
        $items = @(foreach ($ore in $oreMatches) { "$($ore.Groups['ore'].Value) $($ore.Groups['amount'].Value)" })
        if ($items.Count -gt 0) { $result = "[PROPICK] " + ($items -join " | ") }
        elseif ($clean -match 'No traces of ore') { $result = "[PROPICK] No ore traces" }
        else { $result = "[PROPICK] " + ($clean -replace '<[^>]+>', '') }
        $run = New-Object System.Windows.Documents.Run($result)
        $run.Foreground = [System.Windows.Media.Brushes]::LightGreen
        $run.FontWeight = [System.Windows.FontWeights]::SemiBold
        $p.Inlines.Add($run); return $p
    }
    $pattern = '^(?:<font\s+color="[^"]+"\s*>\s*)?<strong>(?<name>[^<]+):</strong>(?:\s*</font>)?\s*(?<message>.*)$'
    $match = [regex]::Match($clean, $pattern, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
    if ($match.Success) {
        $name = $match.Groups["name"].Value.Trim()
        $message = $match.Groups["message"].Value
        $colour = Get-PlayerColour $name
        $nameRun = New-Object System.Windows.Documents.Run("$name ")
        $nameRun.FontWeight = [System.Windows.FontWeights]::Bold
        $converter = New-Object System.Windows.Media.BrushConverter
        $nameRun.Foreground = $converter.ConvertFromString($colour)
        $messageRun = New-Object System.Windows.Documents.Run($message)
        $messageRun.Foreground = [System.Windows.Media.Brushes]::White
        $p.Inlines.Add($nameRun); $p.Inlines.Add($messageRun)
    } else {
        $plain = $clean -replace '<[^>]+>', ''
        $run = New-Object System.Windows.Documents.Run($plain)
        $run.Foreground = [System.Windows.Media.Brushes]::LightGray
        $p.Inlines.Add($run)
    }
    return $p
}

function Set-ChatDocument {
    param([string[]]$Lines)
    $doc = New-Object System.Windows.Documents.FlowDocument
    $doc.PagePadding = New-Object System.Windows.Thickness(0)
    foreach ($line in $Lines) { $doc.Blocks.Add((New-ChatParagraph $line)) }
    $script:ChatText.Document = $doc
}

function Initialize-Chat {
    $lines = @(Get-Content -LiteralPath $script:Log -Tail 100 -ErrorAction Stop)
    $script:LastLines = @($lines)
    Set-ChatDocument $lines
    $script:InitialLoad = $false
    $script:ChatText.Dispatcher.BeginInvoke([Action]{
        if ($script:ScrollViewer) {
            $script:ProgrammaticScroll = $true
            $script:ScrollViewer.ScrollToEnd()
            $script:ProgrammaticScroll = $false
        }
        $script:FollowingBottom = $true
    }, [System.Windows.Threading.DispatcherPriority]::ContextIdle) | Out-Null
}

function Update-ChatDisplay {
    $lines = @(Get-Content -LiteralPath $script:Log -Tail 100 -ErrorAction Stop)
    if ($script:InitialLoad) { Initialize-Chat; return }
    $oldCount = $script:LastLines.Count
    $newCount = $lines.Count
    $overlap = 0
    if ($oldCount -gt 0 -and $newCount -gt 0) {
        $maxOverlap = [Math]::Min($oldCount, $newCount)
        for ($candidate = $maxOverlap; $candidate -ge 1; $candidate--) {
            $matches = $true
            for ($j = 0; $j -lt $candidate; $j++) {
                $oldIndex = $oldCount - $candidate + $j
                if ($script:LastLines[$oldIndex] -cne $lines[$j]) { $matches = $false; break }
            }
            if ($matches) { $overlap = $candidate; break }
        }
    }
    if ($overlap -eq 0 -and $newCount -gt 0) {
        $wasFollowing = $script:FollowingBottom
        Set-ChatDocument $lines
        $script:LastLines = @($lines)
        $script:ChatText.Dispatcher.BeginInvoke([Action]{
            if ($wasFollowing) { $script:ChatText.ScrollToEnd(); $script:FollowingBottom = $true }
        }, [System.Windows.Threading.DispatcherPriority]::ContextIdle) | Out-Null
        return
    }
    $newLines = @($lines | Select-Object -Skip $overlap)
    if ($newLines.Count -eq 0) { return }
    $wasFollowing = $script:FollowingBottom
    foreach ($line in $newLines) { $script:ChatText.Document.Blocks.Add((New-ChatParagraph $line)) }
    while ($script:ChatText.Document.Blocks.Count -gt 100) {
        $script:ChatText.Document.Blocks.Remove($script:ChatText.Document.Blocks.FirstBlock)
    }
    $script:LastLines = @($lines)
    if ($wasFollowing) {
        $script:ChatText.Dispatcher.BeginInvoke([Action]{
            $script:ChatText.UpdateLayout(); $script:ChatText.ScrollToEnd()
            if ($script:ScrollViewer) { $script:ScrollViewer.ScrollToEnd() }
            $script:FollowingBottom = $true
        }, [System.Windows.Threading.DispatcherPriority]::ContextIdle) | Out-Null
    }
}

# ---------- Buttons ----------
$restoreButton.Add_Click({ Restore-Overlay })
$biggerButton.Add_Click({
    if ($script:TextSize -lt $script:MaxTextSize) {
        $script:TextSize = [Math]::Min($script:MaxTextSize, $script:TextSize + 1)
        $script:ChatText.FontSize = $script:TextSize
    }
})
$smallerButton.Add_Click({
    if ($script:TextSize -gt $script:MinTextSize) {
        $script:TextSize = [Math]::Max($script:MinTextSize, $script:TextSize - 1)
        $script:ChatText.FontSize = $script:TextSize
    }
})
$hideButton.Add_Click({
    $script:Visible = $false
    $script:Window.Hide()
})

$script:ChatInput.Add_KeyDown({
    param($s, $e)
    if ($e.Key -ne [System.Windows.Input.Key]::Enter) { return }
    $text = $script:ChatInput.Text
    if ([string]::IsNullOrWhiteSpace($text)) { $script:ChatInput.Clear(); return }
    try { Add-Content -LiteralPath $script:Outbox -Value $text -Encoding UTF8 }
    catch { Write-Warning "Could not write to outbox: $($_.Exception.Message)" }
    $script:ChatInput.Clear()
    $e.Handled = $true
})

$chatToolbar = $script:Window.Content.Child.Children[0]
$chatToolbar.Add_PreviewMouseLeftButtonDown({
    $source = $_.OriginalSource
    while ($source -and $source -ne $chatToolbar) {
        if ($source -is [System.Windows.Controls.Button]) { return }
        $source = [System.Windows.Media.VisualTreeHelper]::GetParent($source)
    }
    [VSOverlayWin32]::ReleaseCapture() | Out-Null
    [VSOverlayWin32]::SendMessage($script:WindowHandle, 0x00A1, [IntPtr]2, [IntPtr]::Zero) | Out-Null
})

# ---------- Lifecycle ----------
$script:Window.Add_SourceInitialized({
    $script:WindowHandle = [System.Windows.Interop.WindowInteropHelper]::new($script:Window).Handle
    Write-Host ("[init] hwnd=0x{0:X}" -f $script:WindowHandle.ToInt64())
})

$script:Window.Add_Loaded({
    $script:ScrollViewer = Find-ScrollViewer $script:ChatText
    if ($script:ScrollViewer) {
        $script:ScrollViewer.Add_ScrollChanged({
            if ($script:ProgrammaticScroll -or $script:Collapsed) { return }
            if ($_.VerticalChange -ne 0) {
                $atBottom = ($script:ScrollViewer.VerticalOffset -ge ($script:ScrollViewer.ScrollableHeight - 2))
                $script:FollowingBottom = $atBottom
            }
        })
    }

    # Position at desired physical geometry
    $script:Window.Left   = $script:DesiredPhysLeft   / (Get-DpiScale)
    $script:Window.Top    = $script:DesiredPhysTop    / (Get-DpiScale)
    $script:Window.Width  = $script:DesiredPhysWidth  / (Get-DpiScale)
    $script:Window.Height = $script:DesiredPhysHeight / (Get-DpiScale)
    Set-PhysRect $script:DesiredPhysLeft $script:DesiredPhysTop $script:DesiredPhysWidth $script:DesiredPhysHeight

    try { Initialize-Chat } catch { Write-Warning "Init chat failed: $($_.Exception.Message)" }

    $script:Timer = New-Object System.Windows.Threading.DispatcherTimer
    $script:Timer.Interval = [TimeSpan]::FromSeconds(1)
    $script:Timer.Add_Tick({
        try { Update-ChatDisplay } catch { Write-Warning "Chat update failed: $($_.Exception.Message)" }
    })
    $script:Timer.Start()

    # Register F1 hook
    try {
        [VSOverlayWin32]::OnF1 = [Action]{ Invoke-F1Action }
        [VSOverlayWin32]::StartHook()
        Write-Host "[init] F1 low-level hook installed"
    } catch {
        Write-Warning "F1 hook failed: $($_.Exception.Message)"
    }
})

$script:Window.Add_Closed({
    if ($script:Timer) { $script:Timer.Stop() }
    try { [VSOverlayWin32]::StopHook() } catch {}
})

$script:Window.ShowDialog() | Out-Null