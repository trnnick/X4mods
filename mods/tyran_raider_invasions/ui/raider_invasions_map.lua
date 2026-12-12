-- Raider Invasions: adds a left-sidebar tab to the map menu (via kuertee UI Extensions).
-- The player picks a faction, sector and the number of ships per class (presets by fleet size);
-- "Launch invasion" hands the request to MD.

local ffi = require("ffi")
local C = ffi.C

pcall(ffi.cdef, [[
	typedef uint64_t UniverseID;
	UniverseID GetPlayerID(void);
	bool IsComponentClass(UniverseID componentid, const char* classname);
	const char* GetComponentName(UniverseID componentid);
	UniverseID GetContextByClass(UniverseID componentid, const char* classname, bool includeself);
]])
pcall(ffi.cdef, "bool IsIconValid(const char* iconid);")

local PAGE = 7727
local MODE = "raider_invasions"
local CALLBACK_ID = "raider_invasions"
local MAX_SLOTS = 6 -- must match the MD script (c1..c6)

local RI = {}
local menu

-- Ship classes per faction, in MD slot order (slot n = $raider_invasions_c<n>).
-- text = ReadText id of the label, max = slider maximum, presets = counts for small/medium/large/huge
local classes = {
	xenon = {
		{ text = 31, max = 6,  presets = { 0, 0, 1, 2 } },    -- I carrier (XL)
		{ text = 32, max = 10, presets = { 0, 1, 2, 4 } },    -- K destroyer (XL)
		{ text = 46, max = 10, presets = { 0, 1, 1, 2 } },    -- H terraformer (L)
		{ text = 33, max = 30, presets = { 3, 5, 6, 8 } },    -- PE (M), defaults ~70% of the PE+B total
		{ text = 34, max = 30, presets = { 1, 2, 2, 4 } },    -- B (M), defaults ~30%
		{ text = 35, max = 40, presets = { 9, 12, 12, 18 } }, -- fighters (S), vanilla split N / M / F
	},
	khaak = {
		{ text = 36, max = 10, presets = { 0, 1, 2, 4 } },    -- Ravager (L)
		{ text = 37, max = 40, presets = { 4, 12, 22, 26 } },   -- Queen's Guard / Hive Guard (M)
		{ text = 47, max = 60, presets = { 6, 16, 32, 36 } },   -- Protector (S)
		{ text = 38, max = 80, presets = { 12, 24, 44, 48 } },  -- Forager (S)
	},
	scaleplate = {
		{ text = 41, max = 6,  presets = { 0, 0, 1, 2 } },    -- carrier (XL)
		{ text = 45, max = 20, presets = { 0, 1, 2, 3 } },    -- plunderer (L)
		{ text = 43, max = 30, presets = { 3, 9, 9, 9 } },    -- Minotaur Raider (M)
		{ text = 44, max = 40, presets = { 9, 22, 22, 22 } }, -- fighter (S)
	},
	yaki = {
		{ text = 39, max = 20, presets = { 2, 4, 7, 12 } },   -- Kuraokami (M)
		{ text = 40, max = 40, presets = { 6, 12, 20, 30 } }, -- Moreya (S)
	},
}
-- persists between menu rebuilds
local state = {
	faction = "xenon",
	size = 2,
	counts = {},        -- counts[slot] for the current faction
	platforms = 1,
	hives = 1,
	miners = 0,
	hangar_s = 24,     -- S ships docked in each Scale Plate carrier
	hangar_m = 6,      -- M Minotaur Raiders docked in each Scale Plate carrier
	pickinfo = nil,      -- text describing the last map pick
	sector = nil,       -- UniverseID (64 bit) of the chosen sector
	mission = false,    -- create a mission for this invasion (default off)
	rewards = true,     -- the mission gives rewards (default on; only used when mission is on)
}

local factionOrder = { "xenon", "khaak", "scaleplate", "yaki" }
local factionText = { xenon = 18, khaak = 19, scaleplate = 20, yaki = 21 }

local MAXIMUM = 5 -- preset: everything at its slider maximum
local CUSTOM = 6 -- only shown while the class sliders match no preset

