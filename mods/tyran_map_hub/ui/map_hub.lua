-- Map Hub: one map left-bar icon for several mods, with a row of sub-tabs (requires kuertee's UI Extensions and HUD)
--
-- Other mods add a page with:
--   TyranMapHub.registerPage{
--     id = "unique_id",                 -- required
--     name = "Shown on the sub-tab",    -- required
--     render = function (menu, frame, ctx) end,  -- required; add one table at y = ctx.y,
--                                       -- and connect it with table:addConnection(ctx.connectionRow, 2)
--     condition = function () return true end,   -- optional; page hidden while false
--     onCleanup = function () end,      -- optional; called when the map closes
--     order = 100,                      -- optional; lower comes first, then by name
--     icon = "icon_id",                 -- optional; the sub-tab shows this icon (name as tooltip)
--     fallbackIcon = "icon_id",         -- optional; used if icon is not valid; with neither, the name is shown
--   }
--   TyranMapHub.isActive(id)            -- true while the map shows that page
--
-- A mod should check for TyranMapHub when the left bar is built (createSideBar_on_start) and only
-- add its own icon when the hub is missing. registerPage can be called again; it replaces the page.

local ffi = require("ffi")
local C = ffi.C
pcall(ffi.cdef, "bool IsIconValid(const char* iconid);")

local MODE = "map_hub"
local ICON = "tyran_map_hub_icon"          -- libraries/icons.xml
local FALLBACK_ICON = "mapst_information"

local ModLua = {}
local mapMenu
local pages = {}      -- id -> page
local selected = nil  -- id of the chosen page
local panelVisible = false

local Hub = {}

function Hub.registerPage(page)
	if type(page) ~= "table" or type(page.id) ~= "string" or type(page.render) ~= "function" then
		DebugError("Map Hub: registerPage needs a table with id (string) and render (function)")
		return false
	end
	pages[page.id] = page
	return true
end

-- Tabs follow the layout of the map's own object-list category tabs (menu_map.lua):
-- square buttons the size of the left bar, on a dark row, unselected tabs with a title background.
local ICON_SCALE = 0.72   -- icon size relative to the tab; the rest is the margin
local function tabSize()
	return Helper.scaleX(Helper.sidebarWidth)
end

local function iconValid(id)
	if type(id) ~= "string" or id == "" then
		return false
	end
	local ok, valid = pcall(function () return C.IsIconValid(id) end)
	return ok and valid
end

-- The page's icon, else its fallback icon, else nil (the tab then shows the name)
local function pageIcon(page)
	if iconValid(page.icon) then
		return page.icon
	elseif iconValid(page.fallbackIcon) then
		return page.fallbackIcon
	end
	return nil
end

local function isVisible(page)
	if type(page.condition) ~= "function" then
		return true
	end
	local ok, result = pcall(page.condition)
	return ok and result and true or false
end

local function visiblePages()
	local list = {}
	for _, page in pairs(pages) do
		if isVisible(page) then
			table.insert(list, page)
		end
	end
	table.sort(list, function (a, b)
		local oa, ob = a.order or 100, b.order or 100
		if oa ~= ob then
			return oa < ob
		end
		return tostring(a.name) < tostring(b.name)
	end)
	return list
end

local function currentPage(list)
	for _, page in ipairs(list) do
		if page.id == selected then
			return page
		end
	end
	return list[1]
end

function Hub.isActive(id)
	if not (panelVisible and mapMenu and mapMenu.infoFrame and mapMenu.infoTableMode == MODE) then
		return false
	end
	local page = currentPage(visiblePages())
	return page ~= nil and page.id == id
end

TyranMapHub = Hub

-- Left bar -------------------------------------------------------------------------

local function anyPageVisible()
	for _, page in pairs(pages) do
		if isVisible(page) then
			return true
		end
	end
	return false
end

local function createSideBar_on_start(config)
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
	table.insert(config.leftBar, { spacing = true, condition = anyPageVisible })
	table.insert(config.leftBar, {
		name = "Map Hub",
		icon = icon,
		mode = MODE,
		helpOverlayID = "map_sidebar_map_hub",
		helpOverlayText = "Map Hub",
		condition = anyPageVisible,
	})
end

-- Panel ----------------------------------------------------------------------------

local function drawError(frame, y, text)
	pcall(function ()
		local etable = frame:addTable(1, { tabOrder = 2, y = y })
		local row = etable:addRow(false, {})
		row[1]:createText(text, { wordwrap = true, color = Color["text_error"] })
	end)
end

local function createInfoFrame_on_menu_infoTableMode(frame)
	if mapMenu.infoTableMode ~= MODE then
		panelVisible = false
		return
	end
	panelVisible = true

	local list = visiblePages()
	local page = currentPage(list)
	if page then
		selected = page.id
	end

	-- Sub-tab row
	-- When every page has an icon, the tabs are square, left-aligned, and an empty column fills the rest.
	-- Otherwise (some page shows its name) the tabs share the full width as before.
	local icons, compact = {}, (#list > 0)
	for i, p in ipairs(list) do
		icons[i] = pageIcon(p)
		if not icons[i] then
			compact = false
		end
	end
	local numCols = math.max(1, #list) + (compact and 1 or 0)
	local tabs = frame:addTable(numCols, { tabOrder = 1 })
	local size = tabSize()
	if compact then
		for i = 1, #list do
			tabs:setColWidth(i, size, false)
		end
	end
	pcall(function ()
		if mapMenu.playerinfotable then
			mapMenu.playerinfotable:addConnection(1, 2, true)
		end
		tabs:addConnection(2, 2)
	end)

	if #list == 0 then
		local row = tabs:addRow(false, {})
		row[1]:createText("No pages to show.", { color = Color["text_inactive"] })
		return
	end

	local row = compact and tabs:addRow(true, { fixed = true, bgColor = Color["frame_background_black"], borderBelow = false }) or tabs:addRow(true, {})
	if compact then
		row[1]:setBackgroundColSpan(numCols)
	end
	for i, p in ipairs(list) do
		local isSelected = (p.id == selected)
		if isSelected then
			-- The table's selection cursor defaults to column 1 and would highlight the first tab
			tabs:setSelectedCol(i)
		end
		local props = { mouseOverText = p.name }
		if compact then
			props = { mouseOverText = p.name, height = size, width = size, x = 0, y = Helper.standardContainerOffset, scaling = false, bgColor = Color["row_title_background"] }
		end
		if isSelected then
			props.bgColor = Color["row_background_selected"]
		end
		local button = row[i]:createButton(props)
		local icon = icons[i]
		if icon then
			-- Centred with a margin; the button (and its highlight) is the full square
			local isz = math.floor(size * ICON_SCALE)
			local off = math.floor((size - isz) / 2)
			button:setIcon(icon, { width = isz, height = isz, x = off, y = off, scaling = false, color = Color["icon_normal"] })
		else
			button:setText(p.name, { halign = "center" })
		end
		row[i].handlers.onClick = function ()
			if selected ~= p.id then
				selected = p.id
				mapMenu.refreshInfoFrame()
			end
			return true
		end
	end
	if compact then
		-- Empty filler column; also gives the row its height including the top/bottom offset
		row[numCols]:createText(" ", { minRowHeight = size + 2 * Helper.standardContainerOffset, scaling = false })
	end

	-- Selected page below the tabs
	local y = tabs:getFullHeight() + Helper.borderSize
	local ok, err = xpcall(function ()
		page.render(mapMenu, frame, { y = y, connectionRow = 3, hub = true })
	end, function (e) return tostring(e) end)
	if not ok then
		DebugError("Map Hub: error while drawing page '" .. tostring(page.id) .. "': " .. tostring(err))
		drawError(frame, y, "Map Hub: the page '" .. tostring(page.name) .. "' could not be drawn. Details are in the debug log.")
	end
end

local function onMenuCleanup()
	panelVisible = false
	for _, page in pairs(pages) do
		if type(page.onCleanup) == "function" then
			local ok, err = pcall(page.onCleanup)
			if not ok then
				DebugError("Map Hub: onCleanup of page '" .. tostring(page.id) .. "' failed: " .. tostring(err))
			end
		end
	end
end

function ModLua.init()
	mapMenu = Helper.getMenu("MapMenu")
	if not (mapMenu and mapMenu.registerCallback) then
		DebugError("Map Hub: MapMenu callbacks not found. Is kuertee UI Extensions installed and enabled?")
		return
	end
	mapMenu.registerCallback("createSideBar_on_start", createSideBar_on_start, "map_hub")
	mapMenu.registerCallback("createInfoFrame_on_menu_infoTableMode", createInfoFrame_on_menu_infoTableMode, "map_hub")
	mapMenu.registerCallback("on_menu_cleanup", onMenuCleanup, "map_hub")
end

ModLua.init()
