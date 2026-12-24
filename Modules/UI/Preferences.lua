local _, ns = ...
local L = ns.L

-- The preferences window. Everything applies as it is changed, with the dock in view.
local WIDTH, COLUMNS, ROW = 460, 3, 24
local window
local controls = {}     -- their refresh functions
local buttonChecks = {} -- the checkboxes of the button list, reused

local function createText(parent, size, text)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(STANDARD_TEXT_FONT, size, "")
    fs:SetText(text or "")
    return fs
end

local function createCheckbox(parent, text, onClick)
    local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    check:SetSize(22, 22)
    check.label = createText(check, 12, text)
    check.label:SetPoint("LEFT", check, "RIGHT", 2, 0)
    check:SetScript("OnClick", function(self) onClick(self:GetChecked() and true or false, self) end)
    return check
end

local function addSetting(key, text, x, y)
    local check = createCheckbox(window, text, function(on)
        ns.db[key] = on
        ns.ApplySettings()
        ns.Launchers_Update()
        ns.Prefs_Refresh()
    end)
    check:SetPoint("TOPLEFT", x, y)
    controls[#controls + 1] = function() check:SetChecked(ns.db[key]) end
end

-- step: the value moves in multiples of it. format: how it is written next to the label.
local function addSlider(key, text, y, low, high, step, format)
    local label = createText(window, 12, text)
    label:SetPoint("TOPLEFT", 20, y)
    local value = createText(window, 12)
    value:SetPoint("TOPRIGHT", -20, y)

    local slider = CreateFrame("Slider", nil, window)
    slider:SetOrientation("HORIZONTAL")
    slider:SetSize(190, 16)
    slider:SetPoint("TOPRIGHT", -70, y + 2)
    local track = slider:CreateTexture(nil, "BACKGROUND")
    track:SetColorTexture(1, 1, 1, 0.18)
    track:SetHeight(4)
    track:SetPoint("LEFT")
    track:SetPoint("RIGHT")
    slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    slider:SetMinMaxValues(low, high)
    slider:SetValueStep(step)
    slider:SetObeyStepOnDrag(true)
    slider:SetScript("OnValueChanged", function(_, raw)
        local new = math.floor(raw / step + 0.5) * step
        value:SetText(format(new))
        if math.abs(new - ns.db[key]) > step / 10 then
            ns.db[key] = new
            ns.Dock_Preview()
            ns.ApplySettings()
        end
    end)
    controls[#controls + 1] = function()
        slider:SetValue(ns.db[key])
        value:SetText(format(ns.db[key]))
    end
end

local function createButton(text, onClick)
    local button = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
    button:SetSize(120, 22)
    button:SetText(text)
    button:SetScript("OnClick", onClick)
    return button
end

local LIST_TOP = -376

local function refreshButtonList()
    local list = ns.Dock_Known()
    for i, item in ipairs(list) do
        local check = buttonChecks[i]
        if not check then
            check = createCheckbox(window, "", function(on, self) ns.Dock_SetIncluded(self.name, on) end)
            check:SetPoint("TOPLEFT", 18 + (i - 1) % COLUMNS * (WIDTH - 36) / COLUMNS, LIST_TOP - math.floor((i - 1) / COLUMNS) * ROW)
            check.label:SetWidth((WIDTH - 36) / COLUMNS - 28)
            check.label:SetJustifyH("LEFT")
            check.label:SetWordWrap(false)
            check:SetScript("OnEnter", function(self)
                if not self.hiddenByAddon then return end
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(L["Hidden by its addon"])
                GameTooltip:Show()
            end)
            check:SetScript("OnLeave", function() GameTooltip:Hide() end)
            buttonChecks[i] = check
        end
        check.name = item.name
        check.label:SetText(item.label)
        check:SetChecked(item.included)
        check.hiddenByAddon = item.hidden
        local shade = item.hidden and not ns.db.showHidden and 0.5 or 1 -- grey: it isn't in the bar
        check.label:SetTextColor(shade, shade, shade)
        check:Show()
    end
    for i = #list + 1, #buttonChecks do buttonChecks[i]:Hide() end
    window:SetHeight(-LIST_TOP + math.ceil(#list / COLUMNS) * ROW + 52)
end

function ns.Prefs_Refresh()
    if not window or not window:IsShown() then return end
    for _, update in ipairs(controls) do update() end
    refreshButtonList()
end

local NEXT_EDGE = { TOP = "RIGHT", RIGHT = "BOTTOM", BOTTOM = "LEFT", LEFT = "TOP" }
local EDGE_TEXT = { TOP = L["Edge: top"], RIGHT = L["Edge: right"], BOTTOM = L["Edge: bottom"], LEFT = L["Edge: left"] }

local STYLE_TEXT = { bar = L["Bar"], radial = L["Radial"], fan = L["Fan"], chest = L["Chest"], minimap = L["Minimap"], portal = L["Portal"] }

local function build()
    window = CreateFrame("Frame", "AcoplaoPreferences", UIParent, "BackdropTemplate")
    window:Hide()
    window:SetSize(WIDTH, 360)
    window:SetPoint("CENTER")
    window:SetFrameStrata("DIALOG")
    window:SetClampedToScreen(true)
    window:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    window:SetBackdropColor(0.11, 0.12, 0.14, 0.96)
    window:SetBackdropBorderColor(0.55, 0.57, 0.62, 1)
    window:SetMovable(true)
    window:EnableMouse(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", window.StopMovingOrSizing)
    window:SetScript("OnShow", ns.Prefs_Refresh)
    table.insert(_G.UISpecialFrames or {}, "AcoplaoPreferences") -- Escape closes it

    createText(window, 16, "Acoplao!!"):SetPoint("TOP", 0, -14)

    local function percent(v) return ("%d%%"):format(math.floor(v * 100 + 0.5)) end
    local function pixels(v) return ("%d"):format(v) end
    local mode = createButton("", function() ns.SetMode(ns.db.mode == "dock" and "float" or "dock") end)
    mode:SetSize(196, 24)
    mode:SetPoint("TOPLEFT", 18, -40)
    local edge = createButton("", function()
        ns.db.edge = NEXT_EDGE[ns.db.edge]
        ns.SetMode("dock")
    end)
    edge:SetSize(196, 24)
    edge:SetPoint("TOPRIGHT", -18, -40)
    controls[#controls + 1] = function()
        local dock = ns.db.mode == "dock"
        mode:SetText(dock and L["Mode: dockbar"] or L["Mode: floating bar"])
        edge:SetText(EDGE_TEXT[ns.db.edge])
        edge:SetShown(dock)
    end

    createText(window, 12, L["Style"]):SetPoint("TOPLEFT", 20, -78)
    for i, style in ipairs(ns.STYLES) do
        local button = createButton(STYLE_TEXT[style], function() ns.SetStyle(style) end)
        button:SetSize(62, 22)
        button:SetPoint("TOPLEFT", 72 + (i - 1) * 62.4, -73)
        controls[#controls + 1] = function()
            if ns.db.style == style then button:LockHighlight() else button:UnlockHighlight() end
            button:SetAlpha(ns.db.style == style and 1 or 0.6)
        end
    end

    addSlider("size", L["Icon size"], -110, 20, 64, 2, pixels)
    addSlider("magnify", L["Magnification"], -136, 1, 3, 0.1, percent)
    addSlider("gap", L["Spacing"], -162, 0, 20, 1, pixels)
    addSlider("opacity", L["Background opacity"], -188, 0, 1, 0.05, percent)
    addSlider("closeDelay", L["Closing delay"], -214, 0.1, 3, 0.1, function(v) return ("%.1f s"):format(v) end)

    addSetting("square", L["Mac-style square icons"], 18, -244)
    addSetting("bounce", L["Bounce when clicked"], 18, -268)
    addSetting("locked", L["Lock position and order"], 18, -292)
    addSetting("sounds", L["Sounds"], 18, -316)
    addSetting("minimapButton", L["Icon on the minimap"], 228, -244)

    addSetting("floatIcon", L["Floating addon icon"], 228, -268)
    addSetting("pinned", L["Always in view (dockbar)"], 228, -292)

    local title = createText(window, 13, L["Buttons in the bar"])
    title:SetPoint("TOPLEFT", 20, LIST_TOP + 22)
    title:SetTextColor(1, 0.82, 0)
    addSetting("showHidden", L["Show hidden"], 160, LIST_TOP + 26)
    addSetting("ownButton", L["Include Acoplao!!"], 292, LIST_TOP + 26)

    createButton(L["Reset"], function()
        ns.Reset()
    end):SetPoint("BOTTOMLEFT", 18, 16)
    createButton(L["Close"], function() window:Hide() end):SetPoint("BOTTOMRIGHT", -18, 16)
end

function ns.Prefs_IsShown()
    return window ~= nil and window:IsShown()
end

function ns.Prefs_Toggle()
    if not window then build() end
    window:SetShown(not window:IsShown())
end