local function applyPreset()
	if state.size == CUSTOM then
		state.size = 2
	end
	state.counts = {}
	for slot, class in ipairs(classes[state.faction]) do
		if state.size == MAXIMUM then
			state.counts[slot] = class.max
		else
			state.counts[slot] = class.presets[state.size] or 0
		end
	end
	if state.size == MAXIMUM then
		state.platforms, state.hives, state.miners = 4, 3, 10
		state.hangar_s, state.hangar_m = 24, 6
	end
end
applyPreset()

local function isExtensionActive(id)
	local ok, result = pcall(function()
		for _, ext in ipairs(GetExtensionList()) do
			if ext.id == id then
				return ext.enabled and true or false
			end
		end
		return false
	end)
	return ok and result or false
end

local function availableFactions()
	local list = {}
	for _, id in ipairs(factionOrder) do
		if (id ~= "yaki") or isExtensionActive("ego_dlc_terran") then
			table.insert(list, id)
		end
	end
	return list
end

local function isSector(id)
	return id and (id ~= 0) and C.IsComponentClass(id, "sector")
end

local function sectorName(id)
	return ffi.string(C.GetComponentName(id))
end

-- all known sectors, sorted by name (same enumeration the vanilla order UI uses)
local function knownSectors()
	local list = {}
	local ok = pcall(function()
		for _, cluster in ipairs(GetClusters(true)) do
			for _, sector in ipairs(GetSectors(cluster)) do
				local id64 = ConvertIDTo64Bit(sector)
				table.insert(list, { id = id64, name = sectorName(id64) })
			end
		end
	end)
	table.sort(list, function(a, b) return a.name < b.name end)
	return list
end

-- stable string key for a component id (dropdown option ids and start options must match exactly)
local function idKey(id)
	return tostring(ConvertStringTo64Bit(tostring(id)))
end

-- The map keeps menu.currentsector on the sector that was clicked, or that contains the clicked object,
-- and menu.selectedcomponents on the selected objects. Prefer the current sector, then the selection.
local function findSelectedSector()
	if not menu then
		return nil
	end
	if menu.currentsector and isSector(menu.currentsector) then
		return ConvertStringTo64Bit(tostring(menu.currentsector))
	end
	if menu.selectedcomponents then
		for id in pairs(menu.selectedcomponents) do
			local id64 = ConvertStringTo64Bit(tostring(id))
			if isSector(id64) then
				return id64
			end
			local context = C.GetContextByClass(id64, "sector", false)
			if isSector(context) then
				return ConvertStringTo64Bit(tostring(context))
			end
		end
	end
	return nil
end

function RI.useSelectedSector()
	local sector = findSelectedSector()
	if sector then
		state.sector = sector
		state.pickinfo = ReadText(PAGE, 49) .. sectorName(sector)
	else
		state.pickinfo = ReadText(PAGE, 50)
	end
	menu.refreshInfoFrame()
end
local function totalShips()
	local total = 0
	for slot = 1, #classes[state.faction] do
		total = total + (state.counts[slot] or 0)
	end
	return total
end

function RI.launch()
	if not isSector(state.sector) then
		return
	end
	local sectorid = ConvertStringToLuaID(tostring(state.sector))
	local playerid = ConvertStringTo64Bit(tostring(C.GetPlayerID()))
	-- scalar values only: they round-trip to MD reliably (player.entity.$raider_invasions_*)
	SetNPCBlackboard(playerid, "$raider_invasions_faction", state.faction)
	SetNPCBlackboard(playerid, "$raider_invasions_sector", sectorid)
	for slot = 1, MAX_SLOTS do
		local n = 0
		if classes[state.faction][slot] then
			n = math.floor(state.counts[slot] or 0)
		end
		SetNPCBlackboard(playerid, "$raider_invasions_c" .. slot, n)
	end
	SetNPCBlackboard(playerid, "$raider_invasions_platforms", (state.faction == "xenon") and math.floor(state.platforms) or 0)
	SetNPCBlackboard(playerid, "$raider_invasions_hives", (state.faction == "khaak") and math.floor(state.hives) or 0)
	SetNPCBlackboard(playerid, "$raider_invasions_miners", (state.faction == "xenon") and math.floor(state.miners) or 0)
	SetNPCBlackboard(playerid, "$raider_invasions_hangar_s", (state.faction == "scaleplate") and math.floor(state.hangar_s) or 0)
	SetNPCBlackboard(playerid, "$raider_invasions_hangar_m", (state.faction == "scaleplate") and math.floor(state.hangar_m) or 0)
	SetNPCBlackboard(playerid, "$raider_invasions_mission", state.mission and 1 or 0)
	SetNPCBlackboard(playerid, "$raider_invasions_rewards", (state.mission and state.rewards) and 1 or 0)
	SetNPCBlackboard(playerid, "$raider_invasions_result", "")
	AddUITriggeredEvent("RaiderInvasions", "launch")
