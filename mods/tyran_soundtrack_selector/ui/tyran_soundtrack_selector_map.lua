-- Soundtrack Selector: map sidebar entry, panel and playlist logic (requires kuertee UI Extensions).
-- The playlists live here; md/tyran_soundtrack_selector.xml plays the tracks this file chooses.
-- Track lengths come from ui/tyran_ss_durations.lua (made by generate_track_durations.ps1).

local ffi = require("ffi")
local C = ffi.C
pcall(ffi.cdef, [[ typedef uint64_t UniverseID; ]])
pcall(ffi.cdef, [[ UniverseID GetPlayerID(void); ]])
pcall(ffi.cdef, [[ bool HasExtension(const char* extensionid, bool personal); ]])
pcall(ffi.cdef, [[ bool IsExtensionEnabled(const char* extensionid, bool personal); ]])
pcall(ffi.cdef, [[ bool IsIconValid(const char* iconid); ]])

local MODE = "tyran_soundtrack_selector"
local SCREEN = "TyranSoundtrackSelector"
local ICON = "tyran_ss_icon"
local FALLBACK_ICON = "mapst_information"
local SECTOR = "sector"
local FALLBACK_PLAYLIST = "music_cluster_complete"
local END_EARLY = 1.0 -- seconds: switch just before the end, so a track never restarts from the top

