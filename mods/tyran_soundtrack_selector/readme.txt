Soundtrack Selector (X4: Foundations 9.00)
==========================================

Choose your music live, like switching radio stations.
Requires: kuertee UI Extensions and HUD.
Map Hub: if Map Hub (folder tyran_map_hub) is installed, the panel becomes a sub-tab of the
Map Hub icon instead of having its own icon.
Works with any combination of DLCs; stations for DLCs you do not own are hidden.

Install
-------
Copy the folder to: (X4 game)\extensions\tyran_soundtrack_selector\
The folder name must stay "tyran_soundtrack_selector".
Track lengths are already included; no extra step is needed.

Use
---
Open the map. A music-note icon is at the bottom of the left sidebar.
- Now playing: current track, track number, length, Previous / Next.
  Previous goes back one track, or restarts the track after 5 seconds.
- Game default: vanilla music (sector, combat, story).
- Change Combat Music:
  - Switch to normal music: replaces whatever is playing (e.g. combat music)
    until you leave the sector, then the game's own music handling returns.
  - Normal music: click to cycle what the switch plays (default: this
    sector's music; "No music" silences combat instead).
- Stations:
  - This sector's music: each sector's normal music, with no combat music.
    Follows you between sectors; keeps the track if the playlist is the same.
  - Base game / DLC stations: one soundtrack everywhere, through combat.
  - Combat music: the game's combat tracks.
  - No music: silence, until you choose something else.
Tracks are shuffled; vanilla playlist weights are respected for sector music.

Choices are not saved: every loaded game starts on game default music.
Story missions and cutscenes that play their own music can interrupt a
station; just pick it again.

The track length script (generate_track_durations.ps1)
------------------------------------------------------
The game does not tell mods when a track ends, so the mod times tracks using
their lengths, stored in ui\tyran_ss_durations.lua (included).
If a game update changes music files, refresh the lengths:
  right-click generate_track_durations.ps1 > "Run with PowerShell"
It reads the game's catalogue files (nothing is extracted or changed) and
rewrites ui\tyran_ss_durations.lua. Restart the game afterwards.
If the game folder is not found automatically:
  powershell -ExecutionPolicy Bypass -File .\generate_track_durations.ps1 -GamePath "E:\SteamLibrary\steamapps\common\X4 Foundations"
If a track ever shows "length unknown", it repeats until you press Next;
running the script fixes that.
Note: a new DLC's soundtrack also needs a mod update before it appears as a
station or in sector music; the script only covers track lengths.

Uninstall
---------
Quit, remove the folder. Saves do not depend on the mod.

Debug
-----
Launch with: -debug general -logfile debug.log
Lines starting with [SoundtrackSelector] show every change.