end

-- ctx.y / ctx.connectionRow / ctx.hub are set by Map Hub; the own tab uses the defaults.
local function buildPanel(infoFrame, ctx)
	ctx = ctx or {}
	local rowHeight = Helper.standardTextHeight
	local fontSize = Helper.standardFontSize

	local ftable = infoFrame:addTable(2, { tabOrder = 1, reserveScrollBar = false, y = ctx.y or 0 })
	ftable:setColWidthPercent(1, 40)
	if ctx.hub then
		ftable:addConnection(ctx.connectionRow or 3, 2)
	elseif menu.playerinfotable then
		menu.playerinfotable:addConnection(1, 2, true)
		ftable:addConnection(2, 2)
	end
	ftable:setDefaultCellProperties("text", { minRowHeight = rowHeight, fontsize = fontSize })
	ftable:setDefaultCellProperties("button", { height = rowHeight })
	ftable:setDefaultComplexCellProperties("button", "text", { fontsize = fontSize })

	-- header
	local row = ftable:addRow(false, Helper.headerRowProperties)
	row[1]:setColSpan(2):createText(ReadText(PAGE, 3), Helper.headerRowCenteredProperties)

	-- result of the last launch, written by the MD script (empty when there was a mission or nothing was launched)
	local resultText = GetNPCBlackboard(ConvertStringTo64Bit(tostring(C.GetPlayerID())), "$raider_invasions_result")
	if resultText and resultText ~= "" then
		local pid = ConvertStringTo64Bit(tostring(C.GetPlayerID()))
		if resultText == "stale" then
			resultText = ReadText(PAGE, 84)
		else
			local fkey = GetNPCBlackboard(pid, "$raider_invasions_result_faction")
			local sname = GetNPCBlackboard(pid, "$raider_invasions_result_sector") or ""
			resultText = (factionText[fkey] and ReadText(PAGE, factionText[fkey]) or "") .. ReadText(PAGE, 80) .. tostring(sname) .. ReadText(PAGE, 73)
		end
		row = ftable:addRow(false, {})
		row[1]:setColSpan(2):createText(resultText, { wordwrap = true, color = Color["text_warning"] })
	end

	row = ftable:addRow(false, Helper.headerRowProperties)
	row[1]:setColSpan(2):createText(ReadText(PAGE, 53), Helper.headerRowCenteredProperties)

	-- sector: dropdown of known sectors, or take the one selected on the map
	local sectorOptions = { { id = "0", text = ReadText(PAGE, 7), icon = "", displayremoveoption = false } }
	for _, sector in ipairs(knownSectors()) do
		table.insert(sectorOptions, { id = idKey(sector.id), text = sector.name, icon = "", displayremoveoption = false })
	end
	if isSector(state.sector) then
		local key, present = idKey(state.sector), false
		for _, o in ipairs(sectorOptions) do
			if o.id == key then present = true end
		end
		if not present then
			table.insert(sectorOptions, { id = key, text = sectorName(state.sector), icon = "", displayremoveoption = false })
		end
	end
	row = ftable:addRow(true, {})
	row[1]:createText(ReadText(PAGE, 5))
	row[2]:createDropDown(sectorOptions, {
		height = rowHeight,
		startOption = isSector(state.sector) and idKey(state.sector) or "0",
	}):setTextProperties({ fontsize = fontSize })
	row[2].handlers.onDropDownActivated = function() menu.noupdate = true end
	row[2].handlers.onDropDownConfirmed = function(_, id)
		local id64 = ConvertStringTo64Bit(tostring(id))
		if isSector(id64) then
			state.sector = id64
		else
			state.sector = nil
		end
		menu.refreshInfoFrame()
	end
	row = ftable:addRow(true, {})
	row[1]:setColSpan(2):createButton({ mouseOverText = ReadText(PAGE, 22) }):setText(ReadText(PAGE, 8), { halign = "center" })
	row[1].handlers.onClick = RI.useSelectedSector
	if state.pickinfo then
		row = ftable:addRow(false, {})
		row[1]:setColSpan(2):createText(state.pickinfo, { wordwrap = true })
	end
	if not isSector(state.sector) then
		row = ftable:addRow(false, {})
		row[1]:setColSpan(2):createText(ReadText(PAGE, 55), { wordwrap = true, color = Color["text_warning"] })
	end

	row = ftable:addRow(false, Helper.headerRowProperties)
	row[1]:setColSpan(2):createText(ReadText(PAGE, 54), Helper.headerRowCenteredProperties)

	-- faction
	local factions = availableFactions()
	local found = false
	local options = {}
	for _, id in ipairs(factions) do
		if id == state.faction then
			found = true
		end
		table.insert(options, { id = id, text = ReadText(PAGE, factionText[id]), icon = "", displayremoveoption = false })
	end
	if not found then
		state.faction = factions[1]
		applyPreset()
	end
	row = ftable:addRow(true, {})
	row[1]:createText(ReadText(PAGE, 4))
	row[2]:createDropDown(options, { height = rowHeight, startOption = state.faction }):setTextProperties({ fontsize = fontSize })
	row[2].handlers.onDropDownActivated = function() menu.noupdate = true end
	row[2].handlers.onDropDownConfirmed = function(_, id)
		if id ~= state.faction then
			state.faction = id
			applyPreset()
		end
		menu.refreshInfoFrame()
	end

	-- fleet size preset
	local sizeOptions = {}
	for i = 1, 4 do
		table.insert(sizeOptions, { id = i, text = ReadText(PAGE, 9 + i), icon = "", displayremoveoption = false })
	end
	table.insert(sizeOptions, { id = MAXIMUM, text = ReadText(PAGE, 83), icon = "", displayremoveoption = false })
	if state.size == CUSTOM then
		-- indicator only: shown while the sliders were changed by hand
		table.insert(sizeOptions, { id = CUSTOM, text = ReadText(PAGE, 52), icon = "", displayremoveoption = false })
	end
	row = ftable:addRow(true, {})
	row[1]:createText(ReadText(PAGE, 9))
	row[2]:createDropDown(sizeOptions, { height = rowHeight, startOption = state.size }):setTextProperties({ fontsize = fontSize })
	row[2].handlers.onDropDownActivated = function() menu.noupdate = true end
	row[2].handlers.onDropDownConfirmed = function(_, id)
		local newsize = tonumber(id) or 2
		if newsize ~= CUSTOM then
			state.size = newsize
			applyPreset()
		else
			state.size = CUSTOM -- keep the current counts
		end
		menu.refreshInfoFrame()
	end

	-- ships per class
	row = ftable:addRow(false, Helper.headerRowProperties)
	row[1]:setColSpan(2):createText(ReadText(PAGE, 29), Helper.headerRowCenteredProperties)

	-- after a class slider changes: show the matching preset, or "Custom" if none matches
	local function detectPreset()
		local list = classes[state.faction]
		for size = 1, 4 do
			local match = true
			for slot, class in ipairs(list) do
				if (state.counts[slot] or 0) ~= (class.presets[size] or 0) then
					match = false
					break
				end
			end
			if match then
				state.size = size
				return
			end
		end
		local atmax = true
		for slot, class in ipairs(list) do
			if (state.counts[slot] or 0) ~= class.max then
				atmax = false
				break
			end
		end
		if atmax then
			state.size = MAXIMUM
			return
		end
		state.size = CUSTOM
	end

	local function addSlider(label, getter, setter, max, isClass)
		local r = ftable:addRow(true, {})
		r[1]:createText(label)
		r[2]:createSliderCell({
			height = rowHeight,
			valueColor = Color["slider_value"],
			min = 0,
			max = max,
			start = getter(),
			step = 1,
			hideMaxValue = true,
		}):setText("", { fontsize = fontSize })
		r[2].handlers.onSliderCellActivated = function() menu.noupdate = true end
		r[2].handlers.onSliderCellChanged = function(_, value) setter(math.floor(value)) end
		r[2].handlers.onSliderCellConfirm = function(_, value)
			setter(math.floor(value))
			if isClass then
				detectPreset()
			end
			menu.refreshInfoFrame() -- updates the total and the preset display
		end
	end

	for slot, class in ipairs(classes[state.faction]) do
		addSlider(ReadText(PAGE, class.text),
			function() return state.counts[slot] or 0 end,
			function(v) state.counts[slot] = v end,
			class.max, true)
	end

	-- summary
	row = ftable:addRow(false, {})
	row[1]:createText(ReadText(PAGE, 30))
	row[2]:createText(tostring(totalShips()))

	-- carrier hangars
	if state.faction == "scaleplate" then
		addSlider(ReadText(PAGE, 48), function() return state.hangar_s end, function(v) state.hangar_s = v end, 24)
		addSlider(ReadText(PAGE, 51), function() return state.hangar_m end, function(v) state.hangar_m = v end, 6)
	end

	-- faction specific extras
	if state.faction == "xenon" then
		addSlider(ReadText(PAGE, 14), function() return state.platforms end, function(v) state.platforms = v end, 4)
		addSlider(ReadText(PAGE, 16), function() return state.miners end, function(v) state.miners = v end, 10)
	elseif state.faction == "khaak" then
		addSlider(ReadText(PAGE, 15), function() return state.hives end, function(v) state.hives = v end, 3)
	end

	-- mission
	row = ftable:addRow(false, Helper.headerRowProperties)
	row[1]:setColSpan(2):createText(ReadText(PAGE, 87), Helper.headerRowCenteredProperties)
	row = ftable:addRow(true, {})
	row[1]:createText(ReadText(PAGE, 88))
	row[2]:createCheckBox(function () return state.mission end, { width = rowHeight, height = rowHeight })
	row[2].handlers.onClick = function ()
		state.mission = not state.mission
		menu.refreshInfoFrame() -- updates the rewards checkbox below
	end
	row = ftable:addRow(true, {})
	row[1]:createText(ReadText(PAGE, 106), { color = state.mission and Color["text_normal"] or Color["text_inactive"] })
	row[2]:createCheckBox(function () return state.rewards end, { width = rowHeight, height = rowHeight, active = state.mission })
	row[2].handlers.onClick = function () state.rewards = not state.rewards end

	-- launch
	row = ftable:addRow(true, { bgColor = Color["row_background_blue"] })
	local active = isSector(state.sector) and (totalShips() > 0 or state.platforms > 0 or state.hives > 0 or state.miners > 0)
	row[1]:setColSpan(2):createButton({
		active = active,
		mouseOverText = active and ReadText(PAGE, 27) or ReadText(PAGE, 28),
	}):setText(ReadText(PAGE, 17), { halign = "center" })
	row[1].handlers.onClick = RI.launch
