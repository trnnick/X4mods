-- Vault Locator: map left-bar tab (requires kuertee's UI Extensions and HUD)
-- Lists opened vaults by name and not opened vaults in known sectors; the player selects one
-- and plots a course to it. Lists and guidance are handled by md/vault_locator.xml;
-- the tab only reads the player's blackboard and sends events.
-- If Map Hub (tyran_map_hub) is installed, the tab becomes a page of the hub instead of its own icon.

local ffi = require("ffi")
local C = ffi.C
pcall(ffi.cdef, "typedef uint64_t UniverseID;")
pcall(ffi.cdef, "bool IsIconValid(const char* iconid);")
pcall(ffi.cdef, "UniverseID GetPlayerID(void);")

local MODE = "vault_locator"
local SCREEN = "VaultLocator"
local PAGE_ID = "vault_locator"
local ICON = "mapob_vault_closed"              -- vanilla map icon of a vault (libraries/defaults.xml)
local ICON_OPENED = "mapob_vault_completed"
local FALLBACK_ICON = "mapst_information"

local OPENED = 1      -- section ids, as md/vault_locator.xml expects them
local UNOPENED = 2

local ModLua = {}
local mapMenu
local page

local state = {
	selected = nil,       -- { section = OPENED/UNOPENED, index = 1-based index into the MD list }
	listVersion = nil,    -- list version the selection belongs to
	refreshed = false,    -- lists requested since the map was opened
	plotted = false,      -- plot course pressed for the current selection
	lastTable = nil,      -- table drawn last time, to keep its scroll position on redraws
	sortByJumps = false,  -- option: sort "Not opened" by jumps instead of name (kept while the game runs)
	showJumps = false,    -- option: show the jump count on "Not opened" rows
}

-- The map redraws the panel every few seconds (menu_map.lua onUpdate). Read where the last
-- table was scrolled to and which row had the cursor, so the new table can start there.
local function previousPosition()
	local t = state.lastTable
	if not (t and t.id) then
		return nil, nil
	end
	local ok, top = pcall(GetTopRow, t.id)
	local row = Helper.currentTableRow and Helper.currentTableRow[t.id]
	return (ok and tonumber(top)) or nil, tonumber(row)
end

-- Data from md/vault_locator.xml ---------------------------------------------------

local function blackboard(name)
	local ok, value = pcall(function ()
		return GetNPCBlackboard(ConvertStringTo64Bit(tostring(C.GetPlayerID())), name)
	end)
	if ok then
		return value
	end
	return nil
end

local function asList(value)
	return (type(value) == "table") and value or {}
end

-- Entries sorted by name; each keeps its index into the MD list
-- jumps: optional list parallel to names (-1 = no known route); byJumps sorts by it first
local function sortedEntries(names, jumps, byJumps)
	local entries = {}
	for i, name in ipairs(names) do
		local j = jumps and tonumber(jumps[i])
		table.insert(entries, { index = i, name = tostring(name), jumps = j })
	end
	local function jumpKey(e)
		-- no known route (or unknown) sorts after every reachable vault
		return (e.jumps and e.jumps >= 0) and e.jumps or math.huge
	end
	table.sort(entries, function (a, b)
		if byJumps then
			local ja, jb = jumpKey(a), jumpKey(b)
			if ja ~= jb then
				return ja < jb
			end
		end
		local la, lb = string.lower(a.name), string.lower(b.name)
		if la == lb then
			return a.index < b.index
		end
		return la < lb
	end)
	return entries
end

local function jumpsText(jumps)
	if not jumps or jumps < 0 then
		return " (no known route)"
	elseif jumps == 1 then
		return " (1 jump)"
	end
	return " (" .. jumps .. " jumps)"
end

-- The lists are rebuilt once each time the map is opened
local function requestRefresh(force)
	if force or not state.refreshed then
		state.refreshed = true
		AddUITriggeredEvent(SCREEN, "refresh")
	end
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

local function iconValid(id)
	local ok, valid = pcall(function () return C.IsIconValid(id) end)
	return ok and valid
end

local function getIcon()
	return iconValid(ICON) and ICON or FALLBACK_ICON
end

-- Drawing -----------------------------------------------------------------------

local NUM_COLS = 2 -- two halves; every row spans both except the options row

local function addHeader(ftable, text)
	local row = ftable:addRow(false, Helper.headerRowProperties)
	row[1]:setColSpan(NUM_COLS):createText(text, Helper.headerRowCenteredProperties)
end

local function addText(ftable, text, properties)
	local row = ftable:addRow(false, {})
	row[1]:setColSpan(NUM_COLS):createText(text, properties or { wordwrap = true })
end

local function isSelected(section, index)
	return state.selected and state.selected.section == section and state.selected.index == index
end

local function addSection(ftable, title, section, names, icon, jumps)
	local entries = sortedEntries(names, jumps, jumps and state.sortByJumps)
	addHeader(ftable, title .. " (" .. #entries .. ")")
	if #entries == 0 then
		addText(ftable, "None", { color = Color["text_inactive"] })
		return
	end
	local prefix = iconValid(icon) and ("\27[" .. icon .. "] ") or ""
	for _, entry in ipairs(entries) do
		local props = { mouseOverText = "Select this vault" }
		if isSelected(section, entry.index) then
			props.bgColor = Color["row_background_selected"]
		end
		local row = ftable:addRow(true, {})
		local text = prefix .. entry.name
		if jumps and state.showJumps then
			text = text .. jumpsText(entry.jumps)
		end
		row[1]:setColSpan(NUM_COLS):createButton(props):setText(text)
		row[1].handlers.onClick = function ()
			if isSelected(section, entry.index) then
				state.selected = nil
			else
				state.selected = { section = section, index = entry.index, name = entry.name }
			end
			state.plotted = false
			refreshIfShown()
			return true
		end
	end
end

local function renderPage(menu, frame, ctx)
	ctx = ctx or {}
	local topRow, selectedRow = previousPosition()
	local ftable = frame:addTable(NUM_COLS, { tabOrder = 1, y = ctx.y or 0 })
	state.lastTable = ftable
	pcall(function () ftable:setColWidthPercent(1, 50) end)
	pcall(function ()
		if (not ctx.y or ctx.y == 0) and menu.playerinfotable then
			menu.playerinfotable:addConnection(1, 2, true)
		end
		ftable:addConnection(ctx.connectionRow or 2, 2)
	end)

	local ok, err = xpcall(function ()
		requestRefresh(false)

		local opened = asList(blackboard("$VaultLocator_OpenedNames"))
		local unopened = asList(blackboard("$VaultLocator_UnopenedNames"))
		local unopenedJumps = asList(blackboard("$VaultLocator_UnopenedJumps"))
		local version = blackboard("$VaultLocator_ListVersion")

		-- A new list invalidates the selection
		if version ~= state.listVersion then
			state.listVersion = version
			state.selected = nil
			state.plotted = false
		end

		addHeader(ftable, "Vault Locator")

		-- Plot course for the selected vault
		local brow = ftable:addRow(true, {})
		brow[1]:setColSpan(NUM_COLS):createButton({ active = state.selected ~= nil, mouseOverText = "Set guidance to the selected vault" }):setText("Plot course", { halign = "center" })
		brow[1].handlers.onClick = function ()
			if state.selected then
				-- one number (section * 10000 + index): a plain value is safe to pass to MD
				AddUITriggeredEvent(SCREEN, "plot", state.selected.section * 10000 + state.selected.index)
				state.plotted = true
				refreshIfShown()
			end
			return true
		end
		if not state.selected then
			addText(ftable, "Select a vault in one of the lists below, then press Plot course.", { wordwrap = true, color = Color["text_inactive"] })
		elseif state.plotted then
			addText(ftable, "Course plotted to " .. state.selected.name .. ".", { wordwrap = true, color = Color["text_inactive"] })
		else
			addText(ftable, "Selected: " .. state.selected.name, { wordwrap = true })
		end

		-- Options for the "Not opened" list
		local orow = ftable:addRow(true, {})
		orow[1]:createButton({ mouseOverText = "Sort the vaults not opened yet by name, or by jumps from you over gates you know" }):setText("Sort " .. (state.sortByJumps and "by jumps" or "by name"), { halign = "center" })
		orow[1].handlers.onClick = function ()
			state.sortByJumps = not state.sortByJumps
			refreshIfShown()
			return true
		end
		orow[2]:createButton({ mouseOverText = "Show how many jumps away each vault not opened yet is" }):setText("Show jumps: " .. (state.showJumps and "on" or "off"), { halign = "center" })
		orow[2].handlers.onClick = function ()
			state.showJumps = not state.showJumps
			refreshIfShown()
			return true
		end

		addSection(ftable, "Not opened", UNOPENED, unopened, ICON, unopenedJumps)
		addSection(ftable, "Opened", OPENED, opened, ICON_OPENED)
		addText(ftable, "Vaults in sectors you have not discovered are not listed.", { wordwrap = true, color = Color["text_inactive"] })

		-- Keep the scroll position and cursor row across redraws (vanilla does the same for its lists)
		if selectedRow and selectedRow > 0 then
			pcall(function () ftable:setSelectedRow(selectedRow) end)
		end
		if topRow and topRow > 0 then
			pcall(function () ftable:setTopRow(topRow) end)
		end
	end, function (e) return tostring(e) end)

	if not ok then
		DebugError("Vault Locator: error while drawing the tab: " .. tostring(err))
		pcall(function ()
			addText(ftable, "Vault Locator: the tab could not be drawn. Details are in the debug log.", { wordwrap = true, color = Color["text_error"] })
		end)
	end
end

local function onCleanup()
	state.refreshed = false
	state.plotted = false
	state.lastTable = nil    -- a newly opened map starts at the top
end

page = {
	id = PAGE_ID,
	name = "Vault Locator",
	icon = ICON,
	fallbackIcon = FALLBACK_ICON,
	render = renderPage,
	onCleanup = onCleanup,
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
	table.insert(config.leftBar, { spacing = true })
	table.insert(config.leftBar, {
		name = "Vault Locator",
		icon = getIcon(),
		mode = MODE,
		helpOverlayID = "map_sidebar_vault_locator",
		helpOverlayText = "Vault Locator",
	})
end

local function createInfoFrame_on_menu_infoTableMode(frame)
	if mapMenu.infoTableMode ~= MODE then
		return
	end
	renderPage(mapMenu, frame, { y = 0, connectionRow = 2 })
end

function ModLua.init()
	if type(Helper) ~= "table" then
		DebugError("Vault Locator: Helper is not loaded yet. The addon name in ui.xml must sort after 'ego_detailmonitorhelper'.")
		return
	end
	mapMenu = Helper.getMenu("MapMenu")
	if not (mapMenu and mapMenu.registerCallback) then
		DebugError("Vault Locator: MapMenu callbacks not found. Is kuertee UI Extensions installed and enabled?")
		return
	end
	local h = hub()
	if h then
		h.registerPage(page)
	end
	mapMenu.registerCallback("createSideBar_on_start", createSideBar_on_start, "vault_locator")
	mapMenu.registerCallback("createInfoFrame_on_menu_infoTableMode", createInfoFrame_on_menu_infoTableMode, "vault_locator")
	-- Also when Map Hub is installed (it calls onCleanup too; running it twice is harmless)
	mapMenu.registerCallback("on_menu_cleanup", onCleanup, "vault_locator")
	RegisterEvent("VaultLocator.updated", refreshIfShown)
end

ModLua.init()
