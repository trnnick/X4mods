Map Hub
=======
Gathers the map tabs of tyran_nick's mods under one left-bar icon ("Map Hub"). The panel shows
a row of sub-tabs, one per mod; click one to show that mod's page. The icon is hidden while no
page has anything to show.

Without Map Hub, each mod keeps its own icon. Installing or removing Map Hub needs no other change.

Mods that support Map Hub so far: Spymaster, Xenon Crisis Tracker, Soundtrack Selector,
Raider Invasions.

Requirements: kuertee's UI Extensions and HUD (and its own dependencies).

Installation: copy the folder "tyran_map_hub" into "<X4 game folder>/extensions/".

Removing the mod: saves do not depend on it (save="0").

For mod authors: see the comment at the top of ui/map_hub.lua for TyranMapHub.registerPage.

Troubleshooting: start the game with "-debug all -logfile debuglog.txt" and look for lines
starting with "Map Hub:" in Lua errors.
