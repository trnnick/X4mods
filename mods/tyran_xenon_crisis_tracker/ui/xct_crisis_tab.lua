-- Xenon Crisis Tracker: map left-bar tab (requires kuertee's UI Extensions and HUD)
-- Data comes from md/xct_crisis_tracker.xml through the player blackboard variable $XCT_Data.

local ffi = require("ffi")
local C = ffi.C
pcall(ffi.cdef, "typedef uint64_t UniverseID;")
pcall(ffi.cdef, "UniverseID GetPlayerID(void);")
pcall(ffi.cdef, "bool IsIconValid(const char* iconid);")

local ICON = "tyran_xenon_crisis_icon"   -- libraries/icons.xml
local FALLBACK_ICON = "missiontype_crisis"
local function getIcon()
	local ok, valid = pcall(function () return C.IsIconValid(ICON) end)
	return (ok and valid) and ICON or FALLBACK_ICON
end

local MODE = "xct_crisis_tracker"
local SCREEN = "XCT_Crisis"
local REFRESH_REQUEST_INTERVAL = 15 -- seconds of real time between refresh requests to the MD

local ModLua = {}
local mapMenu
local state = {
	confirm = false,
	lastRequest = -1000,
}

local PHASE_TEXT = {
	[1] = "The Xenon have made their threat. The crisis has not started yet.",
	[2] = "Sector invasions are under way.",
	[3] = "The final invasion is under way.",
	[4] = "Final phase: the CPU ship is active. Force it into safe mode to end the crisis.",
	[5] = "The crisis has been resolved.",
}

local STATUS_TEXT = {
	[0] = "Concluded",
	[1] = "In progress",
	[2] = "Arriving",
}

local function getData()
	local ok, data = pcall(function ()
		return GetNPCBlackboard(ConvertStringTo64Bit(tostring(C.GetPlayerID())), "$XCT_Data")
	end)
	if ok and type(data) == "table" then
		return data
	end
	return nil
end

local function getPhase(data)
	return data and tonumber(data[2]) or 0
end

local function formatOffset(seconds)
	seconds = math.max(0, math.floor(tonumber(seconds) or 0))
	local h = math.floor(seconds / 3600)
	local m = math.floor((seconds % 3600) / 60)
	return string.format("+%d:%02d", h, m)
end

local function finalIndex(target)
	-- SelectInvasionSector marks invasion n as final when n >= TargetInvasionCount
	return math.max(1, math.ceil((tonumber(target) or 0) - 0.0001))
end

local function addHeader(ftable, text)
	local row = ftable:addRow(false, Helper.headerRowProperties)
	row[1]:setColSpan(3):createText(text, Helper.headerRowCenteredProperties)
	return row
end

local function addText(ftable, text, properties)
	local row = ftable:addRow(false, {})
	row[1]:setColSpan(3):createText(text, properties or { wordwrap = true })
	return row
end

local function addPair(ftable, label, value)
	local row = ftable:addRow(false, {})
	row[1]:createText(label)
	row[2]:setColSpan(2):createText(value, { halign = "right" })
	return row
end

-- Map Hub (tyran_map_hub), if installed, shows this tab as one of its pages instead of an own icon
local PAGE_ID = "xenon_crisis_tracker"
local page

local function hub()
	return (type(TyranMapHub) == "table") and TyranMapHub or nil
end

local function refreshIfShown()
	local menu = mapMenu
	if not menu then
		return
	end
	local h = hub()
	if (h and h.isActive(PAGE_ID)) or (menu.infoFrame and menu.infoTableMode == MODE) then
		pcall(menu.refreshInfoFrame)
	end
end

-- Left bar entry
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
	table.insert(config.leftBar, { spacing = true, condition = function () return getPhase(getData()) > 0 end })
	table.insert(config.leftBar, {
		name = "Xenon Crisis",
		icon = getIcon(),
		mode = MODE,
		helpOverlayID = "map_sidebar_xct_crisis",
		helpOverlayText = "Xenon Crisis",
		condition = function () return getPhase(getData()) > 0 end,
	})
end

-- Tab content
local renderTab

-- Draws the tab into frame. ctx.y / ctx.connectionRow are set by Map Hub; the own tab uses the defaults.
local function renderPage(menu, frame, ctx)
	ctx = ctx or {}
	local now = getElapsedTime()
	if now - state.lastRequest > REFRESH_REQUEST_INTERVAL then
		state.lastRequest = now
		AddUITriggeredEvent(SCREEN, "refresh")
	end

	local ftable = frame:addTable(3, { tabOrder = 1, y = ctx.y or 0 })
	local ok, err = xpcall(function () renderTab(menu, ftable, ctx) end, function (e) return tostring(e) end)
	if not ok then
		DebugError("Xenon Crisis Tracker: error while drawing the tab: " .. tostring(err))
		pcall(function ()
			local row = ftable:addRow(false, {})
			row[1]:setColSpan(3):createText("Xenon Crisis Tracker: the tab could not be drawn. Details are in the debug log.", { wordwrap = true, color = Color["text_error"] })
		end)
	end
end

local function createInfoFrame_on_menu_infoTableMode(frame)
	if mapMenu.infoTableMode ~= MODE then
		return
	end
	renderPage(mapMenu, frame, { y = 0, connectionRow = 2 })
end

renderTab = function (menu, ftable, ctx)
	ctx = ctx or {}
	local data = getData()
	local phase = getPhase(data)

	pcall(function ()
		if not ctx.hub and menu.playerinfotable then
			menu.playerinfotable:addConnection(1, 2, true)
		end
		ftable:addConnection(ctx.connectionRow or 2, 2)
	end)
	ftable:setColWidthPercent(2, 20)
	ftable:setColWidthPercent(3, 26)

	local row = ftable:addRow(false, Helper.headerRowProperties)
	row.properties.fixed = true
	row[1]:setColSpan(3):createText("Xenon Crisis", Helper.headerRowCenteredProperties)

	if phase == 0 then
		addText(ftable, "No Xenon crisis is active.", { color = Color["text_inactive"] })
		return
	end

	local early = tonumber(data[7]) == 1
	local phaseText = PHASE_TEXT[phase] or ""
	if early and phase >= 2 then
		phaseText = phaseText .. " You chose to end the crisis early."
	end
	addText(ftable, phaseText, { wordwrap = true })

	if phase == 1 then
		return
	end

	-- Progress
	local history = (type(data[4]) == "table") and data[4] or {}
	local started = #history
	local final = finalIndex(data[3])
	local running = 0
	for _, entry in ipairs(history) do
		if (tonumber(entry[3]) or 0) > 0 then
			running = running + 1
		end
	end

	addHeader(ftable, "Progress")
	addPair(ftable, "Invasions started", tostring(started))
	addPair(ftable, "In progress", tostring(running))
	addPair(ftable, "Final invasion", "#" .. final)
	if phase == 2 then
		addPair(ftable, "Still to come (incl. final)", tostring(math.max(0, final - started)))
	end

	-- Next invasion
	local nextIsFinal = tonumber(data[8]) == 1
	if phase == 2 then
		addHeader(ftable, "Next invasion: #" .. (started + 1) .. (nextIsFinal and " (final)" or ""))
		local predState = tonumber(data[6]) or 0
		if predState == 2 then
			addText(ftable, "Unpredictable", { color = Color["text_warning"], mouseOverText = "All sectors with your property have already been invaded. The game will pick another sector." })
		elseif predState == 1 then
			for _, p in ipairs((type(data[5]) == "table") and data[5] or {}) do
				local prow = ftable:addRow(false, {})
				prow[1]:setColSpan(2):createText(tostring(p[1]))
				prow[3]:createText(string.format("%.0f%%", tonumber(p[2]) or 0), { halign = "right" })
			end
			local other = tonumber(data[9]) or 0
			if other >= 0.5 then
				local orow = ftable:addRow(false, {})
				orow[1]:setColSpan(2):createText("Other sectors", { color = Color["text_inactive"] })
				orow[3]:createText(string.format("%.0f%%", other), { halign = "right", color = Color["text_inactive"] })
			end
			addText(ftable, "Based on where your ships and stations are right now. Moving them changes the odds.", { wordwrap = true, color = Color["text_inactive"] })
		end
	end

	-- Past invasions
	if started > 0 then
		addHeader(ftable, "Invasions")
		for i, entry in ipairs(history) do
			local status = tonumber(entry[3]) or 0
			local name = "#" .. i .. "  " .. tostring(entry[1])
			if tonumber(entry[4]) == 1 then
				name = name .. " (final)"
			end
			local hrow = ftable:addRow(false, {})
			hrow[1]:createText(name, (status > 0) and { color = Color["text_warning"] } or {})
			hrow[2]:createText(formatOffset(entry[2]), { halign = "right" })
			hrow[3]:createText(STATUS_TEXT[status] or "", { halign = "right" })
		end
		addText(ftable, "Times are measured from the start of the first invasion.", { color = Color["text_inactive"] })
	end

	-- Actions
	if phase >= 2 and phase <= 3 then
		local startState = tonumber(data[10]) or 0
		local active = tonumber(data[11]) or running
		local maxConcurrent = tonumber(data[12]) or 4

		addHeader(ftable, "Actions")

		-- Start the next invasion now
		local startEnabled = (phase == 2) and (startState ~= 1) and (active < maxConcurrent)
		local startLabel = "Start invasion #" .. (started + 1) .. " now" .. (nextIsFinal and " (final)" or "")
		local startReason
		if phase == 3 then
			startReason = "The final invasion has already started."
		elseif startState == 1 then
			startReason = "Starting an invasion..."
		elseif active >= maxConcurrent then
			startReason = "The maximum of " .. maxConcurrent .. " invasions at the same time has been reached."
		else
			startReason = "The game picks the sector as usual (see the likely targets). The Xenon fleet appears there after 30-60 seconds, Boso announces it, and it then flies in. Invasions running: " .. active .. " of " .. maxConcurrent .. "."
		end

		-- End the crisis with the next invasion
		local endEnabled = (phase == 2) and (not nextIsFinal)
		local endReason
		if phase == 3 then
			endReason = "The final invasion is already under way."
		elseif nextIsFinal then
			endReason = early and "The crisis is already set to end with the next invasion." or "The next invasion is already the final one."
		else
			endReason = "The next invasion becomes the final one. When it ends, the CPU ship hunt begins."
		end

		if (state.confirm == "start" and not startEnabled) or (state.confirm == "end" and not endEnabled) then
			state.confirm = false
		end

		if state.confirm then
			local question, event
			if state.confirm == "start" then
				question = "Start invasion #" .. (started + 1) .. (nextIsFinal and ", the final invasion," or "") .. " now?"
				event = "start_next"
			else
				question = "End the crisis with invasion #" .. (started + 1) .. "? This cannot be undone."
				event = "end_next"
			end
			addText(ftable, question, { wordwrap = true, color = Color["text_warning"] })
			local brow = ftable:addRow(true, {})
			brow[1]:createButton({}):setText("Confirm", { halign = "center" })
			brow[1].handlers.onClick = function ()
				state.confirm = false
				AddUITriggeredEvent(SCREEN, event)
				menu.refreshInfoFrame()
				return true
			end
			brow[2]:setColSpan(2):createButton({}):setText("Cancel", { halign = "center" })
			brow[2].handlers.onClick = function ()
				state.confirm = false
				menu.refreshInfoFrame()
				return true
			end
		else
			local srow = ftable:addRow(true, {})
			srow[1]:setColSpan(3):createButton({ active = startEnabled, mouseOverText = startReason }):setText(startLabel, { halign = "center" })
			srow[1].handlers.onClick = function ()
				state.confirm = "start"
				menu.refreshInfoFrame()
				return true
			end
			if startState == 1 then
				addText(ftable, "Starting an invasion...", { color = Color["text_inactive"] })
			elseif startState == 2 then
				addText(ftable, "The last start request had no effect. See the readme (Troubleshooting).", { wordwrap = true, color = Color["text_error"] })
			elseif not startEnabled then
				addText(ftable, startReason, { wordwrap = true, color = Color["text_inactive"] })
			else
				addText(ftable, "Invasions running: " .. active .. " of " .. maxConcurrent .. ".", { color = Color["text_inactive"] })
			end

			local erow = ftable:addRow(true, {})
			erow[1]:setColSpan(3):createButton({ active = endEnabled, mouseOverText = endReason }):setText("End crisis with next invasion", { halign = "center" })
			erow[1].handlers.onClick = function ()
				state.confirm = "end"
				menu.refreshInfoFrame()
				return true
			end
			if not endEnabled then
				addText(ftable, endReason, { wordwrap = true, color = Color["text_inactive"] })
			end
		end
	end
end

local function onDataUpdated()
	refreshIfShown()
end

page = {
	id = PAGE_ID,
	name = "Xenon Crisis",
	icon = ICON,
	fallbackIcon = FALLBACK_ICON,
	condition = function () return getPhase(getData()) > 0 end,
	render = renderPage,
}

function ModLua.init()
	mapMenu = Helper.getMenu("MapMenu")
	local h = hub()
	if h then
		h.registerPage(page)
	end
	mapMenu.registerCallback("createSideBar_on_start", createSideBar_on_start)
	mapMenu.registerCallback("createInfoFrame_on_menu_infoTableMode", createInfoFrame_on_menu_infoTableMode)
	RegisterEvent("XCT_Crisis.updated", onDataUpdated)
end

ModLua.init()