end

-- Map Hub (tyran_map_hub), if installed, shows this panel as one of its pages instead of an own icon
local function hub()
	return (type(TyranMapHub) == "table") and TyranMapHub or nil
end

local ICON = "tyran_raider_invasions_icon"   -- libraries/icons.xml
local FALLBACK_ICON = "mapst_fs_fight"
local function getIcon()
	local ok, valid = pcall(function () return C.IsIconValid(ICON) end)
	return (ok and valid) and ICON or FALLBACK_ICON
end

local page = {
	id = "raider_invasions",
	name = ReadText(PAGE, 1),
	icon = ICON,
	fallbackIcon = FALLBACK_ICON,
	render = function (_, frame, ctx) buildPanel(frame, ctx) end,
}

function RI.createSideBar_on_start(config)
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
	table.insert(config.leftBar, {
		name = ReadText(PAGE, 1),
		icon = getIcon(),
		mode = MODE,
		helpOverlayID = "raider_invasions_sidebar",
		helpOverlayText = ReadText(PAGE, 2),
	})
end

function RI.createInfoFrame_on_menu_infoTableMode(infoFrame)
	if menu.infoTableMode == MODE then
		buildPanel(infoFrame, { y = 0, connectionRow = 2 })
	end
end

function RI.init()
	menu = Helper.getMenu("MapMenu")
	if not menu or not menu.registerCallback then
		DebugError("Raider Invasions: MapMenu or kuertee UI Extensions not available")
		return
	end
	local h = hub()
	if h then
		h.registerPage(page)
	end
	menu.registerCallback("createSideBar_on_start", RI.createSideBar_on_start, CALLBACK_ID)
	menu.registerCallback("createInfoFrame_on_menu_infoTableMode", RI.createInfoFrame_on_menu_infoTableMode, CALLBACK_ID)
end

RI.init()
