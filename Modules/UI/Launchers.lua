local ADDON, ns = ...
local L = ns.L

-- What opens the floating bar with the mouse over it: Acoplao's minimap button and, if wanted, a loose icon anywhere
-- on the screen. In dock mode only the minimap button is left, and it shows where the bar is.
local ICONS = "Interface\\AddOns\\" .. ADDON .. "\\Icons\\"
local minimapButton, looseIcon

local function placeMinimapButton()
    local angle = math.rad(ns.db.minimapAngle)
    local radius = Minimap:GetWidth() / 2 + 5
    minimapButton:ClearAllPoints()
    minimapButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function onDragUpdate()
    local mx, my = Minimap:GetCenter()
    if not mx then return end
    local scale = Minimap:GetEffectiveScale()
    local cx, cy = GetCursorPosition()
    ns.db.minimapAngle = math.deg((math.atan2 or math.atan)(cy / scale - my, cx / scale - mx))
    placeMinimapButton()
end

local function onEnter(self)
    ns.Dock_Open(self)
    if ns.db.mode ~= "dock" then return end -- the bar opens there: a tooltip would cover it
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("Acoplao!!")
    GameTooltip:AddLine(L["Click: preferences"], 1, 1, 1)
    GameTooltip:AddLine(L["Drag: move"], 0.7, 0.7, 0.7)
    GameTooltip:Show()
end

local function setUp(button)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetScript("OnClick", function()
        GameTooltip:Hide()
        ns.Prefs_Toggle()
    end)
    button:SetScript("OnEnter", onEnter)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function createMinimapButton()
    local button = CreateFrame("Button", "AcoplaoMinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:SetHighlightTexture(136477) -- Interface\Minimap\UI-Minimap-ZoomButton-Highlight

    local background = button:CreateTexture(nil, "BACKGROUND")
    background:SetSize(20, 20)
    background:SetPoint("TOPLEFT", 6, -5)
    background:SetTexture(136467) -- Interface\Minimap\UI-Minimap-Background
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(21, 21)
    icon:SetPoint("TOPLEFT", 5, -4)
    icon:SetTexture(ICONS .. "Minimap")
    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetSize(50, 50)
    border:SetPoint("TOPLEFT")
    border:SetTexture(136430) -- Interface\Minimap\MiniMap-TrackingBorder

    setUp(button)
    button:SetScript("OnDragStart", function(self)
        GameTooltip:Hide()
        self:SetScript("OnUpdate", onDragUpdate)
    end)
    button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    return button
end

local function placeLooseIcon()
    local pos = ns.db.iconPos or { x = 0, y = 200 }
    looseIcon:ClearAllPoints()
    looseIcon:SetPoint("CENTER", UIParent, "CENTER", pos.x, pos.y)
end

local function createLooseIcon()
    local button = CreateFrame("Button", "AcoplaoLooseIcon", UIParent)
    button:SetSize(36, 36)
    button:SetFrameStrata("MEDIUM")
    button:SetMovable(true)
    button:SetClampedToScreen(true)
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints(button)
    icon:SetTexture(ICONS .. "Acoplao")
    setUp(button)
    button:SetScript("OnDragStart", function(self)
        if not ns.db.locked then self:StartMoving() end
    end)
    button:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local x, y = self:GetCenter()
        local cx, cy = UIParent:GetCenter()
        ns.db.iconPos = { x = x - cx, y = y - cy }
        placeLooseIcon()
        ns.Dock_Refresh()
    end)
    return button
end

-- The one that goes in the bar with the ownButton setting; the bar takes it and places it like any other.
function ns.CreateBarButton()
    local button = CreateFrame("Button", "AcoplaoBarButton", UIParent)
    button:SetSize(31, 31)
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetSize(31, 31)
    button.icon:SetPoint("CENTER", button, "CENTER", 0, 0)
    button.icon:SetTexture(ICONS .. "Acoplao")
    setUp(button)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("Acoplao!!")
        GameTooltip:AddLine(L["Click: preferences"], 1, 1, 1)
        GameTooltip:Show()
    end)
    return button
end

-- After Dock_Init, and whenever the mode or the icons wanted change.
function ns.Launchers_Update()
    if minimapButton then
        placeMinimapButton()
        minimapButton:SetShown(ns.db.minimapButton)
    end
    -- without the minimap button, the loose icon is the only way to open the floating bar
    local onMinimap = minimapButton ~= nil and ns.db.minimapButton
    local loose = ns.db.mode == "float" and (ns.db.floatIcon or not onMinimap)
    if loose and not looseIcon then looseIcon = createLooseIcon() end
    if looseIcon then
        placeLooseIcon()
        looseIcon:SetShown(loose)
    end
    ns.Dock_SetLauncher(loose and looseIcon or minimapButton)
end

function ns.Launchers_Init()
    if Minimap and not minimapButton then minimapButton = createMinimapButton() end
    ns.Launchers_Update()
end
