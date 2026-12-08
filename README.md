
# VintageStoryChatClient

A lightweight, always-on-top WPF chat overlay for [Vintage Story](https://www.vintagestory.at/).

View in-game chat in a separate window without having to constantly open the game's chat interface. Type messages and replies directly into the overlay, with outgoing messages written to `outbox.txt` for your chat bridge to process.

---

## ⚠️ Important: Before You Start

**Vintage Story MUST be running in Borderless Windowed mode, NOT Fullscreen.**

The overlay is designed to sit on top of the game while you play. Exclusive fullscreen mode may prevent the overlay from displaying correctly.

### Display Resolution & Scaling

This client was originally developed and tested on a **3440 × 1440 widescreen monitor with Windows display scaling enabled**.

Depending on your monitor resolution, Windows scaling settings and display configuration, you may need to adjust the overlay size or text settings to get the best appearance on your system.

---

## Requirements

- Windows
- PowerShell 5.1 or newer
- Vintage Story

---

## Installation & Setup

Getting started is straightforward:

1. Visit the [GitHub Releases page](https://github.com/excellentguitar/vintagestorychatclient/releases).
2. Download the latest `chatclient-v0.1-alpha.zip`.
3. Extract the ZIP file somewhere convenient.
4. Start Vintage Story and switch to **Borderless Windowed** mode.
5. Double-click **`chatclient.bat`** to launch the client.
6. The chat overlay should appear over your game.

That's it! No manual PowerShell commands should normally be necessary.

### Alternative Launch Methods

If double-clicking `chatclient.bat` doesn't work, try one of these alternatives.

**Option 2 – Run with PowerShell**

Right-click `chatclient.ps1` and select **Run with PowerShell**.

**Option 3 – Manual PowerShell Launch**

If Windows prevents the script from running, open PowerShell in the extracted folder and run:

```powershell
powershell -ExecutionPolicy Bypass -File .\chatclient.ps1
```

The execution policy bypass should only be necessary if the normal launch methods fail.

---

## Configuration

The client automatically detects the Vintage Story data directory.

**Default location:**

```text
%APPDATA%\VintagestoryData
```

You can override this location when launching the script manually:

```powershell
.\chatclient.ps1 -DataDir 'D:\Games\VintagestoryData'
```

---

## Controls

| Control | Action |
|:---:|---|
| **F1** | Collapse / restore the overlay |
| **A+** | Increase text size |
| **A−** | Decrease text size |
| **×** | Hide the overlay |
| **Enter** | Send message (writes to `outbox.txt`) |

---

## Files & Storage

The client stores its configuration and outgoing messages in:

```text
%APPDATA%\VintageStoryChat\
```

| File | Description |
|---|---|
| `player-colours.json` | Stores player colour preferences |
| `outbox.txt` | Stores outgoing messages for the chat bridge to process |

---

## Roadmap & Planned Features

The Vintage Story Chat Client is a work in progress. There are several ideas planned to expand its functionality and make communicating with friends and other players easier.

### 1. Integrated Message Input & Name Autocomplete

- A dedicated textbox for composing and sending messages and replies.
- Autocomplete suggestions for player names as you type.
- Messages forwarded through Vintage Story's normal in-game chat interface.

### 2. Friend Activity Notifications

- Notifications when friends come online or start playing.
- Alerts when friends join a game or become available.
- An easier way to see which friends are currently playing.

### 3. Group Chat Integration

- Explore integration with Vintage Story groups.
- Bring group conversations together into a more unified chat experience.
- Reduce the need to switch between separate chat panes.

### 4. Third-Party Chat Integration

Potential future integration with external communication platforms:

- Discord
- IRC
- Mumble
- TeamSpeak

The goal is to explore ways to bring different communication platforms together without constantly switching between applications.

---

## Development & Feedback

These features are planned or under consideration and are not necessarily available in the current release.

Development priorities may change based on technical feasibility, community feedback and the direction of the project.

Suggestions, bug reports and feedback are welcome!

The aim is to keep improving the Vintage Story Chat Client and make it an increasingly useful companion for players.

**More features and improvements are planned as the project evolves!**

---

## Links

- [Download Latest Release](https://github.com/excellentguitar/vintagestorychatclient/releases)
- [GitHub Repository](https://github.com/excellentguitar/vintagestorychatclient)
- [Report Issues & Suggest Features](https://github.com/excellentguitar/vintagestorychatclient/issues)
