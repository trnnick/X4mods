-- Astrid Order: map left-bar tab (requires kuertee's UI Extensions and HUD)
-- Order an Astrid for delivery to a chosen station. All game changes are made by md/astrid_order.xml;
-- the tab only reads the player's blackboard and sends events.
-- If Map Hub (tyran_map_hub) is installed, the tab becomes a page of the hub instead of its own icon.

local ffi = require("ffi")
local C = ffi.C
pcall(ffi.cdef, "typedef uint64_t UniverseID;")
pcall(ffi.cdef, "bool IsIconValid(const char* iconid);")
pcall(ffi.cdef, "UniverseID GetPlayerID(void);")

local MODE = "astrid_order"
local SCREEN = "AstridOrder"
local PAGE_ID = "astrid_order"
local ICON = "tyran_astrid_order_icon"         -- libraries/icons.xml
local FALLBACK_ICON = "mapst_ol_ship_m"

local ModLua = {}
local mapMenu
local page

local state = {
	selected = nil,        -- index into the station list
	listVersion = nil,     -- list version the selection belongs to
	confirming = false,    -- order button pressed once, waiting for confirmation
	refreshed = false,     -- station list requested since the map was opened
	dropdownOpen = false,  -- while open, redraws are held back (a redraw closes the dropdown)
	pendingRedraw = false, -- a redraw was held back while the dropdown was open
}

-- Data from md/astrid_order.xml ---------------------------------------------------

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

local function formatMoney(amount)
	local ok, text = pcall(ConvertMoneyString, amount, false, true, 0, true)
	return (ok and text or tostring(amount)) .. " Cr"
end

local function playerMoney()
	local ok, money = pcall(GetPlayerMoney)
	return ok and tonumber(money) or nil
end

-- The station list is rebuilt once each time the map is opened, and on the Refresh button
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
	if state.dropdownOpen then
		state.pendingRedraw = true
		return
	end
	if isShown() then
		pcall(mapMenu.refreshInfoFrame)
	end
end

-- The map redraws its info panel every 5 seconds unless menu.noupdate is set (menu_map.lua onUpdate);
-- a redraw closes an open dropdown. Vanilla sets noupdate in onDropDownActivated, we do the same.
local function setDropdownOpen(open)
	state.dropdownOpen = open
	if mapMenu then
		mapMenu.noupdate = open
	end
	if (not open) and state.pendingRedraw then
		state.pendingRedraw = false
		refreshIfShown()
	end
end

local function getIcon()
	local ok, valid = pcall(function () return C.IsIconValid(ICON) end)
	return (ok and valid) and ICON or FALLBACK_ICON
end

-- Drawing -----------------------------------------------------------------------

local NUM_COLS = 2

local function addHeader(ftable, text)
	local row = ftable:addRow(false, Helper.headerRowProperties)
	row[1]:setColSpan(NUM_COLS):createText(text, Helper.headerRowCenteredProperties)
end

local function addText(ftable, text, properties)
	local row = ftable:addRow(false, {})
	row[1]:setColSpan(NUM_COLS):createText(text, properties or { wordwrap = true })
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
	ftable:setColWidthPercent(1, 35)

	local ok, err = xpcall(function ()
		requestRefresh(false)

		local price = tonumber(blackboard("$AstridOrder_Price")) or 500000000
		local names = asList(blackboard("$AstridOrder_StationNames"))
		local version = blackboard("$AstridOrder_ListVersion")
		local status = asList(blackboard("$AstridOrder_Status"))
		local money = playerMoney()

		-- A new station list invalidates the selection
		if version ~= state.listVersion then
			state.listVersion = version
			state.selected = nil
			state.confirming = false
		end

		addHeader(ftable, "Order an Astrid")
		addText(ftable, "Your Astrid is built at the wharf closest to the station you choose (never one of your own) and is then flown there by a courier pilot. When it arrives, the courier contacts you to hand it over. The ship comes with its own Astrid equipment and high-grade gear elsewhere, but without crew.", { wordwrap = true })
		addText(ftable, "The ship travels unprotected and the courier will call for help if attacked. If it is destroyed before the handover, the payment is lost.", { wordwrap = true, color = Color["text_warning"] })

		local prow = ftable:addRow(false, {})
		prow[1]:createText("Price")
		prow[2]:createText(formatMoney(price), { halign = "right" })
		if money then
			local mrow = ftable:addRow(false, {})
			mrow[1]:createText("Your money")
			mrow[2]:createText(formatMoney(money), { halign = "right", color = (money >= price) and Color["text_normal"] or Color["text_error"] })
		end

		-- Station choice
		local srow = ftable:addRow(true, {})
		srow[1]:createText("Deliver to")
		if #names == 0 then
			srow[2]:createText(version and "You have no station with a medium dock" or "Loading stations...", { color = Color["text_inactive"] })
		else
			local options = {}
			for i, name in ipairs(names) do
				table.insert(options, { id = tostring(i), text = tostring(name), icon = "", displayremoveoption = false })
			end
			srow[2]:createDropDown(options, {
				startOption = state.selected and tostring(state.selected) or "",
				textOverride = (not state.selected) and "Choose a station" or nil,
				height = Helper.standardTextHeight,
				mouseOverText = "Your own stations that have a medium dock.",
			})
			srow[2].handlers.onDropDownActivated = function ()
				setDropdownOpen(true)
			end
			srow[2].handlers.onDropDownDeactivated = function ()
				setDropdownOpen(false)
			end
			srow[2].handlers.onDropDownConfirmed = function (_, id)
				state.selected = tonumber(id)
				state.confirming = false
				state.pendingRedraw = false
				setDropdownOpen(false)
				refreshIfShown()
				return true
			end
		end

		-- Order button (two clicks: order, then confirm)
		local canAfford = (money == nil) or (money >= price)
		local active = (state.selected ~= nil) and canAfford
		local label = state.confirming and ("Confirm: pay " .. formatMoney(price)) or "Order Astrid"
		local mouseover
		if not canAfford then
			mouseover = "You do not have enough money."
		elseif not state.selected then
			mouseover = "Choose a station first."
		else
			mouseover = state.confirming and "Click again to place the order. The money is taken now." or "Order an Astrid for delivery to the chosen station."
		end
		local brow = ftable:addRow(true, {})
		brow[1]:setColSpan(NUM_COLS):createButton({ active = active, mouseOverText = mouseover }):setText(label, { halign = "center" })
		brow[1].handlers.onClick = function ()
			if not state.confirming then
				state.confirming = true
			else
				state.confirming = false
				AddUITriggeredEvent(SCREEN, "order", state.selected)
			end
			refreshIfShown()
			return true
		end

		-- Orders
		addHeader(ftable, "Orders")
		if #status == 0 then
			addText(ftable, "No orders yet.", { color = Color["text_inactive"] })
		else
			for _, line in ipairs(status) do
				addText(ftable, tostring(line), { wordwrap = true })
			end
		end

		local rrow = ftable:addRow(true, {})
		rrow[1]:setColSpan(NUM_COLS):createButton({ mouseOverText = "Rebuild the station list now." }):setText("Refresh stations", { halign = "center" })
		rrow[1].handlers.onClick = function ()
			requestRefresh(true)
			return true
		end
	end, function (e) return tostring(e) end)

	if not ok then
		DebugError("Astrid Order: error while drawing the tab: " .. tostring(err))
		pcall(function ()
			addText(ftable, "Astrid Order: the tab could not be drawn. Details are in the debug log.", { wordwrap = true, color = Color["text_error"] })
		end)
	end
end

local function onCleanup()
	state.confirming = false
	state.refreshed = false
	state.pendingRedraw = false
	if state.dropdownOpen then
		setDropdownOpen(false)
	end
end

page = {
	id = PAGE_ID,
	name = "Astrid Order",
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
		name = "Astrid Order",
		icon = getIcon(),
		mode = MODE,
		helpOverlayID = "map_sidebar_astrid_order",
		helpOverlayText = "Astrid Order",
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
		DebugError("Astrid Order: Helper is not loaded yet. The addon name in ui.xml must sort after 'ego_detailmonitorhelper'.")
		return
	end
	mapMenu = Helper.getMenu("MapMenu")
	if not (mapMenu and mapMenu.registerCallback) then
		DebugError("Astrid Order: MapMenu callbacks not found. Is kuertee UI Extensions installed and enabled?")
		return
	end
	local h = hub()
	if h then
		h.registerPage(page)
	end
	mapMenu.registerCallback("createSideBar_on_start", createSideBar_on_start, "astrid_order")
	mapMenu.registerCallback("createInfoFrame_on_menu_infoTableMode", createInfoFrame_on_menu_infoTableMode, "astrid_order")
	-- Also when Map Hub is installed (it calls onCleanup too; running it twice is harmless)
	mapMenu.registerCallback("on_menu_cleanup", onCleanup, "astrid_order")
	RegisterEvent("AstridOrder.updated", refreshIfShown)
end

ModLua.init()
