# X4: Foundations mods

A collection of mods for **X4: Foundations** (built for game version 9.00). Each mod lives in its own folder under [`mods/`](mods/) and is installed independently.

## Repository layout

```
X4mods/
├── README.md            this file
├── .gitignore
└── mods/
    ├── tyran_astrid_order/
    ├── tyran_fleetkillcredit/
    ├── tyran_khaak_hybrid_batteries/
    ├── tyran_map_hub/
    ├── tyran_paint_trader/
    ├── tyran_raider_invasions/
    ├── tyran_soundtrack_selector/
    ├── tyran_spawn_unused_ships/
    ├── tyran_spymaster/
    ├── tyran_standoff_attack/
    ├── tyran_vault_locator/
    └── tyran_xenon_crisis_tracker/
```

Every folder under `mods/` is a complete, ready-to-install X4 extension (its `content.xml` is at the folder root). Some mods also include their own `readme.txt` with more detail.

## Mods at a glance

| Mod | Folder | Required | Optional |
|---|---|---|---|
| Astrid Order | `tyran_astrid_order` | Tides of Avarice DLC, kuertee UI Extensions and HUD | Map Hub |
| Fleet Kill Credit | `tyran_fleetkillcredit` | X4 9.00+ | SirNukes Mod Support APIs |
| Kha'ak Hybrid Main Batteries | `tyran_khaak_hybrid_batteries` | — | Cradle of Humanity, Kingdom End, Split Vendetta DLCs |
| Map Hub | `tyran_map_hub` | kuertee UI Extensions and HUD | — |
| Paint Trader | `tyran_paint_trader` | X4 7.00+ | SirNukes Mod Support APIs |
| Raider Invasions | `tyran_raider_invasions` | kuertee UI Extensions and HUD | Map Hub, Cradle of Humanity |
| Soundtrack Selector | `tyran_soundtrack_selector` | kuertee UI Extensions and HUD | Map Hub, any DLC |
| Spawn Unused Ships | `tyran_spawn_unused_ships` | Split Vendetta, Timelines DLCs | — |
| Spymaster | `tyran_spymaster` | kuertee UI Extensions and HUD | Map Hub |
| Standoff Attack | `tyran_standoff_attack` | X4 9.00+ | SirNukes Mod Support APIs |
| Vault Locator | `tyran_vault_locator` | kuertee UI Extensions and HUD | Map Hub, Tides of Avarice, Envoy Pack |
| Xenon Crisis Tracker | `tyran_xenon_crisis_tracker` | kuertee UI Extensions and HUD | Map Hub |

## Mod descriptions

### Astrid Order
Adds an **Astrid Order** tab to the map's left bar. Order an Astrid-class ship for 500,000,000 Cr; it is built at the wharf closest to the station you choose and flown there by a courier, who hands it over to you (without crew) on arrival. A mission guides you to it, and the courier calls for help if attacked. Money sink for late game.

### Fleet Kill Credit
Get paid for what your fleet does. In the base game only kills from the ship you fly yourself earn bounties and reputation. This mod extends that to your other ships, adds **assist credit** when your ships did enough damage but someone else landed the final shot, and pays rewards for distant kills silently with a logbook entry instead of a comm call. Fully configurable through Extension Options (with SirNukes Mod Support APIs). Based on *Better Kill Credit* by Mysterial; do not use both together. Safe to add to or remove from an existing save.

### Kha'ak Hybrid Main Batteries
Adds six new capital-ship main batteries combining Kha'ak or Xenon technology with faction guns: two Kha'ak violet-beam hybrids (Terran ATF XL and Boron Ray) and four Xenon hybrids (Argon Behemoth, Paranid Odysseus, Split Rattlesnake, Teladi Phoenix). Vanilla weapons are untouched; these are extra choices for the same slots. Available after the endgame Kha'ak/Xenon crisis is completed.

### Map Hub
Gathers the map tabs of these mods under one left-bar icon with a row of sub-tabs. Without it, each mod keeps its own icon. Supported by Astrid Order, Spymaster, Xenon Crisis Tracker, Soundtrack Selector, Raider Invasions and Vault Locator.

### Paint Trader
Adds a paint trader next to the ship trader at shipyards, wharfs and equipment docks, selling every paint job sorted by faction, source and quality. Optional price scale in Extension Options (needs SirNukes Mod Support APIs).

