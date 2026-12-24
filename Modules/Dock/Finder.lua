local _, ns = ...

-- Tells addon buttons from everything else that lives on the minimap: Blizzard's own buttons and the map pins of
-- Questie, TomTom, HandyNotes...

local PINS = { "^HandyNotes", "^TomTom", "^TTMinimap", "^HereBeDragons", "^Questie", "^GatherMate", "^[Pp]in", "^ZGV" }

local function isUsable(frame)
    if type(frame) ~= "table" or not frame.IsObjectType then return false end
    if frame.IsForbidden and frame:IsForbidden() then return false end
    -- a protected frame would make the dock protected: it couldn't be animated in combat
    return frame:IsObjectType("Frame") and not frame:IsProtected()
end

function ns.Finder_IsAddonButton(frame)
    if not isUsable(frame) then return false end
    local name = frame:GetName()
    if type(name) ~= "string" or name:find("^Acoplao") then return false end -- our own launcher opens the bar
    if name:find("^LibDBIcon10_") then return true end
    if issecurevariable(_G, name) then return false end -- Blizzard's
    if name:find("%d$") then return false end -- numbered frames are pins
    for _, pattern in ipairs(PINS) do
        if name:find(pattern) then return false end
    end
    local lower = name:lower()
    if frame:IsObjectType("Button") then return lower:find("minimap", 1, true) ~= nil end
    return lower:find("minimapbutton", 1, true) ~= nil or lower:find("minimapicon", 1, true) ~= nil
end

-- A frame by its global name, for the ones added by hand.
function ns.Finder_ByName(name)
    local frame = _G[name]
    return isUsable(frame) and frame or nil
end

-- { [name] = button } with every addon button on the minimap right now. Those another addon has already taken from
-- the minimap are no longer its children, so they are left alone.
function ns.Finder_Scan()
    local found = {}
    for _, parent in ipairs({ Minimap or false, MinimapBackdrop or false, MinimapCluster or false }) do
        if parent then
            for _, child in ipairs({ parent:GetChildren() }) do
                if ns.Finder_IsAddonButton(child) then found[child:GetName()] = child end
            end
        end
    end
    for name in pairs(ns.db.extra) do
        found[name] = found[name] or ns.Finder_ByName(name)
    end
    return found
end

-- "LibDBIcon10_Questie" and "QuestieMinimapButton" -> "Questie"
function ns.Finder_Label(name)
    local label = name:gsub("^LibDBIcon10_", ""):gsub("BarButton$", ""):gsub("[-_ ]?[Mm]ini[Mm]ap.*$", "")
    return label ~= "" and label or name
end