-- Generated from the game's sound_library.xml and mapdefaults.xml (base game and DLCs).
-- Track: { p = sample path (lower case), s = sound id, n = display name, d = required DLC }
local TRACKS = {
	{ p = "music\\cluster\\p1_amb_02", s = "music_tyran_ss_t001", n = "X4 Ambient 02" },
	{ p = "music\\cluster\\p1_amb_03", s = "music_tyran_ss_t002", n = "X4 Ambient 03" },
	{ p = "music\\menu\\p1_amb_06", s = "music_tyran_ss_t003", n = "X4 Ambient 06" },
	{ p = "music\\cluster\\p1_amb_07", s = "music_tyran_ss_t004", n = "X4 Ambient 07" },
	{ p = "music\\cluster\\01. alexei zakharov - beyond the gates", s = "music_tyran_ss_t005", n = "Beyond the Gates" },
	{ p = "music\\cluster\\06. alexei zakharov - oblivion's siren call", s = "music_tyran_ss_t006", n = "Oblivion's Siren Call" },
	{ p = "music\\legacy\\alexei zakharov - hol_02", s = "music_tyran_ss_t007", n = "HOL_02" },
	{ p = "music\\legacy\\alexei zakharov - hol_06", s = "music_tyran_ss_t008", n = "HOL_06" },
	{ p = "music\\legacy\\alexei zakharov - rebirth - ambience 4", s = "music_tyran_ss_t009", n = "Rebirth - Ambience 4" },
	{ p = "music\\legacy\\alexei zakharov - rebirth - ambience 5", s = "music_tyran_ss_t010", n = "Rebirth - Ambience 5" },
	{ p = "music\\legacy\\alexei zakharov - rebirth - ambience 6", s = "music_tyran_ss_t011", n = "Rebirth - Ambience 6" },
	{ p = "music\\legacy\\alexei zakharov - rebirth - neutral 4", s = "music_tyran_ss_t012", n = "Rebirth - Neutral 4" },
	{ p = "music\\legacy\\alexei zakharov - rebirth - neutral 6", s = "music_tyran_ss_t013", n = "Rebirth - Neutral 6" },
	{ p = "music\\legacy\\alexei zakharov - rebirth - neutral 8", s = "music_tyran_ss_t014", n = "Rebirth - Neutral 8" },
	{ p = "music\\legacy\\alexei zakharov - rebirth - neutral 9", s = "music_tyran_ss_t015", n = "Rebirth - Neutral 9" },
	{ p = "music\\legacy\\alexei zakharov - rebirth - neutral 12", s = "music_tyran_ss_t016", n = "Rebirth - Neutral 12" },
	{ p = "music\\legacy\\alexei zakharov - reunion - tranquil light", s = "music_tyran_ss_t017", n = "Reunion - Tranquil Light" },
	{ p = "music\\legacy\\alexei zakharov - reunion - yet to be discovered", s = "music_tyran_ss_t018", n = "Reunion - Yet to be Discovered" },
	{ p = "music\\legacy\\alexei zakharov - teladi_outpost_02", s = "music_tyran_ss_t019", n = "teladi_outpost_02" },
	{ p = "music\\legacy\\alexei zakharov - teladi_outpost_03", s = "music_tyran_ss_t020", n = "teladi_outpost_03" },
	{ p = "music\\cluster\\p1_amb_04", s = "music_tyran_ss_t021", n = "X4 Ambient 04" },
	{ p = "music\\legacy\\alexei zakharov - hol_04", s = "music_tyran_ss_t022", n = "HOL_04" },
	{ p = "music\\legacy\\alexei zakharov - hol_08", s = "music_tyran_ss_t023", n = "HOL_08" },
	{ p = "music\\legacy\\alexei zakharov - rebirth - ambience 1", s = "music_tyran_ss_t024", n = "Rebirth - Ambience 1" },
	{ p = "music\\legacy\\alexei zakharov - rebirth - neutral 2", s = "music_tyran_ss_t025", n = "Rebirth - Neutral 2" },
	{ p = "music\\legacy\\alexei zakharov - rebirth - neutral 5", s = "music_tyran_ss_t026", n = "Rebirth - Neutral 5" },
	{ p = "music\\legacy\\alexei zakharov - rebirth - neutral 11", s = "music_tyran_ss_t027", n = "Rebirth - Neutral 11" },
	{ p = "music\\legacy\\alexei zakharov - rebirth - neutral 15", s = "music_tyran_ss_t028", n = "Rebirth - Neutral 15" },
	{ p = "music\\cluster\\p1_amb_01", s = "music_tyran_ss_t029", n = "X4 Ambient 01" },
	{ p = "music\\legacy\\alexei zakharov - hol_05", s = "music_tyran_ss_t030", n = "HOL_05" },
	{ p = "music\\legacy\\alexei zakharov - hol_07", s = "music_tyran_ss_t031", n = "HOL_07" },
	{ p = "music\\legacy\\alexei zakharov - rebirth - ambience 2", s = "music_tyran_ss_t032", n = "Rebirth - Ambience 2" },
	{ p = "music\\legacy\\alexei zakharov - rebirth - neutral 1", s = "music_tyran_ss_t033", n = "Rebirth - Neutral 1" },
	{ p = "music\\legacy\\alexei zakharov - rebirth - neutral 10", s = "music_tyran_ss_t034", n = "Rebirth - Neutral 10" },
	{ p = "music\\legacy\\alexei zakharov - rebirth - neutral 13", s = "music_tyran_ss_t035", n = "Rebirth - Neutral 13" },
	{ p = "music\\legacy\\alexei zakharov - rebirth - neutral 14", s = "music_tyran_ss_t036", n = "Rebirth - Neutral 14" },
	{ p = "music\\cluster\\p1_amb_05", s = "music_tyran_ss_t037", n = "X4 Ambient 05" },
	{ p = "music\\legacy\\alexei zakharov - hol_03", s = "music_tyran_ss_t038", n = "HOL_03" },
	{ p = "music\\legacy\\alexei zakharov - rebirth - neutral 3", s = "music_tyran_ss_t039", n = "Rebirth - Neutral 3" },
	{ p = "music\\legacy\\alexei zakharov - rebirth - neutral 7", s = "music_tyran_ss_t040", n = "Rebirth - Neutral 7" },
	{ p = "music\\legacy\\alexei zakharov - rebirth - neutral 16", s = "music_tyran_ss_t041", n = "Rebirth - Neutral 16" },
	{ p = "music\\legacy\\alexei zakharov - reunion - taming stars", s = "music_tyran_ss_t042", n = "Reunion - Taming Stars" },
	{ p = "music\\legacy\\alexei zakharov - the threat - orbital surfer", s = "music_tyran_ss_t043", n = "The Threat - Orbital Surfer" },
	{ p = "music\\cluster\\p1_amb_08", s = "music_tyran_ss_t044", n = "X4 Ambient 08" },
	{ p = "music\\cluster\\05. alexei zakharov - where the ravine leads", s = "music_tyran_ss_t045", n = "Where the Ravine Leads" },
	{ p = "music\\legacy\\alexei zakharov - hol_09", s = "music_tyran_ss_t046", n = "HOL_09" },
	{ p = "music\\legacy\\alexei zakharov - rebirth - ambience 3", s = "music_tyran_ss_t047", n = "Rebirth - Ambience 3" },
	{ p = "music\\legacy\\alexei zakharov - teladi_outpost_04", s = "music_tyran_ss_t048", n = "teladi_outpost_04" },
	{ p = "music\\legacy\\alexei zakharov - teladi_outpost_05", s = "music_tyran_ss_t049", n = "teladi_outpost_05" },
	{ p = "music\\cluster\\10. alexei zakharov - an era of perfect stillness", s = "music_tyran_ss_t050", n = "An Era of Perfect Stillness" },
	{ p = "music\\cluster\\13. alexei zakharov - on frontier's blazing edge", s = "music_tyran_ss_t051", n = "On Frontier's Blazing Edge" },
	{ p = "music\\cluster\\14. alexei zakharov - turquoise sea", s = "music_tyran_ss_t052", n = "Turquoise Sea" },
	{ p = "music\\legacy\\alexei zakharov - reunion - drums of the goner", s = "music_tyran_ss_t053", n = "Reunion - Drums Of The Goner" },
	{ p = "music\\cluster\\04. alexei zakharov - veils of wisdom", s = "music_tyran_ss_t054", n = "Veils of Wisdom" },
	{ p = "music\\cluster\\06. alexei zakharov - right of passage", s = "music_tyran_ss_t055", n = "Right of Passage" },
	{ p = "music\\cluster\\07. alexei galygin - planetesimals", s = "music_tyran_ss_t056", n = "Planetesimals" },
	{ p = "music\\cluster\\08. alexei zakharov - guise of honesty", s = "music_tyran_ss_t057", n = "Guise of Honesty" },
	{ p = "music\\cluster\\09. alexei zakharov - peril and promise", s = "music_tyran_ss_t058", n = "Peril and Promise" },
	{ p = "music\\cluster\\05. alexei zakharov - a glimpse of forever", s = "music_tyran_ss_t059", n = "A Glimpse of Forever" },
	{ p = "extensions\\ego_dlc_boron\\music\\cluster\\02. alexei zakharov - ghost of the ocean", s = "music_tyran_ss_t060", n = "Ghost of the Ocean", d = "ego_dlc_boron" },
	{ p = "extensions\\ego_dlc_boron\\music\\cluster\\04. alexei zakharov - bells of fate", s = "music_tyran_ss_t061", n = "Bells of Fate", d = "ego_dlc_boron" },
	{ p = "extensions\\ego_dlc_boron\\music\\cluster\\11. alexei zakharov - fading hope", s = "music_tyran_ss_t062", n = "Fading Hope", d = "ego_dlc_boron" },
	{ p = "extensions\\ego_dlc_boron\\music\\cluster\\13. alexei zakharov - songs of the past", s = "music_tyran_ss_t063", n = "Songs of the Past", d = "ego_dlc_boron" },
	{ p = "extensions\\ego_dlc_boron\\music\\cluster\\14. alexei zakharov - azimuth golden azure", s = "music_tyran_ss_t064", n = "Azimuth Golden Azure", d = "ego_dlc_boron" },
	{ p = "extensions\\ego_dlc_boron\\music\\cluster\\15. alexei zakharov - yearning of cobalt blue (epilogue)", s = "music_tyran_ss_t065", n = "Yearning of Cobalt Blue (Epilogue)", d = "ego_dlc_boron" },
	{ p = "extensions\\ego_dlc_boron\\music\\cluster\\01. alexei zakharov - lullaby of the lilac star", s = "music_tyran_ss_t066", n = "Lullaby of the Lilac Star", d = "ego_dlc_boron" },
	{ p = "extensions\\ego_dlc_boron\\music\\cluster\\03. alexei zakharov - shimmering waves", s = "music_tyran_ss_t067", n = "Shimmering Waves", d = "ego_dlc_boron" },
	{ p = "extensions\\ego_dlc_boron\\music\\cluster\\05. alexei zakharov - desolation of the deep", s = "music_tyran_ss_t068", n = "Desolation of the Deep", d = "ego_dlc_boron" },
	{ p = "extensions\\ego_dlc_boron\\music\\cluster\\06. alexei zakharov - provinces adrift", s = "music_tyran_ss_t069", n = "Provinces Adrift", d = "ego_dlc_boron" },
	{ p = "extensions\\ego_dlc_boron\\music\\cluster\\07. alexei zakharov - nostalgia", s = "music_tyran_ss_t070", n = "Nostalgia", d = "ego_dlc_boron" },
	{ p = "extensions\\ego_dlc_boron\\music\\cluster\\12. alexei zakharov - call of obscurity", s = "music_tyran_ss_t071", n = "Call of Obscurity", d = "ego_dlc_boron" },
	{ p = "extensions\\ego_dlc_boron\\music\\cluster\\08. alexei zakharov - saudade", s = "music_tyran_ss_t072", n = "Saudade", d = "ego_dlc_boron" },
	{ p = "extensions\\ego_dlc_boron\\music\\cluster\\10. alexei zakharov - return to kingdom end", s = "music_tyran_ss_t073", n = "Return to Kingdom End", d = "ego_dlc_boron" },
	{ p = "extensions\\ego_dlc_boron\\music\\cluster\\16. alexei zakharov - ode of the black river", s = "music_tyran_ss_t074", n = "Ode of the Black River", d = "ego_dlc_boron" },
	{ p = "extensions\\ego_dlc_split\\music\\cluster\\04. alexei zakharov - guided by unseen hands", s = "music_tyran_ss_t075", n = "Guided By Unseen Hands", d = "ego_dlc_split" },
	{ p = "extensions\\ego_dlc_split\\music\\cluster\\09. alexei zakharov - assembled for eternity", s = "music_tyran_ss_t076", n = "Assembled for Eternity", d = "ego_dlc_split" },
	{ p = "extensions\\ego_dlc_split\\music\\cluster\\15. alexei zakharov - last farewell", s = "music_tyran_ss_t077", n = "Last Farewell", d = "ego_dlc_split" },
	{ p = "extensions\\ego_dlc_split\\music\\cluster\\08. alexei zakharov - dominion of providence", s = "music_tyran_ss_t078", n = "Dominion of Providence", d = "ego_dlc_split" },
	{ p = "extensions\\ego_dlc_split\\music\\cluster\\11. alexei zakharov - the stars bleed crimson", s = "music_tyran_ss_t079", n = "The Stars Bleed Crimson", d = "ego_dlc_split" },
	{ p = "extensions\\ego_dlc_split\\music\\cluster\\12. alexei zakharov - echoes of grandeur", s = "music_tyran_ss_t080", n = "Echoes of Grandeur", d = "ego_dlc_split" },
	{ p = "extensions\\ego_dlc_split\\music\\cluster\\02. alexei zakharov - federation lost", s = "music_tyran_ss_t081", n = "Federation Lost", d = "ego_dlc_split" },
	{ p = "extensions\\ego_dlc_split\\music\\cluster\\07. alexei zakharov - rhy's defiance", s = "music_tyran_ss_t082", n = "Rhy's Defiance", d = "ego_dlc_split" },
	{ p = "extensions\\ego_dlc_split\\music\\cluster\\03. alexei zakharov - heart of acrimony", s = "music_tyran_ss_t083", n = "Heart of Acrimony", d = "ego_dlc_split" },
	{ p = "extensions\\ego_dlc_pirate\\music\\cluster\\alexei zakharov - blind course", s = "music_tyran_ss_t084", n = "Blind Course", d = "ego_dlc_pirate" },
	{ p = "extensions\\ego_dlc_pirate\\music\\cluster\\alexei zakharov - guiding star", s = "music_tyran_ss_t085", n = "Guiding Star", d = "ego_dlc_pirate" },
	{ p = "extensions\\ego_dlc_pirate\\music\\cluster\\alexei zakharov - scoundrel blood", s = "music_tyran_ss_t086", n = "Scoundrel Blood", d = "ego_dlc_pirate" },
	{ p = "extensions\\ego_dlc_pirate\\music\\cluster\\alexei zakharov - last harbour", s = "music_tyran_ss_t087", n = "Last Harbour", d = "ego_dlc_pirate" },
	{ p = "extensions\\ego_dlc_pirate\\music\\cluster\\alexei zakharov - nameless drifter", s = "music_tyran_ss_t088", n = "Nameless Drifter", d = "ego_dlc_pirate" },
	{ p = "extensions\\ego_dlc_pirate\\music\\cluster\\alexei zakharov - stigma bound", s = "music_tyran_ss_t089", n = "Stigma Bound", d = "ego_dlc_pirate" },
	{ p = "extensions\\ego_dlc_pirate\\music\\cluster\\alexei zakharov - lost and long forgotten", s = "music_tyran_ss_t090", n = "Lost and Long Forgotten", d = "ego_dlc_pirate" },
	{ p = "extensions\\ego_dlc_terran\\music\\1. alexei zakharov - cradle of humanity", s = "music_tyran_ss_t091", n = "Cradle of Humanity", d = "ego_dlc_terran" },
	{ p = "extensions\\ego_dlc_terran\\music\\13. alexei zakharov - distant dawn", s = "music_tyran_ss_t092", n = "Distant Dawn", d = "ego_dlc_terran" },
	{ p = "extensions\\ego_dlc_terran\\music\\14. alexei zakharov - insomnia", s = "music_tyran_ss_t093", n = "Insomnia", d = "ego_dlc_terran" },
	{ p = "extensions\\ego_dlc_terran\\music\\3. alexei zakharov - the traverse", s = "music_tyran_ss_t094", n = "The Traverse", d = "ego_dlc_terran" },
	{ p = "extensions\\ego_dlc_terran\\music\\6. alexei zakharov - savage soul", s = "music_tyran_ss_t095", n = "Savage Soul", d = "ego_dlc_terran" },
	{ p = "extensions\\ego_dlc_terran\\music\\7. alexei zakharov - citadel rim", s = "music_tyran_ss_t096", n = "Citadel Rim", d = "ego_dlc_terran" },
	{ p = "extensions\\ego_dlc_terran\\music\\8. alexei zakharov - rise of the protectorate", s = "music_tyran_ss_t097", n = "Rise of the Protectorate", d = "ego_dlc_terran" },
	{ p = "extensions\\ego_dlc_terran\\music\\5. alexei zakharov - pulse and flow", s = "music_tyran_ss_t098", n = "Pulse and Flow", d = "ego_dlc_terran" },
	{ p = "extensions\\ego_dlc_terran\\music\\9. alexei zakharov - forsaking the void", s = "music_tyran_ss_t099", n = "Forsaking the Void", d = "ego_dlc_terran" },
	{ p = "extensions\\ego_dlc_terran\\music\\4. alexei zakharov - homesick", s = "music_tyran_ss_t100", n = "Homesick", d = "ego_dlc_terran" },
	{ p = "extensions\\ego_dlc_terran\\music\\10. alexei zakharov - shining currents", s = "music_tyran_ss_t101", n = "Shining Currents", d = "ego_dlc_terran" },
	{ p = "extensions\\ego_dlc_terran\\music\\12. alexei zakharov - open your eyes", s = "music_tyran_ss_t102", n = "Open Your Eyes", d = "ego_dlc_terran" },
	{ p = "extensions\\ego_dlc_terran\\music\\2. alexei zakharov - wings of the wind", s = "music_tyran_ss_t103", n = "Wings of the Wind", d = "ego_dlc_terran" },
	{ p = "extensions\\ego_dlc_terran\\music\\11. alexei zakharov - machine heart", s = "music_tyran_ss_t104", n = "Machine Heart", d = "ego_dlc_terran" },
	{ p = "extensions\\ego_dlc_timelines\\music\\x4_timelines_ost_01_stardust_requiem", s = "music_tyran_ss_t105", n = "Stardust Requiem", d = "ego_dlc_timelines" },
	{ p = "extensions\\ego_dlc_timelines\\music\\x4_timelines_ost_02_redemption", s = "music_tyran_ss_t106", n = "Redemption", d = "ego_dlc_timelines" },
	{ p = "extensions\\ego_dlc_timelines\\music\\x4_timelines_ost_04_mission_control", s = "music_tyran_ss_t107", n = "Mission Control", d = "ego_dlc_timelines" },
	{ p = "extensions\\ego_dlc_timelines\\music\\x4_timelines_ost_05_circular_triangle", s = "music_tyran_ss_t108", n = "Circular Triangle", d = "ego_dlc_timelines" },
	{ p = "extensions\\ego_dlc_timelines\\music\\x4_timelines_ost_03_duel_of_immortals", s = "music_tyran_ss_t109", n = "Duel Of Immortals", d = "ego_dlc_timelines" },
	{ p = "extensions\\ego_dlc_timelines\\music\\x4_timelines_ost_07_ashes", s = "music_tyran_ss_t110", n = "Ashes", d = "ego_dlc_timelines" },
	{ p = "extensions\\ego_dlc_timelines\\music\\x4_timelines_ost_10_gamma_epsilon", s = "music_tyran_ss_t111", n = "Gamma Epsilon", d = "ego_dlc_timelines" },
	{ p = "extensions\\ego_dlc_mini_01\\music\\01. alexei zakharov - communion and purpose", s = "music_tyran_ss_t112", n = "Communion and Purpose", d = "ego_dlc_mini_01" },
	{ p = "extensions\\ego_dlc_mini_02\\music\\03. alexei zakharov - scarlet unforgettable", s = "music_tyran_ss_t113", n = "Scarlet Unforgettable", d = "ego_dlc_mini_02" },
	{ p = "extensions\\ego_dlc_mini_02\\music\\06. alexei zakharov - gravitas of stars", s = "music_tyran_ss_t114", n = "Gravitas of Stars", d = "ego_dlc_mini_02" },
	{ p = "music\\fight\\alexei zakharov - i am evil, i am vice (suspense)", s = "music_tyran_ss_t115", n = "I am Evil, I am Vice (Suspense)" },
	{ p = "music\\fight\\alexei zakharov - inertia (suspense)", s = "music_tyran_ss_t116", n = "Inertia (Suspense)" },
	{ p = "music\\fight\\alexei zakharov - lost children of endless space (suspense)", s = "music_tyran_ss_t117", n = "Lost Children of Endless Space (Suspense)" },
	{ p = "music\\fight\\alexei zakharov - propulsion exhaust (suspense)", s = "music_tyran_ss_t118", n = "Propulsion Exhaust (Suspense)" },
	{ p = "music\\fight\\alexei zakharov - i am evil, i am vice", s = "music_tyran_ss_t119", n = "I am Evil, I am Vice" },
	{ p = "music\\fight\\alexei zakharov - inertia", s = "music_tyran_ss_t120", n = "Inertia" },
	{ p = "music\\fight\\alexei zakharov - lost children of endless space", s = "music_tyran_ss_t121", n = "Lost Children of Endless Space" },
	{ p = "music\\fight\\alexei zakharov - propulsion exhaust", s = "music_tyran_ss_t122", n = "Propulsion Exhaust" },
	{ p = "music\\fight\\alexei zakharov - spawn of desolation", s = "music_tyran_ss_t123", n = "Spawn of Desolation" },
	{ p = "music\\bigbattle\\fight_track_01", s = "music_tyran_ss_t124", n = "fight_track_01" },
	{ p = "music\\bigbattle\\fight_track_02", s = "music_tyran_ss_t125", n = "fight_track_02" },
	{ p = "music\\bigbattle\\fight_track_03", s = "music_tyran_ss_t126", n = "fight_track_03" },
	{ p = "music\\bigbattle\\fight_track_04", s = "music_tyran_ss_t127", n = "fight_track_04" },
	{ p = "music\\bigbattle\\fight_track_05", s = "music_tyran_ss_t128", n = "fight_track_05" },
	{ p = "music\\bigbattle\\fight_track_06", s = "music_tyran_ss_t129", n = "fight_track_06" },
	{ p = "extensions\\ego_dlc_mini_02\\music\\01. alexei zakharov - anthea's ring", s = "music_tyran_ss_t130", n = "Anthea's Ring", d = "ego_dlc_mini_02" },
	{ p = "extensions\\ego_dlc_mini_02\\music\\07. alexei galygin - chandrashekhar run", s = "music_tyran_ss_t131", n = "Chandrashekhar Run", d = "ego_dlc_mini_02" },
	{ p = "extensions\\ego_dlc_mini_02\\music\\09. alexei zakharov - rememberance", s = "music_tyran_ss_t132", n = "Rememberance", d = "ego_dlc_mini_02" },
	{ p = "extensions\\ego_dlc_mini_02\\music\\10. alexei zakharov - what once we had", s = "music_tyran_ss_t133", n = "What Once We Had", d = "ego_dlc_mini_02" },
	{ p = "extensions\\ego_dlc_mini_01\\music\\02. alexei zakharov - dreamless slumber ceases", s = "music_tyran_ss_t134", n = "Dreamless Slumber Ceases", d = "ego_dlc_mini_01" },
	{ p = "extensions\\ego_dlc_mini_01\\music\\03. alexei zakharov - planck time eternity", s = "music_tyran_ss_t135", n = "Planck Time Eternity", d = "ego_dlc_mini_01" },
	{ p = "extensions\\ego_dlc_mini_01\\music\\05. alexei zakharov - icy haze", s = "music_tyran_ss_t136", n = "Icy Haze", d = "ego_dlc_mini_01" },
	{ p = "extensions\\ego_dlc_timelines\\music\\x4_timelines_ost_09_streamlined_process", s = "music_tyran_ss_t137", n = "Streamlined Process", d = "ego_dlc_timelines" },
	{ p = "extensions\\ego_dlc_mini_02\\music\\08. alexei zakharov - kardashev awaits", s = "music_tyran_ss_t138", n = "Kardashev Awaits", d = "ego_dlc_mini_02" },
	{ p = "extensions\\ego_dlc_mini_02\\music\\02. alexei zakharov - the nine sievert goodbye", s = "music_tyran_ss_t139", n = "The Nine Sievert Goodbye", d = "ego_dlc_mini_02" },
	{ p = "extensions\\ego_dlc_mini_02\\music\\04. alexei zakharov - menace machine", s = "music_tyran_ss_t140", n = "Menace Machine", d = "ego_dlc_mini_02" },
}

