Vault Locator
=============
Adds a "Vault Locator" tab to the left bar of the map. The tab shows two lists:

- Not opened: the vaults you have not opened yet, named "<sector> - Data Vault". Only vaults in
  sectors you have discovered are listed. Sorted by name, or by jumps from you (see below).
- Opened: the vaults you have opened, by name. A data vault is named after the Timeline entry
  it unlocked (for example "The Flight of the Winterblossom"). An Erlking vault (Tides of
  Avarice) is named after its blueprint (for example "Erlking Main Battery Vault").
  A data vault counts as opened once its data leak is repaired; an Erlking vault once its
  blueprint crate is looted or destroyed. Sorted by name.

Two buttons above the lists change the "Not opened" list:
- "Sort by name" / "Sort by jumps": by jumps puts the nearest vaults first, counting only gates
  and highways you know. Vaults with no known route go to the end.
- "Show jumps: on/off": adds the jump count to each row, for example "(3 jumps)".
Jumps are counted when the map is opened. The settings last until you quit the game.

Click a vault to select it (click again to deselect), then press "Plot course". This sets the
same guidance as the map's own Plot Course, and also makes the vault known so it shows on the map.

Not listed: tutorial and story-only vaults.

Map Hub: if Map Hub (folder tyran_map_hub) is installed, Vault Locator becomes a sub-tab of the
Map Hub icon instead of having its own icon.

Requirements: kuertee's UI Extensions and HUD (and its own dependencies).

Installation: copy the folder "tyran_vault_locator" into "<X4 game folder>/extensions/".

Removing the mod: saves do not depend on it (save="0"). Vaults it made known stay known.

Troubleshooting: start the game with "-debug all -logfile debuglog.txt" and look for lines
starting with "Vault Locator:" and any Lua errors mentioning vault_locator_tab.lua.
