-- Simulation of the game's API for the tests (busted or test/busted.lua). It covers what the addon uses: frames are
-- objects that accept any method; Set* stores its arguments, Get* returns what was stored, Create* creates children.
-- Compatible with Lua 5.1 (the game's version and CI's).

WowMock = {}
local unpackArgs = unpack or table.unpack -- luacheck: ignore 143

local methods = {}

local function fire(self, name, ...)
    local script = self._scripts[name]
    if script then script(self, ...) end
    for _, hook in ipairs(self._hooks[name] or {}) do hook(self, ...) end
end
WowMock.Fire = fire

function methods:RegisterEvent(event) self._events = self._events or {}; self._events[event] = true end
function methods:SetScript(name, f) self._scripts[name] = f end
function methods:GetScript(name) return self._scripts[name] end
function methods:HookScript(name, f) self._hooks[name] = self._hooks[name] or {}; table.insert(self._hooks[name], f) end
function methods:Show() local was = self._shown; self._shown = true; if not was then fire(self, "OnShow") end end
function methods:Hide() local was = self._shown; self._shown = false; if was then fire(self, "OnHide") end end
function methods:SetShown(v)
    local was = self._shown
    self._shown = v and true or false
    if was ~= self._shown then fire(self, v and "OnShow" or "OnHide") end