-- Station track lists: { track index, weight }
local STATION_TRACKS = {
	["base"] = { {1,1}, {2,1}, {3,1}, {4,1}, {5,1}, {6,1}, {7,1}, {8,1}, {9,1}, {10,1}, {11,1}, {12,1}, {13,1}, {14,1}, {15,1}, {16,1}, {17,1}, {18,1}, {19,1}, {20,1}, {21,1}, {22,1}, {23,1}, {24,1}, {25,1}, {26,1}, {27,1}, {28,1}, {29,1}, {30,1}, {31,1}, {32,1}, {33,1}, {34,1}, {35,1}, {36,1}, {37,1}, {38,1}, {39,1}, {40,1}, {41,1}, {42,1}, {43,1}, {44,1}, {45,1}, {46,1}, {47,1}, {48,1}, {49,1}, {50,1}, {51,1}, {52,1}, {53,1}, {54,1}, {55,1}, {56,1}, {57,1}, {58,1}, {59,1} },
	["boron"] = { {60,1}, {61,1}, {62,1}, {63,1}, {64,1}, {65,1}, {66,1}, {67,1}, {68,1}, {69,1}, {70,1}, {71,1}, {72,1}, {73,1}, {74,1} },
	["split"] = { {75,1}, {76,1}, {77,1}, {78,1}, {79,1}, {80,1}, {81,1}, {82,1}, {83,1} },
	["pirate"] = { {84,1}, {85,1}, {86,1}, {87,1}, {88,1}, {89,1}, {90,1} },
	["terran"] = { {91,1}, {92,1}, {93,1}, {94,1}, {95,1}, {96,1}, {97,1}, {98,1}, {99,1}, {100,1}, {101,1}, {102,1}, {103,1}, {104,1} },
	["timelines"] = { {105,1}, {106,1}, {107,1}, {108,1}, {109,1}, {110,1}, {111,1}, {137,1} },
	["mini_01"] = { {112,1}, {134,1}, {135,1}, {136,1} },
	["mini_02"] = { {113,1}, {114,1}, {130,1}, {131,1}, {132,1}, {133,1}, {138,1}, {139,1}, {140,1} },
	["combat"] = { {115,1}, {116,1}, {117,1}, {118,1}, {119,1}, {120,1}, {121,1}, {122,1}, {123,1}, {124,1}, {125,1}, {126,1}, {127,1}, {128,1}, {129,1} },
}

