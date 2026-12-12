-- Spymaster: map left-bar tab (requires kuertee's UI Extensions and HUD)
-- Lists the player's diplomacy agents, raises their skills and sets the influence level.
-- Changes are made by md/spymaster.xml; the tab only reads data and sends events.
-- If Map Hub (tyran_map_hub) is installed, the tab becomes a page of the hub instead of its own icon.

local ffi = require("ffi")
local C = ffi.C
-- Also declared by the diplomacy menu; pcall so a second declaration does not stop this file
pcall(ffi.cdef, "typedef uint64_t UniverseID;")
pcall(ffi.cdef, [[
	typedef struct {
		const char* rankname;
		const char* rankiconid;
		const char* exp_negotiation_name;
		const char* exp_espionage_name;
	} DiplomacyAgentAttributeData;
]])
pcall(ffi.cdef, "DiplomacyAgentAttributeData GetDiplomacyAgentAttributeData(int32_t exp_negotiation, int32_t exp_espionage);")
pcall(ffi.cdef, "uint32_t GetDiplomacyAgents(UniverseID* result, uint32_t resultlen);")
pcall(ffi.cdef, "uint32_t GetNumDiplomacyAgents();")
pcall(ffi.cdef, "const char* GetInfluenceLevelName(int32_t influencelevel);")
pcall(ffi.cdef, "int32_t GetPlayerInfluence();")
pcall(ffi.cdef, "const char* GetComponentName(UniverseID componentid);")
pcall(ffi.cdef, "bool IsIconValid(const char* iconid);")
pcall(ffi.cdef, "UniverseID GetPlayerID(void);")

local MODE = "spymaster"
local SCREEN = "Spymaster"
local PAGE_ID = "spymaster"
local ICON = "tyran_spymaster_icon"            -- libraries/icons.xml
local FALLBACK_ICON = "diplomacy_agent_spymaster"

-- libraries/diplomacy.xml: influence levels (minimum values) and agent experience levels
local INFLUENCE_LEVELS = { 0, 1, 2, 4, 7, 12, 20, 33 }
local EXP_LEVELS = { 0, 10, 20, 50, 100, 200 }

local ModLua = {}
local mapMenu
local page

local function nextExpLevel(exp)
	for _, level in ipairs(EXP_LEVELS) do
		if level > exp then
			return level
		end
	end
	return nil
end

local function influenceIndex(value)
	local index = 1
	for i, min in ipairs(INFLUENCE_LEVELS) do
		if value >= min then
			index = i
		end
	end
	return index
end

local function influenceName(value)
	local ok, name = pcall(function () return ffi.string(C.GetInfluenceLevelName(value)) end)
	return ok and name or tostring(value)
end

local function getAgents()
	local agents = {}
	local n = C.GetNumDiplomacyAgents()
	if n == 0 then
		return agents
	end
	local buf = ffi.new("UniverseID[?]", n)
	n = C.GetDiplomacyAgents(buf, n)
	for i = 0, n - 1 do
		local id = buf[i]
		local luaid = ConvertStringToLuaID(tostring(id))
		local entry = {
			id = id,
			luaid = luaid,
			name = ffi.string(C.GetComponentName(id)),
			neg = tonumber(GetNPCBlackboard(luaid, "$diplomacy_exp_negotiation")) or 0,
			esp = tonumber(GetNPCBlackboard(luaid, "$diplomacy_exp_espionage")) or 0,
		}
		local attributes = C.GetDiplomacyAgentAttributeData(entry.neg, entry.esp)
		entry.negName = ffi.string(attributes.exp_negotiation_name)
		entry.espName = ffi.string(attributes.exp_espionage_name)
		entry.rankName = ffi.string(attributes.rankname)
		entry.rankIcon = ffi.string(attributes.rankiconid)
		table.insert(agents, entry)
	end
	table.sort(agents, function (a, b) return a.name < b.name end)
	return agents
end

-- Result of the last "make all gift effects known" (set by md/spymaster.xml), or nil
local function getGiftsKnown()
	local ok, value = pcall(function ()
		return GetNPCBlackboard(ConvertStringTo64Bit(tostring(C.GetPlayerID())), "$Spymaster_GiftsKnown")
	end)
	return ok and tonumber(value) or nil
end

-- Diplomacy is available once the player has an agent or any influence
local function isAvailable()
	local ok, available = pcall(function ()
		return (C.GetNumDiplomacyAgents() > 0) or (C.GetPlayerInfluence() > 0)
	end)
	return ok and available
end

local function hub()
	return (type(TyranMapHub) == "table") and TyranMapHub or nil
end

local function isShown()
	local h = hub()
	if h then
		return h.isActive(PAGE_ID)
	end
	return mapMenu and mapMenu.infoFrame and mapMenu.infoTableMode == MODE
end

local function refreshIfShown()
	if isShown() then
		pcall(mapMenu.refreshInfoFrame)
	end
end

local function getIcon()
	local ok, valid = pcall(function () return C.IsIconValid(ICON) end)
	return (ok and valid) and ICON or FALLBACK_ICON
end

-- Drawing -----------------------------------------------------------------------

local NUM_COLS = 6 -- name | rank | negotiation | + | espionage | +

local function addHeader(ftable, text)
	local row = ftable:addRow(false, Helper.headerRowProperties)
	row[1]:setColSpan(NUM_COLS):createText(text, Helper.headerRowCenteredProperties)
end

local function addText(ftable, text, properties)
	local row = ftable:addRow(false, {})
	row[1]:setColSpan(NUM_COLS):createText(text, properties or { wordwrap = true })
end

local function addPlusButton(cell, agent, control, nextLevel, skillName)
	local mouseover = nextLevel and ("Raise " .. skillName .. " to the next level (" .. nextLevel .. " experience)") or (skillName .. " is already at the highest level")
	cell:createButton({ active = nextLevel ~= nil, mouseOverText = mouseover }):setText("+", { halign = "center" })
	cell.handlers.onClick = function ()
		AddUITriggeredEvent(SCREEN, control, agent.luaid)
		return true
	end
end

local function renderPage(menu, frame, ctx)
	ctx = ctx or {}
	local ftable = frame:addTable(NUM_COLS, { tabOrder = 1, y = ctx.y or 0 })
	pcall(function ()
		if (not ctx.y or ctx.y == 0) and menu.playerinfotable then
			menu.playerinfotable:addConnection(1, 2, true)
		end
		ftable:addConnection(ctx.connectionRow or 2, 2)
	end)

	local buttonWidth = Helper.scaleY(Helper.standardButtonHeight)
	ftable:setColWidth(4, buttonWidth, false)
	ftable:setColWidth(6, buttonWidth, false)
	ftable:setColWidthPercent(2, 20)
	ftable:setColWidthPercent(3, 20)
	ftable:setColWidthPercent(5, 20)

	local ok, err = xpcall(function ()
		addHeader(ftable, "Spymaster")

		-- Influence
		local influence = C.GetPlayerInfluence()
		local current = influenceIndex(influence)
		local options = {}
		for i, min in ipairs(INFLUENCE_LEVELS) do
			table.insert(options, { id = i, text = influenceName(min), icon = "", displayremoveoption = false })
		end
		local row = ftable:addRow(true, {})
		row[1]:setColSpan(2):createText("\27[diplomacy_influence] Influence")
		row[3]:setColSpan(4):createDropDown(options, { startOption = current, height = Helper.standardTextHeight, mouseOverText = "Set your influence to the start of the chosen level. Higher influence also makes agent actions cost more and take longer." })
		row[3].handlers.onDropDownConfirmed = function (_, id)
			id = tonumber(id)
			if id and id ~= current then
				AddUITriggeredEvent(SCREEN, "set_influence", id)
			end
			return true
		end

		-- Gifts
		addHeader(ftable, "Gifts")
		local grow = ftable:addRow(true, {})
		grow[1]:setColSpan(NUM_COLS):createButton({ mouseOverText = "Shows, for every faction, which bribe goods help (+10% success) and which hurt (-5%). The Diplomacy screen then shows an arrow instead of a question mark." }):setText("Make all gift effects known", { halign = "center" })
		grow[1].handlers.onClick = function ()
			AddUITriggeredEvent(SCREEN, "reveal_gifts")
			return true
		end
		local known = getGiftsKnown()
		if known then
			addText(ftable, (known > 0) and ("Done: " .. known .. " gift effects are known.") or "No gift effects were found. Is diplomacy unlocked?", { wordwrap = true, color = Color["text_inactive"] })
		end

		-- Agents
		local agents = getAgents()
		addHeader(ftable, "Agents")
		if #agents == 0 then
			addText(ftable, "You have no agents.", { color = Color["text_inactive"] })
			return
		end
		local hrow = ftable:addRow(false, {})
		hrow[1]:createText("Name", { color = Color["text_inactive"] })
		hrow[2]:createText("Rank", { color = Color["text_inactive"] })
		hrow[3]:setColSpan(2):createText("Negotiation", { color = Color["text_inactive"] })
		hrow[5]:setColSpan(2):createText("Espionage", { color = Color["text_inactive"] })

		for _, agent in ipairs(agents) do
			local arow = ftable:addRow(true, {})
			arow[1]:createText(agent.name)
			local rankText = agent.rankName
			if agent.rankIcon ~= "" then
				rankText = "\27[" .. agent.rankIcon .. "] " .. rankText
			end
			arow[2]:createText(rankText)
			arow[3]:createText(agent.negName, { mouseOverText = agent.neg .. " experience" })
			addPlusButton(arow[4], agent, "raise_neg", nextExpLevel(agent.neg), "Negotiation")
			arow[5]:createText(agent.espName, { mouseOverText = agent.esp .. " experience" })
			addPlusButton(arow[6], agent, "raise_esp", nextExpLevel(agent.esp), "Espionage")
		end
		addText(ftable, "Rank follows from both skills together. Spymaster needs Expert in both.", { wordwrap = true, color = Color["text_inactive"] })
	end, function (e) return tostring(e) end)

	if not ok then
		DebugError("Spymaster: error while drawing the tab: " .. tostring(err))
		pcall(function ()
			addText(ftable, "Spymaster: the tab could not be drawn. Details are in the debug log.", { wordwrap = true, color = Color["text_error"] })
		end)
	end
end

page = {
	id = PAGE_ID,
	name = "Spymaster",
	icon = ICON,
	fallbackIcon = FALLBACK_ICON,
	condition = isAvailable,
	render = renderPage,
}

-- Own left-bar entry (only when Map Hub is not installed) ------------------------

local function createSideBar_on_start(config)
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
	table.insert(config.leftBar, { spacing = true, condition = isAvailable })
	table.insert(config.leftBar, {
		name = "Spymaster",
		icon = getIcon(),
		mode = MODE,
		helpOverlayID = "map_sidebar_spymaster",
		helpOverlayText = "Spymaster",
		condition = isAvailable,
	})
end

local function createInfoFrame_on_menu_infoTableMode(frame)
	if mapMenu.infoTableMode ~= MODE then
		return
	end
	renderPage(mapMenu, frame, { y = 0, connectionRow = 2 })
end

function ModLua.init()
	mapMenu = Helper.getMenu("MapMenu")
	if not (mapMenu and mapMenu.registerCallback) then
		DebugError("Spymaster: MapMenu callbacks not found. Is kuertee UI Extensions installed and enabled?")
		return
	end
	local h = hub()
	if h then
		h.registerPage(page)
	end
	mapMenu.registerCallback("createSideBar_on_start", createSideBar_on_start, "spymaster")
	mapMenu.registerCallback("createInfoFrame_on_menu_infoTableMode", createInfoFrame_on_menu_infoTableMode, "spymaster")
	RegisterEvent("Spymaster.updated", refreshIfShown)
end

ModLua.init()
