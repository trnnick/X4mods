--[[
    Standoff Attack - queue mode bridge.

    When "Attack at Standoff" is chosen in the right-click menu, the MD callback asks this
    file how the order should be queued, and gets the same answer vanilla's interact menu
    would use for its own orders:
      clear    - remove other orders first (game option "clear order queue by default",
                 inverted by the queue modifier key)
      priority - insert as a priority order (priority modifier key)
    The key logic below is taken from vanilla menu_interactmenu.lua (onUpdate), which
    computes menu.clearOtherOrders and menu.priorityOrderMode the same way. With a gamepad,
    vanilla uses hotkey states we cannot read, so the defaults are used.
]]

local ffi = require("ffi")
local C = ffi.C
ffi.cdef[[
    const char* GetOrderQueueOption(void);
    bool IsControlPressed(void);
    bool IsShiftPressed(void);
]]

local function getQueueMode()
    local clearByDefault = ffi.string(C.GetOrderQueueOption()) == "clear"
    local clear = clearByDefault
    local priority = false
    if GetControllerInfo() ~= "gamepad" then
        if Helper and Helper.useShiftToQueueOrders then
            priority = C.IsControlPressed()
            if clearByDefault then
                clear = not C.IsShiftPressed()
            else
                clear = C.IsShiftPressed()
            end
        else
            priority = C.IsShiftPressed()
            if clearByDefault then
                clear = not C.IsControlPressed()
            else
                clear = C.IsControlPressed()
            end
        end
    end
    return clear, priority
end

local function onQuery(_, request)
    local clear, priority = getQueueMode()
    AddUITriggeredEvent("StandoffAttack", "QueueMode", {
        clear = clear and 1 or 0,
        priority = priority and 1 or 0,
        request = request,
    })
end

local function init()
    RegisterEvent("StandoffAttack.QueryQueueMode", onQuery)
end

-- SirNukes' Lua loader runs registered init functions once the game has loaded.
if Register_OnLoad_Init then
    Register_OnLoad_Init(init, "extensions.tyran_standoff_attack.ui.standoff_queue")
else
    init()
end
