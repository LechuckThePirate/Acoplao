local ADDON, ns = ...
local L = ns.L

function ns.Print(text)
    print("|cff33ff99Acoplao:|r " .. tostring(text))
end

function ns.Version()
    if C_AddOns and C_AddOns.GetAddOnMetadata then return C_AddOns.GetAddOnMetadata(ADDON, "Version") end
    return GetAddOnMetadata(ADDON, "Version")
end

function ns.Reset()
    ns.ResetSettings()
    ns.ApplySettings()
    ns.Launchers_Update()
    ns.Prefs_Refresh()
end

function ns.SetMode(mode)
    ns.db.mode = mode
    if mode == "dock" then ns.db.style = "bar" end -- the edges are only for the bar
    ns.ApplySettings()
    ns.Launchers_Update()
    ns.Dock_Preview()
    ns.Prefs_Refresh()
end

-- Only the bar can live on an edge: any other style changes to the floating mode.
function ns.SetStyle(style)
    ns.db.style = style
    ns.SetMode(style == "bar" and ns.db.mode or "float")
end

-- Bindings.xml
function Acoplao_Key(state)
    if ns.db then ns.Dock_Key(state == "down") end
end
BINDING_NAME_ACOPLAO_OPEN = L["Open the icons (hold)"]

-- Addons that do the same job: with both on, they would fight over the buttons.
local RIVALS = { "MinimapButtonButton", "MBB", "MinimapButtonBag", "MinimapButtonFrame" }

local function warnAboutRivals()
    if not (C_AddOns and C_AddOns.IsAddOnLoaded) then return end
    for _, name in ipairs(RIVALS) do
        if C_AddOns.IsAddOnLoaded(name) then
            ns.Print(L["%s is also gathering the minimap buttons. Disable one of the two."]:format(name))
        end
    end
end

-- Several requests in a row become one scan.
local scanPending = false
local function scanSoon(delay)
    if scanPending then return end
    scanPending = true
    C_Timer.After(delay, function()
        scanPending = false
        ns.Dock_Scan()
        ns.Prefs_Refresh()
    end)
end

local started = false
local function start()
    started = true
    ns.Dock_Init()
    ns.Launchers_Init()
    ns.Dock_Scan()
    -- some addons create their button a while after login
    for _, delay in ipairs({ 1, 3, 8 }) do C_Timer.After(delay, ns.Dock_Scan) end
    C_Timer.After(4, function()
        ns.Print(L["%d buttons in the dock. /acoplao opens the preferences."]:format(ns.Dock_Count()))
        warnAboutRivals()
    end)
    local lib = LibStub and LibStub("LibDBIcon-1.0", true)
    if lib and lib.RegisterCallback then
        lib.RegisterCallback(ns, "LibDBIcon_IconCreated", function() scanSoon(0.1) end)
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 == ADDON then
            ns.InitSettings()
        elseif started then
            scanSoon(1)
        end
    elseif event == "PLAYER_ENTERING_WORLD" and not started then
        start()
    end
end)

local commands = {
    prefs = function() ns.Prefs_Toggle() end,
    lock = function() ns.db.locked = true ns.Prefs_Refresh() end,
    unlock = function() ns.db.locked = false ns.Prefs_Refresh() end,
    reset = ns.Reset,
    mode = function() ns.SetMode(ns.db.mode == "dock" and "float" or "dock") end,
    style = function(name)
        for _, style in ipairs(ns.STYLES) do
            if style == name:lower() then return ns.SetStyle(style) end
        end
        ns.Print(L["Styles: %s"]:format(table.concat(ns.STYLES, ", ")))
    end,
    minimap = function()
        ns.db.minimapButton = not ns.db.minimapButton
        ns.Launchers_Update()
        ns.Prefs_Refresh()
    end,
    scan = function() ns.Dock_Scan() ns.Prefs_Refresh() end,
    list = function()
        for _, item in ipairs(ns.Dock_Known()) do
            ns.Print(("%s (%s): %s"):format(item.label, item.name, item.included and L["in the dock"] or L["on the minimap"]))
        end
    end,
    add = function(name)
        if not ns.Finder_ByName(name) then return ns.Print(L["There is no button called %s."]:format(name)) end
        ns.db.extra[name] = true
        ns.Dock_SetIncluded(name, true)
        ns.Prefs_Refresh()
    end,
    remove = function(name)
        ns.Dock_SetIncluded(name, false)
        ns.db.extra[name] = nil
        ns.Prefs_Refresh()
    end,
    version = function() ns.Print(ns.Version()) end,
}
commands[""] = commands.prefs

SLASH_ACOPLAO1 = "/acoplao"
SLASH_ACOPLAO2 = "/acop"
SlashCmdList.ACOPLAO = function(msg)
    if not started then return end
    local command, rest = strtrim(msg or ""):match("^(%S*)%s*(.-)$")
    local run = commands[command:lower()]
    if not run or ((command == "add" or command == "remove") and rest == "") then
        return ns.Print(L["Usage: /acoplao [prefs|mode|style|minimap|lock|unlock|reset|scan|list|add <frame>|remove <frame>|version]"])
    end
    run(rest)
end