-- Vanilla sector playlists, as the DLCs patch them: { track index, vanilla weight }
-- rm = removed when that DLC is enabled; wd/w2 = weight becomes w2 when that DLC is enabled.
local PLAYLISTS = {
	["music_cluster_adventures_promise"] = { {58,1} },
	["music_cluster_antigone_memorial"] = { {50,1} },
	["music_cluster_circle_of_deceit"] = { {57,1} },
	["music_cluster_complete"] = { {29,1}, {1,1}, {2,1}, {21,1}, {37,1}, {3,1}, {4,1}, {44,1} },
	["music_cluster_frontier_edge"] = { {51,1} },
	["music_cluster_getsu_fune"] = { {53,1} },
	["music_cluster_ore_belt"] = { {56,1} },
	["music_cluster_sanctum_verge"] = { {55,1} },
	["music_cluster_tempting_fumes"] = { {54,1} },
	["music_cluster_turquoise_sea"] = { {52,1} },
	["music_cluster_void_of_opportunity"] = { {59,1} },
	["music_dlc_boron_soundtrack_border"] = { {60,10}, {61,7}, {62,10}, {63,10}, {64,7}, {65,10} },
	["music_dlc_boron_soundtrack_inner_bubble"] = { {66,7}, {67,7}, {61,7}, {72,7}, {64,7}, {74,5} },
	["music_dlc_boron_soundtrack_kingdom_end"] = { {70,7}, {72,7}, {73,10} },
	["music_dlc_boron_soundtrack_outer_bubble"] = { {66,7}, {67,7}, {68,10}, {69,10}, {70,7}, {71,10} },
	["music_dlc_mini_01_cluster_third_redemption"] = { {112,1} },
	["music_dlc_mini_02_cluster_scarlet_star"] = { {113,5}, {114,5} },
	["music_dlc_pirate_soundtrack_avarice"] = { {84,10}, {85,10}, {86,10} },
	["music_dlc_pirate_soundtrack_leap_of_faith"] = { {90,10} },
	["music_dlc_pirate_soundtrack_windfall"] = { {87,10}, {88,10}, {89,10} },
	["music_dlc_split_cluster_heart_of_acrimony"] = { {83,10}, {80,3} },
	["music_dlc_split_soundtrack_argon"] = { {81,10}, {76,3}, {21,3} },
	["music_dlc_split_soundtrack_loyal_families"] = { {75,1}, {79,1}, {51,1} },
	["music_dlc_split_soundtrack_paranid"] = { {82,1}, {79,1}, {2,1} },
	["music_dlc_split_soundtrack_patriarchy"] = { {78,10}, {79,3}, {80,3} },
	["music_dlc_split_soundtrack_periphery"] = { {5,10}, {75,10}, {6,10}, {76,10}, {77,7}, {1,3}, {2,3}, {3,3}, {4,3} },
	["music_dlc_split_soundtrack_ravine"] = { {75,1}, {45,1}, {6,1} },
	["music_dlc_split_soundtrack_xenon"] = { {45,10}, {82,10}, {2,6} },
	["music_dlc_terran_soundtrack_brennans_triumph"] = { {103,25}, {100,10}, {101,10}, {102,10}, {92,1}, {93,1} },
	["music_dlc_terran_soundtrack_earth"] = { {91,10}, {92,1}, {93,1} },
	["music_dlc_terran_soundtrack_jupiter_saturn"] = { {94,20}, {98,10}, {95,10}, {96,10}, {99,10}, {92,1}, {93,1} },
	["music_dlc_terran_soundtrack_mars"] = { {94,10}, {95,5}, {96,10}, {97,25}, {92,1}, {93,1} },
	["music_dlc_terran_soundtrack_oort_cloud"] = { {92,10}, {93,10} },
	["music_dlc_terran_soundtrack_pioneers"] = { {103,5}, {100,10}, {101,10}, {102,10}, {92,1}, {93,1} },
	["music_dlc_terran_soundtrack_terran_core"] = { {94,10}, {95,5}, {96,10}, {97,10}, {92,1}, {93,1} },
	["music_dlc_terran_soundtrack_terran_periphery"] = { {94,10}, {98,10}, {96,10}, {99,10}, {92,1}, {93,1} },
	["music_dlc_terran_soundtrack_terran_pioneers"] = { {94,5}, {98,5}, {96,5}, {99,5}, {100,5}, {101,5}, {102,5}, {92,1}, {93,1} },
	["music_dlc_terran_soundtrack_yaki"] = { {95,10}, {104,10}, {92,1}, {93,1} },
	["music_dlc_timelines_cluster_hatikvahs_faith"] = { {105,1} },
	["music_dlc_timelines_cluster_mitsuno"] = { {106,1}, {107,1}, {108,1} },
	["music_dlc_timelines_cluster_nopileos_memorial"] = { {109,1} },
	["music_dlc_timelines_cluster_presidents_end"] = { {110,1} },
	["music_soundtrack_argon"] = { {21,8, wd = "ego_dlc_mini_02", w2 = 5}, {4,4, rm = "ego_dlc_mini_02"}, {22,1}, {23,1}, {24,1}, {25,1}, {26,1}, {27,1}, {28,1}, {130,5}, {131,5}, {132,5}, {133,5} },
	["music_soundtrack_paranid"] = { {29,5}, {1,2, rm = "ego_dlc_mini_01"}, {2,2, rm = "ego_dlc_mini_01"}, {30,1}, {31,1}, {32,1}, {33,1}, {34,1}, {35,1}, {36,1}, {134,5}, {135,5}, {136,5} },
	["music_soundtrack_periphery"] = { {1,5}, {2,5}, {3,5}, {4,5}, {5,5}, {6,5}, {7,1}, {8,1}, {9,1}, {10,1}, {11,1}, {12,1}, {13,1}, {14,1}, {15,1}, {16,1}, {17,1}, {18,1}, {19,1}, {20,1}, {75,5}, {76,5}, {77,5}, {137,5}, {138,5} },
	["music_soundtrack_teladi"] = { {37,8}, {2,2}, {5,2}, {38,1}, {39,1}, {40,1}, {41,1}, {42,1}, {43,1} },
	["music_soundtrack_timelines_mars"] = { {111,1} },
	["music_soundtrack_timelines_omicron_lyrae"] = { {109,1} },
	["music_soundtrack_timelines_presidents_end"] = { {2,2}, {3,2}, {44,1}, {45,2}, {46,1}, {47,1}, {48,1}, {49,1} },
	["music_soundtrack_xenon"] = { {2,2}, {3,2}, {44,1}, {45,2}, {46,1}, {47,1}, {48,1}, {49,1}, {82,2}, {111,2}, {139,2}, {140,2} },
}

