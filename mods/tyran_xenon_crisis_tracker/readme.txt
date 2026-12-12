Xenon Crisis Tracker
====================
Adds a "Xenon Crisis" tab (crisis mission icon) to the left bar of the map.

The tab shows:
- invasion progress (started, in progress, number of the final invasion, how many are still to come)
- the likely targets of the next invasion with their probabilities, or "Unpredictable"
  when every sector with your property has already been invaded
- all invasions of the current crisis with their start times and status
- a button to start the next invasion now (with confirmation). The game picks the sector
  as usual; the Xenon fleet appears there after 30-60 seconds, Boso announces it, and it
  then flies in. Up to 4 invasions can run at the same time, as in the base game.
- a button to end the crisis with the next invasion (with confirmation). It is disabled
  when the next invasion is already the final one or the final invasion is under way.

If you end the crisis early, any of Boso Ta's three progress messages that were not sent
yet are sent in order right after the final invasion ends, before the finale starts.

Map Hub: if Map Hub (folder tyran_map_hub) is installed, the tab becomes a sub-tab of the
Map Hub icon instead of having its own icon.

Requirements: kuertee's UI Extensions and HUD (and its own dependencies).

Installation: copy the folder "xenon_crisis_tracker" into "<X4 game folder>/extensions/".

The start button needs a small hook in the crisis script, added by the diff patch
md/crisis_xenon_khaak_combo.xml. Everything else only reads the crisis or changes its
variables.

Removing the mod: saves do not depend on it (save="0"), so you can remove it and keep
playing. The crisis then continues under the base game's rules; a lowered invasion count
stays lowered. If you ended the crisis early and the final invasion has not ended yet,
first deactivate the mod in Settings > Extensions and save, so Boso's remaining progress
messages are handed back to the game.

How the prediction works: the game picks the next sector with
md.Player_Evaluator.GetSectorAtPlottedValueFactor, using a random factor between 0.5 and 0.9
and skipping sectors already invaded during this crisis. The mod calls the same function
for 81 evenly spaced factors and shows how often each sector comes back. It is a snapshot of
where your property is right now and is recalculated every 20 seconds.

Troubleshooting: if the start button reports that the request had no effect, the crisis hook
was not added to your running crisis. Look for "XCT:" lines in the log as described below.
Start the game with "-debug all -logfile debuglog.txt" and look for lines
starting with "XCT:" and any Lua errors mentioning xct_crisis_tab.lua.
