Spymaster
=========
Adds a "Spymaster" tab to the left bar of the map. It appears once you have a diplomacy
agent or any influence.

The tab shows:
- your influence level, with a dropdown to set it to any level from None to Very High.
  The influence is set to the start of the chosen level, so it can also be lowered.
  Note: higher influence also makes agent actions cost more money and take longer
  (base game rule).
- a "Make all gift effects known" button. Normally the Diplomacy screen shows a question mark
  for a bribe good until you have used it on that faction. The button makes every pairing
  known at once (every diplomacy faction x every bribe good, DLC factions and goods included),
  so the screen shows a green arrow for goods the faction likes (+10% success chance) and a
  red arrow for all others (-5%). It can be pressed again at any time, for example after
  installing a DLC.
- all your agents with their rank, negotiation skill and espionage skill. The "+" button
  next to a skill raises it to the next level:
  Unskilled (0) > Novice (10) > Competent (20) > Proficient (50) > Experienced (100) > Expert (200).
  The rank follows from both skills added together; Spymaster (400) needs Expert in both.
  Reaching Spymaster unlocks the base game's Spymaster achievement, as it normally would.

Map Hub: if Map Hub (folder tyran_map_hub) is installed, Spymaster becomes a sub-tab of the
Map Hub icon instead of having its own icon.

Requirements: kuertee's UI Extensions and HUD (and its own dependencies).

Installation: copy the folder "tyran_spymaster" into "<X4 game folder>/extensions/".

Removing the mod: saves do not depend on it (save="0"). Raised skills and changed influence stay.

Troubleshooting: start the game with "-debug all -logfile debuglog.txt" and look for lines
starting with "Spymaster:" and any Lua errors mentioning spymaster_tab.lua.