-- Sector or cluster macro (lower case) -> vanilla playlist. A sector entry wins over its cluster.
local SECTOR_PLAYLIST = {
	["cluster_01_macro"] = "music_soundtrack_teladi",
	["cluster_02_macro"] = "music_soundtrack_teladi",
	["cluster_06_macro"] = "music_soundtrack_argon",
	["cluster_08_macro"] = "music_soundtrack_argon",
	["cluster_09_macro"] = "music_soundtrack_teladi",
	["cluster_100_sector001_macro"] = "music_dlc_terran_soundtrack_terran_periphery",
	["cluster_101_sector001_macro"] = "music_dlc_terran_soundtrack_mars",
	["cluster_102_sector001_macro"] = "music_dlc_terran_soundtrack_terran_core",
	["cluster_104_sector001_macro"] = "music_dlc_terran_soundtrack_earth",
	["cluster_104_sector002_macro"] = "music_dlc_terran_soundtrack_terran_core",
	["cluster_106_sector001_macro"] = "music_dlc_terran_soundtrack_terran_core",
	["cluster_107_sector001_macro"] = "music_dlc_terran_soundtrack_jupiter_saturn",
	["cluster_108_sector001_macro"] = "music_dlc_terran_soundtrack_jupiter_saturn",
	["cluster_108_sector002_macro"] = "music_dlc_terran_soundtrack_terran_periphery",
	["cluster_108_sector003_macro"] = "music_dlc_terran_soundtrack_jupiter_saturn",
	["cluster_109_sector001_macro"] = "music_dlc_terran_soundtrack_terran_pioneers",
	["cluster_10_macro"] = "music_soundtrack_paranid",
	["cluster_110_sector001_macro"] = "music_dlc_terran_soundtrack_terran_pioneers",
	["cluster_111_sector001_macro"] = "music_dlc_terran_soundtrack_terran_periphery",
	["cluster_112_macro"] = "music_dlc_terran_soundtrack_yaki",
	["cluster_113_sector001_macro"] = "music_dlc_terran_soundtrack_pioneers",
	["cluster_114_sector001_macro"] = "music_dlc_terran_soundtrack_pioneers",
	["cluster_115_macro"] = "music_cluster_complete",
	["cluster_115_sector001_macro"] = "music_dlc_terran_soundtrack_brennans_triumph",
	["cluster_116_sector001_macro"] = "music_dlc_terran_soundtrack_oort_cloud",
	["cluster_11_macro"] = "music_soundtrack_paranid",
	["cluster_12_macro"] = "music_soundtrack_paranid",
	["cluster_14_macro"] = "music_soundtrack_argon",
	["cluster_15_macro"] = "music_soundtrack_teladi",
	["cluster_16_macro"] = "music_soundtrack_xenon",
	["cluster_17_macro"] = "music_soundtrack_xenon",
	["cluster_18_macro"] = "music_soundtrack_paranid",
	["cluster_21_macro"] = "music_soundtrack_xenon",
	["cluster_22_macro"] = "music_soundtrack_paranid",
	["cluster_23_macro"] = "music_soundtrack_paranid",
	["cluster_24_macro"] = "music_soundtrack_paranid",
	["cluster_25_macro"] = "music_soundtrack_xenon",
	["cluster_26_macro"] = "music_soundtrack_xenon",
	["cluster_28_macro"] = "music_cluster_antigone_memorial",
	["cluster_29_sector001_macro"] = "music_soundtrack_argon",
	["cluster_30_macro"] = "music_soundtrack_argon",
	["cluster_32_macro"] = "music_soundtrack_xenon",
	["cluster_33_macro"] = "music_soundtrack_xenon",
	["cluster_34_macro"] = "music_soundtrack_teladi",
	["cluster_35_macro"] = "music_soundtrack_paranid",
	["cluster_36_macro"] = "music_soundtrack_paranid",
	["cluster_37_macro"] = "music_soundtrack_paranid",
	["cluster_38_macro"] = "music_soundtrack_paranid",
	["cluster_400_macro"] = "music_dlc_split_soundtrack_periphery",
	["cluster_401_macro"] = "music_dlc_split_soundtrack_loyal_families",
	["cluster_402_macro"] = "music_dlc_split_soundtrack_loyal_families",
	["cluster_403_macro"] = "music_dlc_split_soundtrack_periphery",
	["cluster_404_macro"] = "music_dlc_split_soundtrack_patriarchy",
	["cluster_405_macro"] = "music_dlc_split_soundtrack_patriarchy",
	["cluster_406_macro"] = "music_dlc_split_soundtrack_patriarchy",
	["cluster_407_macro"] = "music_dlc_split_soundtrack_periphery",
	["cluster_408_macro"] = "music_dlc_split_soundtrack_periphery",
	["cluster_409_macro"] = "music_dlc_split_soundtrack_ravine",
	["cluster_410_macro"] = "music_dlc_split_soundtrack_ravine",
	["cluster_411_macro"] = "music_dlc_split_cluster_heart_of_acrimony",
	["cluster_412_macro"] = "music_dlc_split_soundtrack_ravine",
	["cluster_413_macro"] = "music_dlc_split_soundtrack_ravine",
	["cluster_414_macro"] = "music_dlc_split_soundtrack_xenon",
	["cluster_415_macro"] = "music_dlc_split_soundtrack_xenon",
	["cluster_416_macro"] = "music_dlc_split_soundtrack_argon",
	["cluster_417_macro"] = "music_dlc_split_soundtrack_argon",
	["cluster_418_macro"] = "music_dlc_split_soundtrack_loyal_families",
	["cluster_419_macro"] = "music_dlc_split_soundtrack_periphery",
	["cluster_420_macro"] = "music_dlc_split_soundtrack_periphery",
	["cluster_421_macro"] = "music_dlc_split_soundtrack_periphery",
	["cluster_422_macro"] = "music_dlc_split_soundtrack_periphery",
	["cluster_423_macro"] = "music_dlc_split_soundtrack_paranid",
	["cluster_424_macro"] = "music_dlc_split_soundtrack_paranid",
	["cluster_425_macro"] = "music_dlc_split_cluster_heart_of_acrimony",
	["cluster_47_macro"] = "music_soundtrack_paranid",
	["cluster_48_macro"] = "music_cluster_getsu_fune",
	["cluster_49_macro"] = "music_cluster_frontier_edge",
	["cluster_500_macro"] = "music_dlc_pirate_soundtrack_avarice",
	["cluster_501_macro"] = "music_dlc_pirate_soundtrack_windfall",
	["cluster_502_macro"] = "music_dlc_pirate_soundtrack_windfall",
	["cluster_503_macro"] = "music_dlc_pirate_soundtrack_windfall",
	["cluster_504_macro"] = "music_dlc_pirate_soundtrack_leap_of_faith",
	["cluster_50_macro"] = "music_cluster_turquoise_sea",
	["cluster_601_macro"] = "music_dlc_boron_soundtrack_border",
	["cluster_602_macro"] = "music_dlc_boron_soundtrack_outer_bubble",
	["cluster_603_macro"] = "music_dlc_boron_soundtrack_outer_bubble",
	["cluster_604_macro"] = "music_dlc_boron_soundtrack_outer_bubble",
	["cluster_605_macro"] = "music_dlc_boron_soundtrack_border",
	["cluster_606_macro"] = "music_dlc_boron_soundtrack_kingdom_end",
	["cluster_607_macro"] = "music_dlc_boron_soundtrack_inner_bubble",
	["cluster_608_macro"] = "music_dlc_boron_soundtrack_inner_bubble",
	["cluster_609_macro"] = "music_dlc_boron_soundtrack_inner_bubble",
	["cluster_701_macro"] = "music_dlc_timelines_cluster_mitsuno",
	["cluster_702_macro"] = "music_dlc_timelines_cluster_mitsuno",
	["cluster_703_macro"] = "music_dlc_timelines_cluster_mitsuno",
	["cluster_704_macro"] = "music_dlc_timelines_cluster_presidents_end",
	["cluster_705_macro"] = "music_dlc_timelines_cluster_nopileos_memorial",
	["cluster_706_macro"] = "music_dlc_timelines_cluster_hatikvahs_faith",
	["cluster_708_macro"] = "music_soundtrack_xenon",
	["cluster_709_macro"] = "music_soundtrack_paranid",
	["cluster_720_macro"] = "music_cluster_ore_belt",
	["cluster_721_macro"] = "music_cluster_adventures_promise",
	["cluster_722_macro"] = "music_cluster_sanctum_verge",
	["cluster_723_macro"] = "music_cluster_tempting_fumes",
	["cluster_724_macro"] = "music_cluster_circle_of_deceit",
	["cluster_725_macro"] = "music_cluster_void_of_opportunity",
	["cluster_730_macro"] = "music_dlc_mini_01_cluster_third_redemption",
	["cluster_740_macro"] = "music_dlc_mini_02_cluster_scarlet_star",
	["demo_cluster_13_macro"] = "music_dlc_split_soundtrack_periphery",
	["demo_cluster_13_sector001_macro"] = "music_cluster_complete",
	["demo_cluster_40_macro"] = "music_dlc_split_soundtrack_periphery",
	["demo_cluster_40_sector001_macro"] = "music_dlc_terran_soundtrack_mars",
	["demo_cluster_41_macro"] = "music_dlc_split_soundtrack_periphery",
	["demo_cluster_41_sector001_macro"] = "music_dlc_terran_soundtrack_terran_periphery",
	["timelines_map_assassinate_cluster_001_sector_001_macro"] = "music_soundtrack_paranid",
	["timelines_map_disable_capship_cluster_001_macro"] = "music_soundtrack_xenon",
	["timelines_map_dragonfyre_cluster_001_macro"] = "music_soundtrack_timelines_mars",
	["timelines_map_khaak_boss_battle_cluster_001_macro"] = "music_soundtrack_timelines_omicron_lyrae",
	["timelines_map_mining_1_cluster_001_macro"] = "music_cluster_getsu_fune",
	["timelines_map_mining_5_cluster_001_macro"] = "music_cluster_getsu_fune",
	["timelines_map_mining_7_cluster_001_macro"] = "music_cluster_getsu_fune",
	["timelines_map_presidents_end_cluster_006_macro"] = "music_soundtrack_timelines_presidents_end",
	["timelines_map_race_2_cluster_001_macro"] = "music_soundtrack_paranid",
	["timelines_map_scan_station_cluster_001_macro"] = "music_soundtrack_teladi",
	["timelines_map_seek_and_destroy_cluster_11_macro"] = "music_soundtrack_paranid",
	["timelines_map_seek_and_destroy_cluster_22_macro"] = "music_soundtrack_paranid",
	["timelines_map_tharkas_cascade_cluster_001_macro"] = "music_soundtrack_xenon",
	["timelines_map_trading_1_cluster_001_macro"] = "music_soundtrack_argon",
	["timelines_map_trading_2_cluster_001_macro"] = "music_soundtrack_teladi",
	["timelines_map_trading_3_cluster_001_macro"] = "music_soundtrack_paranid",
	["timelines_map_transport_refugees_cluster_001_macro"] = "music_soundtrack_xenon",
	["timelines_map_transport_refugees_engineer_galaxy_macro"] = "music_soundtrack_xenon",
	["timelines_map_weaken_fleet_cluster_001_macro"] = "music_soundtrack_paranid",
	["timelines_map_weaken_station_cluster_29_macro"] = "music_soundtrack_paranid",
	["xu_ep2_universe_macro"] = "music_soundtrack_periphery",
}

