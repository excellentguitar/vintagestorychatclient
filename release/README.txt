VintageStoryChatClient

A lightweight WPF chat overlay for Vintage Story that displays in-game chat in a separate, always-on-top window.

Type messages and replies directly into the overlay. Messages are written to outbox.txt for your chat bridge to pick up.

Important – Before You Start

Vintage Story must be running in Borderless Windowed mode, NOT Fullscreen.

The overlay is designed to sit over the game while you play. Exclusive fullscreen mode may prevent it from displaying correctly.

Display & Scaling

This client was originally developed and tested on a 3440 × 1440 widescreen monitor with Windows display scaling enabled.

Depending on your monitor resolution, Windows scaling settings and display configuration, you may need to adjust the overlay's size or text settings to get everything looking right on your system.

Requirements
Windows
PowerShell 5.1 or newer
Vintage Story
How to Install & Run
Download the latest ZIP file from the GitHub Releases page.
Extract the ZIP file somewhere convenient.
Make sure Vintage Story is running in Borderless Windowed mode.
Double-click chatclient.bat to launch the chat client.
The overlay should appear over your game.
Alternative Launch Methods

If double-clicking the BAT file doesn't work, you can try one of the following methods.

Option 2 – Run with PowerShell

Right-click chatclient.ps1 and select Run with PowerShell.

Option 3 – Manual PowerShell Launch

If Windows prevents the script from running, open PowerShell in the extracted folder and run:

powershell
powershell -ExecutionPolicy Bypass -File .\chatclient.ps1


The execution policy bypass should only be needed if the normal launch methods fail.

Configuration

The client automatically detects the Vintage Story data directory.

Default location:

text
%APPDATA%\VintagestoryData


You can override this location when launching the script manually:

powershell
.\chatclient.ps1 -DataDir 'D:\Games\VintagestoryData'

Controls
Control	Action
F1	Collapse / restore window
A+	Increase text size
A−	Decrease text size
×	Hide window
Enter	Send message (writes to outbox.txt)
Files Created

The client stores its configuration and outgoing messages in:

text
%APPDATA%\VintageStoryChat\

player-colours.json – Stores player colour preferences.
outbox.txt – Stores outgoing messages for the chat bridge to process.
Planned Features & Future Development

The Vintage Story Chat Client is a work in progress. There are several ideas for expanding its functionality and making communication with friends and other players easier.

1. Integrated Message Input & Name Autocomplete
A dedicated textbox for composing and sending messages and replies.
Autocomplete suggestions for player names as you type.
Messages forwarded through Vintage Story's normal in-game chat interface.
2. Friend Activity Notifications
Notifications when friends come online or start playing.
Alerts when friends join a game or become available.
An easier way to see which friends are currently playing.
3. Group Chat Integration
Explore integration with Vintage Story groups.
Bring group conversations together into a more unified chat experience.
Reduce the need to switch between separate chat panes.
4. Third-Party Chat Integration

Potential future integration with external communication platforms, including:

Discord
IRC
Mumble
TeamSpeak

The goal is to explore ways to bring different communication platforms together without constantly switching between applications.

Development & Feedback

These features are planned or under consideration and are not necessarily available in the current release.

Development priorities may change based on technical feasibility, community feedback and the direction of the project.

Suggestions, bug reports and feedback are welcome. The aim is to keep improving the Vintage Story Chat Client and make it an increasingly useful companion for players.

More features and improvements are planned as the project evolves!