### Raider Invasions
Adds a map tab to launch raider invasions: pick a faction (Xenon, Kha'ak, Scale Plate Pact, Yaki), a target sector and a fleet size, and the force spawns, patrols and attacks everything hostile. Most invasions post a mission to clear the sector, rated difficulty 1–5, rewarding paint mods and (at higher difficulty) lottery prizes such as mod parts or seminars.

### Soundtrack Selector
Choose your music live, like switching radio stations, from a music-note icon on the map: per-sector music without combat tracks, base-game/DLC "stations", combat music, or silence, plus Now Playing with Previous/Next and a one-click return to game defaults. Nothing vanilla is replaced. After a game update that changes music files, run `generate_track_durations.ps1` in the mod folder to refresh track lengths. Can be used to replace combat music or mute it.

### Spawn Unused Ships
Test mod. Spawns three normally unavailable XL ships, owned by you, 5–10 km from your position: the Split **Python** battleship (an unused macro the game itself treats as non-existent), the Timelines **#dace** carrier variant and the Kha'ak **Obliterator**. Fires once per save, a few seconds after starting or loading a game. Use a throwaway save: the Python was never finished and may be invisible or unstable.

### Spymaster
Adds a Spymaster map tab listing your diplomacy agents. Raise an agent's negotiation or espionage skill to the next level, set your influence level, and make all diplomacy gift effects known at once.

### Standoff Attack
Adds an **Attack at Standoff** order (right-click a station with capital ships selected, or from the order queue). Capital ships attack a station from outside a standoff zone sized from their own weapon range, never entering it: they take positions on a circle around the station, follow zone-avoiding paths, face their target and hold still while firing, then advance or relocate as modules are destroyed. Fleets follow, and non-combat subordinates hold clear. Extensive options under Extension Options > Standoff Attack (needs SirNukes Mod Support APIs for the right-click entry and options).

### Vault Locator
Adds a **Vault Locator** map tab listing the data vaults. Vaults you have not opened yet are listed for every sector you have discovered, as "<sector> - Data Vault", sorted by name or by jumps from you over known gates (with an optional jump count). Opened vaults are listed by name: the Timeline entry a data vault unlocked, or the blueprint of an Erlking vault (Tides of Avarice). Select a vault and press **Plot course** to set guidance to it; the vault is also made known so it stays on the map. Vaults in unknown sectors are not listed. 

### Xenon Crisis Tracker
Adds a Xenon Crisis map tab showing invasion progress, past invasions and the likely target of the next invasion with probabilities. Buttons let you start the next invasion now or end the crisis with the next invasion.

## Installation

1. Find your X4 game folder, for example:
   - Steam: `C:\Program Files (x86)\Steam\steamapps\common\X4 Foundations\`
   - GOG: `C:\GOG Games\X4 Foundations\`
2. Open (or create) the `extensions` folder inside it.
3. Copy the mod folder(s) you want from `mods/` into `extensions/`, **keeping the folder name unchanged** (e.g. `extensions\tyran_spymaster\`). The result should be `extensions\tyran_spymaster\content.xml`.
4. Install any required dependencies listed in the table above:
   - **kuertee UI Extensions and HUD** — Steam Workshop or Nexus Mods.
   - **SirNukes Mod Support APIs** — Steam Workshop or Nexus Mods (optional for most mods, but needed for options menus).
5. Start the game and check **Settings > Extensions** that the mod is listed and enabled.

To install everything at once from a clone of this repository (PowerShell; adjust the game path):

```powershell
Copy-Item -Recurse -Force .\mods\* "C:\Program Files (x86)\Steam\steamapps\common\X4 Foundations\extensions\"
```

### Removing a mod
All mods except where noted are save-safe to remove (`save="0"`/`"false"` in `content.xml`): delete the folder from `extensions` or disable it in Settings > Extensions. See each mod's `readme.txt` for any notes (for example, Xenon Crisis Tracker and Astrid Order describe what happens to an in-progress crisis or delivery).

### Troubleshooting
Start the game with `-debug all -logfile debuglog.txt` and look in the debug log for lines prefixed with the mod's name (e.g. `Spymaster:`, `Map Hub:`) or Lua errors mentioning its files.
