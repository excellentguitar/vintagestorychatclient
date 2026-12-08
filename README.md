# vintagestorychatclient

A lightweight WPF overlay that reads Vintage Story's `client-chat.log`
and displays chat in a separate always-on-top window. Type replies into
the input; they're appended to `outbox.txt` for your bridge to pick up.

## Requirements
- Windows (uses WPF)
- PowerShell 5.1+
- Vintage Story

## How to Run
1. Download `chatclient.ps1`.
2. Open **PowerShell** (search for it in the Start menu).
3. Navigate to the folder where you saved the script (e.g. `cd Downloads`).
4. Run:

```powershell
powershell -ExecutionPolicy Bypass -File .\chatclient.ps1
```
## Alternatively, right-click the file and choose Run with PowerShell
(may be blocked on stricter systems).

## Configuration

Auto-detects the Vintage Story data directory:

    Windows: %APPDATA%\VintagestoryData

Override with:
powershell

.\chatclient.ps1 -DataDir 'D:\Games\VintagestoryData'

Controls

    F1 — collapse/restore

    A+ / A− — text size

    × — hide

    Enter in input — send (writes to outbox.txt)

Files it writes

    %APPDATA%\VintageStoryChat\player-colours.json

    %APPDATA%\VintageStoryChat\outbox.txt