-- Targets shown in the panel. A station is offered only when its DLC is enabled.
local stations = {
	{ id = SECTOR,      name = "This sector's music" },
	{ id = "base",      name = "X4: Foundations (base game)" },
	{ id = "split",     name = "Split Vendetta",     dlc = "ego_dlc_split" },
	{ id = "terran",    name = "Cradle of Humanity", dlc = "ego_dlc_terran" },
	{ id = "pirate",    name = "Tides of Avarice",   dlc = "ego_dlc_pirate" },
	{ id = "boron",     name = "Kingdom End",        dlc = "ego_dlc_boron" },
	{ id = "timelines", name = "Timelines",          dlc = "ego_dlc_timelines" },
	{ id = "mini_01",   name = "Hyperion Pack",      dlc = "ego_dlc_mini_01" },
	{ id = "mini_02",   name = "Envoy Pack",         dlc = "ego_dlc_mini_02" },
	{ id = "combat",    name = "Combat music",       noskip = true },
	{ id = "silence",   name = "No music",           silent = true },
}

-- "No music": a looping silent sample, which pauses the game's music handling like any other station.
table.insert(TRACKS, { p = "sfx\\dummysilence", s = "music_tyran_ss_silence", n = "No music" })
STATION_TRACKS["silence"] = { { #TRACKS, 1 } }

local mapMenu
local panelVisible = false -- true only while the map is open on this panel
local pending              -- optimistic state shown until the MD confirms a change
local player = nil         -- current playlist: { target, key, order = {track indices}, pos, startedAt, duration }

-- Helpers ---------------------------------------------------------------------

local dlcCache = {}
local function isDLCEnabled(id)
	if not id then
		return true
	end
	if dlcCache[id] ~= nil then
		return dlcCache[id]
	end
	local enabled = false
	-- Installed and enabled, as vanilla checks it (IsExtensionEnabled alone may be true for a DLC that is not installed).
	local ok, result = pcall(function () return C.HasExtension(id, false) and C.IsExtensionEnabled(id, false) end)
	if ok then
		enabled = result and true or false
	else
		local okList, extensions = pcall(GetExtensionList)
		if okList and type(extensions) == "table" then
			for _, extension in ipairs(extensions) do
				if extension.id == id then
					enabled = extension.enabled and true or false
				end
			end
		end
	end
	dlcCache[id] = enabled
	return enabled
end

local function durations()
	return (type(TyranSS_Durations) == "table") and TyranSS_Durations or {}
end

local function hasDurations()
	return next(durations()) ~= nil
end

local function stationById(id)
	for _, station in ipairs(stations) do
		if station.id == id then
			return station
		end
	end
end

local function availableStations(forSkip)
	local list = {}
	for _, station in ipairs(stations) do
		if isDLCEnabled(station.dlc) and not (forSkip and station.noskip) then
			table.insert(list, station)
		end
	end
	return list
end

local function now()
	return GetCurRealTime()
end

local function formatTime(seconds)
	if not seconds then
		return nil
	end
	seconds = math.floor(seconds + 0.5)
	return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

-- "music_dlc_split_soundtrack_patriarchy" -> "Split Patriarchy"
local function prettyPlaylist(key)
	if not key then
		return ""
	end
	local s = string.gsub(key, "^music_", "")
	s = string.gsub(s, "dlc_", "")
	s = string.gsub(s, "soundtrack_", "")
	s = string.gsub(s, "cluster_", "")
	s = string.gsub(s, "_", " ")
	s = string.gsub(s, "(%a)([%w']*)", function (a, b) return string.upper(a) .. b end)
	return s
end

-- Map Hub (tyran_map_hub), if installed, shows this panel as one of its pages instead of an own icon
local PAGE_ID = "soundtrack_selector"
local page

local function hub()
	return (type(TyranMapHub) == "table") and TyranMapHub or nil
end

local function isShown()
	if not mapMenu then
		return false
	end
	local h = hub()
	if h then
		return panelVisible and h.isActive(PAGE_ID)
	end
	return panelVisible and mapMenu.infoTableMode == MODE
end

local function refresh()
	if isShown() and mapMenu.refreshInfoFrame then
		mapMenu.refreshInfoFrame()
	end
end

-- Playlists -------------------------------------------------------------------

-- Tracks of a list whose DLC is enabled, as { index, weight }.
local function usable(list)
	local result = {}
	for _, entry in ipairs(list or {}) do
		local track = TRACKS[entry[1]]
		if track and isDLCEnabled(track.d) and not (entry.rm and isDLCEnabled(entry.rm)) then
			local weight = entry[2]
			if entry.wd and isDLCEnabled(entry.wd) then
				weight = entry.w2
			end
			table.insert(result, { entry[1], weight })
		end
	end
	return result
end

-- Weighted shuffle: heavier tracks tend to come earlier. Avoids starting with `avoid`.
local function shuffled(list, avoid)
	local keyed = {}
	for _, entry in ipairs(list) do
		local weight = math.max(entry[2] or 1, 0.01)
		table.insert(keyed, { index = entry[1], key = math.random() ^ (1 / weight) })
	end
	table.sort(keyed, function (a, b) return a.key > b.key end)
	local order = {}
	for _, item in ipairs(keyed) do
		table.insert(order, item.index)
	end
	if avoid and #order > 1 and order[1] == avoid then
		order[1], order[2] = order[2], order[1]
	end
	return order
end

local function resolve(target, sectorMacro, clusterMacro)
	if target == SECTOR then
		local key = (sectorMacro and SECTOR_PLAYLIST[string.lower(sectorMacro)])
			or (clusterMacro and SECTOR_PLAYLIST[string.lower(clusterMacro)])
			or FALLBACK_PLAYLIST
		local list = usable(PLAYLISTS[key])
		if #list == 0 then
			key = FALLBACK_PLAYLIST
			list = usable(PLAYLISTS[key])
		end
		return key, list
	end
	return target, usable(STATION_TRACKS[target])
end

local function currentTrack()
	if player and player.order[player.pos] then
		return TRACKS[player.order[player.pos]]
	end
end

local function playCurrent()
	local track = currentTrack()
	if not track then
		return
	end
	player.startedAt = now()
	player.duration = durations()[track.p]
	AddUITriggeredEvent(SCREEN, "track", track.s)
	refresh()
end

local function startPlaylist(target, key, list)
	local last = currentTrack()
	local lastIndex = last and player.order[player.pos] or nil
	player = {
		target = target,
		key = key,
		list = list,
		order = shuffled(list, lastIndex),
		pos = 1,
	}
	if #player.order == 0 then
		player = nil
		DebugError("Soundtrack Selector: no playable tracks for " .. tostring(key))
		return
	end
	playCurrent()
end

local function nextTrack()
	if not player then
		return
	end
	if player.pos < #player.order then
		player.pos = player.pos + 1
	else
		player.order = shuffled(player.list, player.order[player.pos])
		player.pos = 1
	end
	playCurrent()
end

local function previousTrack()
	if not player then
		return
	end
	-- Like a music player: restart the track if it has been playing a while, else go back one.
	if player.pos > 1 and (now() - (player.startedAt or 0)) < 5 then
		player.pos = player.pos - 1
	end
	playCurrent()
end

-- MD events -------------------------------------------------------------------

local function onPick(_, param)
	local reason, target, sectorMacro, clusterMacro = string.match(tostring(param or ""), "^([^;]*);([^;]*);([^;]*);(.*)$")
	if not reason then
		return
	end
	if sectorMacro == "" then sectorMacro = nil end
	if clusterMacro == "" then clusterMacro = nil end

	if reason == "sector" then
		-- Only "this sector's music" follows sector changes; a fixed station keeps playing.
		if target ~= SECTOR then
			return
		end
		local key, list = resolve(target, sectorMacro, clusterMacro)
		if player and player.target == SECTOR and player.key == key then
			return -- same playlist in the new sector: keep the current track going
		end
		startPlaylist(target, key, list)
	else
		local key, list = resolve(target, sectorMacro, clusterMacro)
		startPlaylist(target, key, list)
	end
end

local function onTick()
	if player and player.duration and player.startedAt then
		if now() - player.startedAt >= player.duration - END_EARLY then
			nextTrack()
		end
	end
end

local function onStopped()
	player = nil
	refresh()
end

-- State from the MD -------------------------------------------------------------

local function readState()
	local state = { mode = "auto", target = "", sound = "", temp = 0, skip = SECTOR }
	local ok, bb = pcall(function ()
		return GetNPCBlackboard(ConvertStringTo64Bit(tostring(C.GetPlayerID())), "$tyran_ss_state")
	end)
	if ok and type(bb) == "table" then
		state.mode   = bb[1] or state.mode
		state.target = bb[2] or state.target
		state.sound  = bb[3] or state.sound
		state.temp   = tonumber(bb[4]) or 0
		state.skip   = bb[5] or state.skip
	end
	if pending then
		if now() - pending.time < 2 then
			for k, v in pairs(pending.state) do
				state[k] = v
			end
		else
			pending = nil
		end
	end
	return state
end

local function send(control, value, newState)
	if value ~= nil then
		AddUITriggeredEvent(SCREEN, control, value)
	else
		AddUITriggeredEvent(SCREEN, control)
	end
	pending = { time = now(), state = newState }
	refresh()
end

-- Sidebar entry ---------------------------------------------------------------

local function onCreateSideBar(config)
	local h = hub()
	if h then
		h.registerPage(page)
		return
	end
	for _, entry in ipairs(config.leftBar) do
		if entry.mode == MODE then
			return
		end
	end
	local icon = FALLBACK_ICON
	local ok, valid = pcall(function () return C.IsIconValid(ICON) end)
	if ok and valid then
		icon = ICON
	end
	table.insert(config.leftBar, { spacing = true })
	table.insert(config.leftBar, {
		name = "Soundtrack",
		icon = icon,
		mode = MODE,
		helpOverlayID = "tyran_ss_sidebar",
		helpOverlayText = "Soundtrack Selector",
	})
end

-- Panel -----------------------------------------------------------------------

local function addTitle(ftable, text)
	local row = ftable:addRow(false, Helper.headerRowProperties)
	row[1]:setColSpan(2):createText(text, Helper.headerRowCenteredProperties)
end

local function addText(ftable, text)
	local row = ftable:addRow(false, { bgColor = Color["row_background_blue"] })
	row[1]:setColSpan(2):createText(text, { wordwrap = true })
end

local function buttonProps(selected, active, mouseover)
	local props = { active = active, mouseOverText = mouseover or "" }
	if selected then
		props.bgColor = Color["row_background_selected"]
	end
	return props
end

local function addButton(ftable, text, selected, active, mouseover, onClick)
	local row = ftable:addRow(true, { bgColor = Color["row_background_blue"] })
	row[1]:setColSpan(2):createButton(buttonProps(selected, active, mouseover)):setText(text)
	row[1].handlers.onClick = onClick
end

local function describeTarget(state)
	local station = stationById(state.target)
	local name = station and station.name or state.target
	if state.target == SECTOR and player and player.target == SECTOR then
		name = name .. " (" .. prettyPlaylist(player.key) .. ")"
	end
	return name
end

-- Draws the panel into infoFrame. ctx.y / ctx.connectionRow / ctx.hub are set by Map Hub;
-- the own tab uses the defaults.
local function renderPage(_, infoFrame, ctx)
	ctx = ctx or {}
	panelVisible = true

	local config = mapMenu.uix_getConfig and mapMenu.uix_getConfig() or {}
	local state = readState()
	local active = state.mode == "station"
	local list = availableStations(false)
	local skipList = availableStations(true)
	local skipStation = stationById(state.skip) or skipList[1]

	infoFrame.properties.autoFrameHeightPadding = Helper.standardContainerOffset

	local ftable = infoFrame:addTable(2, { tabOrder = 1, y = ctx.y or 0 })
	if not ctx.hub and mapMenu.playerinfotable then
		mapMenu.playerinfotable:addConnection(1, 2, true)
	end
	ftable:addConnection(ctx.connectionRow or 2, 2)
	ftable:setDefaultCellProperties("text", { minRowHeight = config.mapRowHeight, fontsize = config.mapFontSize })
	ftable:setDefaultCellProperties("button", { height = config.mapRowHeight })
	ftable:setDefaultComplexCellProperties("button", "text", { fontsize = config.mapFontSize })

	addTitle(ftable, "Soundtrack")

	-- Now playing
	if active then
		local status = "Now: " .. describeTarget(state)
		if state.temp == 1 then
			status = status .. ", until you leave this sector"
		end
		addText(ftable, status)
		local track = currentTrack()
		local silent = (state.target == "silence")
		if track and not silent then
			local line = "Track " .. player.pos .. " of " .. #player.order .. ": " .. track.n
			local length = formatTime(player.duration)
			if length then
				line = line .. " (" .. length .. ")"
			end
			addText(ftable, line)
			if not player.duration then
				addText(ftable, ((ColorText and ColorText["text_warning"]) or "") .. "Length of this track unknown: it repeats until you press Next. Running generate_track_durations.ps1 in the mod folder updates the lengths.")
			end
		end
		if not silent then
			local row = ftable:addRow(true, { bgColor = Color["row_background_blue"] })
			row[1]:createButton(buttonProps(false, player ~= nil, "Previous track (or restart this one)")):setText("< Previous", { halign = "center" })
			row[1].handlers.onClick = function () previousTrack() end
			row[2]:createButton(buttonProps(false, player ~= nil and #player.order > 0, "Next track")):setText("Next >", { halign = "center" })
			row[2].handlers.onClick = function () nextTrack() end
		end
	else
		addText(ftable, "Now: game default music")
	end

	addButton(ftable, "Game default (vanilla music)", not active, active,
		"Hand music back to the game: sector music, combat music, story music.",
		function ()
			send("auto", nil, { mode = "auto", target = "", temp = 0 })
		end)

	-- Combat / skip
	addTitle(ftable, "Change Combat Music")
	addButton(ftable, "Switch to normal music", false, not active,
		"Replaces the current game music (for example, combat music) with the choice below (or silence). Returns to game music when you leave this sector.",
		function ()
			send("skip", nil, { mode = "station", target = skipStation.id, temp = 1 })
		end)
	addButton(ftable, "Normal music: " .. (skipStation and skipStation.name or "?"), false, #skipList > 1,
		"Click to choose what 'Switch to normal music' plays.",
		function ()
			local nextIndex = 1
			for i, station in ipairs(skipList) do
				if skipStation and station.id == skipStation.id then
					nextIndex = (i % #skipList) + 1
					break
				end
			end
			send("setskip", skipList[nextIndex].id, { skip = skipList[nextIndex].id })
		end)

	-- Stations
	addTitle(ftable, "Stations")
	for _, station in ipairs(list) do
		local selected = active and (state.temp == 0) and (state.target == station.id)
		local mouseover
		if station.id == SECTOR then
			mouseover = "Play each sector's own normal music, including during combat. Follows you from sector to sector."
		elseif station.id == "combat" then
			mouseover = "Play the game's combat tracks, whatever is happening."
		elseif station.id == "silence" then
			mouseover = "Stop all music, including combat music, until you choose something else."
		else
			mouseover = "Play only " .. station.name .. " music, including during combat, until you choose something else."
		end
		addButton(ftable, station.name, selected, true, mouseover,
			function ()
				send("play", station.id, { mode = "station", target = station.id, temp = 0 })
			end)
	end
end

local function onCreateInfoFrame(infoFrame)
	if mapMenu.infoTableMode ~= MODE then
		-- With Map Hub, the hub's page decides; renderPage sets panelVisible again when shown
		if not hub() then
			panelVisible = false
		end
		return
	end
	renderPage(mapMenu, infoFrame, { y = 0, connectionRow = 2 })
end

local function onMenuCleanup()
	panelVisible = false
end

page = {
	id = PAGE_ID,
	name = "Soundtrack",
	icon = ICON,
	fallbackIcon = FALLBACK_ICON,
	render = renderPage,
	onCleanup = onMenuCleanup,
}

-- Init ------------------------------------------------------------------------

local function init()
	RegisterEvent("tyran_ss.pick", onPick)
	RegisterEvent("tyran_ss.tick", onTick)
	RegisterEvent("tyran_ss.stopped", onStopped)

	mapMenu = Helper.getMenu("MapMenu")
	if not (mapMenu and mapMenu.registerCallback) then
		DebugError("Soundtrack Selector: MapMenu callbacks not found. Is kuertee UI Extensions installed and enabled?")
		return
	end
	local h = hub()
	if h then
		h.registerPage(page)
	end
	mapMenu.registerCallback("createSideBar_on_start", onCreateSideBar, "tyran_soundtrack_selector")
	mapMenu.registerCallback("createInfoFrame_on_menu_infoTableMode", onCreateInfoFrame, "tyran_soundtrack_selector")
	mapMenu.registerCallback("on_menu_cleanup", onMenuCleanup, "tyran_soundtrack_selector")
end

init()