end
function methods:IsShown() return self._shown end
function methods:GetName() return self._name end
function methods:GetParent() return self._parent end
function methods:SetParent(p) self._parent = p end
function methods:GetChildren()
    local list = {}
    for _, f in ipairs(WowMock.frames) do if f._parent == self and not f._region then list[#list + 1] = f end end
    return unpackArgs(list)
end
function methods:GetRegions()
    local list = {}
    for _, f in ipairs(WowMock.frames) do if f._parent == self and f._region then list[#list + 1] = f end end
    return unpackArgs(list)
end
function methods:IsObjectType(kind) return self._kind == kind or (kind == "Frame" and not self._region) end
function methods:IsProtected() return self._protected == true end
function methods:SetSize(w, h) self._w, self._h = w, h end
function methods:SetWidth(w) self._w = w end
function methods:SetHeight(h) self._h = h end
function methods:GetWidth() return self._w or 0 end
function methods:GetHeight() return self._h or 0 end
function methods:SetPoint(...) self._points = self._points or {}; table.insert(self._points, { ... }) end
function methods:ClearAllPoints() self._points = {} end
function methods:GetPoint(i) local p = self._points and self._points[i or 1]; if p then return unpackArgs(p) end end
function methods:GetNumPoints() return self._points and #self._points or 0 end
function methods:SetScale(s) self._scale = s end
function methods:GetScale() return self._scale or 1 end
function methods:GetEffectiveScale() return 1 end
function methods:SetAlpha(a) self._alpha = a end
function methods:GetAlpha() return self._alpha or 1 end
function methods:SetChecked(v) self._checked = v and true or false end
function methods:GetChecked() return self._checked end
function methods:SetText(s) self._text = s end
function methods:GetText() return self._text end
function methods:SetValue(v) self._value = v; fire(self, "OnValueChanged", v) end
function methods:AddMaskTexture(m) self._mask = m end
function methods:RemoveMaskTexture() self._mask = nil end
function methods:SetOwner(o) self._owner = o end
function methods:GetOwner() return self._owner end
function methods:GetTexCoord() return unpackArgs(self._coords or { 0, 0, 0, 1, 1, 0, 1, 1 }) end
function methods:SetFixedFrameStrata(v) self._fixedStrata = v end
function methods:HasFixedFrameStrata() return self._fixedStrata == true end
function methods:SetFixedFrameLevel(v) self._fixedLevel = v end
function methods:HasFixedFrameLevel() return self._fixedLevel == true end
function methods:SetFrameStrata(v) if not self._fixedStrata then self._strata = v end end
function methods:GetFrameStrata() return self._strata or "MEDIUM" end
function methods:SetFrameLevel(v) if not self._fixedLevel then self._level = v end end
function methods:GetFrameLevel() return self._level or 1 end
function methods:EnableMouse(v) self._mouse = v and true or false end
function methods:IsMouseEnabled() return self._mouse end
function methods:IsVisible() return self._shown and (not self._parent or self._parent:IsVisible()) end
-- positions: solved from the first anchor, for unscaled frames
local function fraction(point)
    return point:find("LEFT") and 0 or point:find("RIGHT") and 1 or 0.5, point:find("BOTTOM") and 0 or point:find("TOP") and 1 or 0.5
end
function methods:GetLeft()
    if self == UIParent then return 0, 0 end
    local p = self._points and self._points[1]
    if not p or type(p[2]) ~= "table" then return nil end
    local left, bottom = p[2]:GetLeft(), p[2]:GetBottom()
    if not left then return nil end
    local fx, fy = fraction(p[1])
    local rx, ry = fraction(p[3])
    return left + rx * p[2]:GetWidth() + p[4] - fx * self:GetWidth(), bottom + ry * p[2]:GetHeight() + p[5] - fy * self:GetHeight()
end
function methods:GetBottom() return (select(2, self:GetLeft())) end
function methods:GetRight() local x = self:GetLeft(); return x and x + self:GetWidth() end
function methods:GetCenter()
    local x, y = self:GetLeft()
    if x then return x + self:GetWidth() / 2, y + self:GetHeight() / 2 end
end
function methods:IsMouseOver()
    local x, y = self:GetLeft()
    local cx, cy = WowMock.cursor[1], WowMock.cursor[2]
    return x ~= nil and cx >= x and cx <= x + self:GetWidth() and cy >= y and cy <= y + self:GetHeight()
end

local REGIONS = { Texture = true, MaskTexture = true, FontString = true }
local VERBS = { "Set", "Get", "Is", "Enable", "Register", "Start", "Stop", "Add", "Create", "Lock", "Unlock" }

local function methodFor(_, key)
    if methods[key] then return methods[key] end
    if type(key) ~= "string" then return nil end
    for _, verb in ipairs(VERBS) do
        if key:find("^" .. verb .. "%u") then
            if verb == "Create" then return function(owner) return WowMock.NewFrame(key:sub(7), nil, owner) end end
            if verb == "Set" then return function(owner, ...) owner._set[key] = { ... } end end
            if verb == "Get" then
                return function(owner)
                    local value = owner._set["S" .. key:sub(2)]
                    if value then return unpackArgs(value) end
                end
            end
            if verb == "Is" then return function() return false end end
            return function() end
        end
    end
end

function WowMock.NewFrame(kind, name, parent)
    local f = setmetatable({ _kind = kind, _name = name, _parent = parent, _region = REGIONS[kind], _scripts = {}, _hooks = {},
        _set = {}, _shown = true, _mouse = kind == "Button" }, { __index = methodFor })
    table.insert(WowMock.frames, f)
    if name then _G[name] = f end
    return f
end
CreateFrame = function(kind, name, parent) return WowMock.NewFrame(kind, name, parent) end

-- An addon's minimap button as LibDBIcon and the hand-made ones build it: icon, ring and backing.
function WowMock.AddButton(name, kind)
    local b = CreateFrame(kind or "Button", name, Minimap)
    b:SetSize(31, 31)
    b:SetPoint("CENTER", Minimap, "CENTER", 80, 0)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    local function region(texture, size)
        local t = b:CreateTexture()
        t:SetTexture(texture)
        t:SetSize(size, size)
        t:SetPoint("TOPLEFT", b, "TOPLEFT", 6, -5)
        return t
    end
    b.testBacking, b.testIcon, b.testRing = region(136467, 20), region("Interface\\AddOns\\X\\Icon", 17), region(136430, 53)
    return b
end

-- Lets the time pass for the frames with an OnUpdate.
function WowMock.Run(seconds)
    for _ = 1, math.floor(seconds / 0.02 + 0.5) do
        WowMock.time = WowMock.time + 0.02
        for _, f in ipairs(WowMock.frames) do
            if f._shown and f._scripts.OnUpdate then f._scripts.OnUpdate(f, 0.02) end
        end
    end
end

function WowMock.Reset()
    for _, f in ipairs(WowMock.frames or {}) do if f._name then _G[f._name] = nil end end
    WowMock.frames, WowMock.printed = {}, {}
    WowMock.time, WowMock.locale = 100, "enUS"
    WowMock.cursor = { 0, 0 }
    WowMock.mouseDown, WowMock.shift = false, false
    WowMock.sounds = {}
    WowMock.secure = {}
    WowMock.loaded = {}
    WowMock.NewFrame("Frame", "UIParent"):SetSize(1600, 900)
    local minimap = WowMock.NewFrame("Frame", "Minimap", UIParent)
    minimap:SetSize(140, 140)
    minimap:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -20, -20)
    WowMock.NewFrame("GameTooltip", "GameTooltip", UIParent):Hide()
    SlashCmdList, UISpecialFrames = {}, {}
end

C_Timer = { After = function(_, f) f() end }
C_AddOns = {
    GetAddOnMetadata = function(_, key) return key == "Version" and "0.0.0-test" or nil end,
    IsAddOnLoaded = function(name) return WowMock.loaded[name] == true end,
}
GetCursorPosition = function() return WowMock.cursor[1], WowMock.cursor[2] end
GetLocale = function() return WowMock.locale end
PlaySoundFile = function(file) table.insert(WowMock.sounds, file) end
GetTime = function() return WowMock.time end
IsMouseButtonDown = function() return WowMock.mouseDown end
IsShiftKeyDown = function() return WowMock.shift end
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
issecurevariable = function(_, name) return WowMock.secure[name] == true end
hooksecurefunc = function(object, name, hook)
    local original = object[name]
    rawset(object, name, function(...)
        original(...)
        hook(...)
    end)
end
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
print = function(...)
    local parts = {}
    for i = 1, select("#", ...) do parts[i] = tostring((select(i, ...))) end
    table.insert(WowMock.printed, table.concat(parts, " "))
end

WowMock.Reset()
