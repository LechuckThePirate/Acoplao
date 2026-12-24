local _, ns = ...

-- Account-wide settings: ns.db is AcoplaoDB itself, with the missing keys filled in.
ns.DEFAULTS = {
    mode = "float",       -- "float": opens from its icon; "dock": on an edge of the screen
    style = "bar",        -- floating mode: one of ns.STYLES (Styles.lua)
    edge = "TOP",         -- dock mode: TOP, BOTTOM, LEFT or RIGHT
    edgePos = 0.5,        -- dock mode: center of the bar along the edge, 0..1 (from the left or from the bottom)
    pinned = false,       -- dock mode: always in view
    minimapButton = true, -- Acoplao's own
    minimapAngle = 225,
    floatIcon = false,    -- floating mode: a second icon, anywhere on the screen
    size = 36,            -- icon side at rest
    magnify = 1.8,        -- how much the icon under the mouse grows
    gap = 6,              -- space between icons
    opacity = 0.55,       -- bar background
    closeDelay = 0.8,     -- seconds the bar stays open after the mouse leaves
    square = true,        -- rounded-square icons without the minimap ring
    bounce = true,
    sounds = true,
    locked = false,
    showHidden = false,   -- also the buttons their own addon hides
    ownButton = false,    -- Acoplao's own button in the bar, for the preferences
    order = {},           -- button names, left to right
    excluded = {},        -- [button name] = true: stays on the minimap
    extra = {},           -- [frame name] = true: added by hand
    -- iconPos = { x, y }: the loose icon, from the center of the screen
}

local KEEP = { order = true, excluded = true, extra = true }
local EDGES = { TOP = true, BOTTOM = true, LEFT = true, RIGHT = true }

local function copy(value)
    if type(value) ~= "table" then return value end
    local t = {}
    for k, v in pairs(value) do t[k] = copy(v) end
    return t
end

function ns.InitSettings()
    AcoplaoDB = AcoplaoDB or {}
    ns.db = AcoplaoDB
    for key, value in pairs(ns.DEFAULTS) do
        if type(ns.db[key]) ~= type(value) then ns.db[key] = copy(value) end
    end
    if not EDGES[ns.db.edge] then ns.db.edge = "TOP" end
    if ns.db.style == "ring" then ns.db.style = "minimap" end -- its first name
    local valid = false
    for _, style in ipairs(ns.STYLES) do valid = valid or style == ns.db.style end
    if not valid or ns.db.mode == "dock" then ns.db.style = "bar" end
end

-- Look, mode and positions back to the defaults; the order and the chosen buttons stay.
function ns.ResetSettings()
    for key, value in pairs(ns.DEFAULTS) do
        if not KEEP[key] then ns.db[key] = value end
    end
    ns.db.iconPos = nil
end
