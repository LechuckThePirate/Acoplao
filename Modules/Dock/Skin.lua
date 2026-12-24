local ADDON, ns = ...

-- The Mac look of a button: its icon fills a rounded square, without the minimap ring. What is changed is saved and
-- Skin_Remove puts it back. A button whose icon can't be told apart keeps its own look.

local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
local RING = { [136430] = true, ["interface\\minimap\\minimap-trackingborder"] = true }
local BACKING = { [136467] = true, ["interface\\minimap\\ui-minimap-background"] = true }

-- Share of the picture that is left in view: enough for the corners of a round icon to fall outside the rounded square.
local VISIBLE = 0.82

local parts = setmetatable({}, { __mode = "k" }) -- [button] = { mask =, tile =, gloss = }, created once
local skinned = setmetatable({}, { __mode = "k" }) -- [button] = what to restore

local function isTexture(region)
    return type(region) == "table" and region.IsObjectType ~= nil and region:IsObjectType("Texture")
end

local function isFile(region, files)
    local file = region:GetTexture()
    if type(file) == "string" then file = file:lower():gsub("/", "\\"):gsub("%.blp$", "") end
    return file ~= nil and files[file] == true
end

-- The icon, and the regions to hide: ring, backing and the round glow.
local function inspect(button)
    local icon = isTexture(button.icon) and button.icon or isTexture(button.Icon) and button.Icon or nil
    local own = parts[button] or {}
    local ignore = {}
    for _, get in ipairs({ "GetHighlightTexture", "GetPushedTexture", "GetDisabledTexture" }) do
        local region = button[get] and button[get](button)
        if region then ignore[region] = get end
    end
    local hide, candidates = {}, {}
    for _, region in ipairs({ button:GetRegions() }) do
        if isTexture(region) and region ~= own.tile and region ~= own.gloss and region ~= icon then
            if ignore[region] then
                if ignore[region] == "GetHighlightTexture" then hide[#hide + 1] = region end
            elseif region == button.border or region == button.background or isFile(region, RING) or isFile(region, BACKING) then
                hide[#hide + 1] = region
            elseif region:IsShown() and region:GetTexture() then
                candidates[#candidates + 1] = region
            end
        end
    end
    if not icon and #candidates == 1 then icon = candidates[1] end
    return icon, hide
end

local function savePoints(region)
    local points = {}
    for i = 1, region:GetNumPoints() do points[i] = { region:GetPoint(i) } end
    return points
end

local function restorePoints(region, points)
    region:ClearAllPoints()
    for _, p in ipairs(points) do region:SetPoint(p[1], p[2], p[3], p[4], p[5]) end
end
ns.SavePoints, ns.RestorePoints = savePoints, restorePoints

-- How much bigger than the button the icon has to be. A picture already cropped with SetTexCoord needs less; one
-- that shows a small piece of a bigger file (an atlas) is left whole.
local function zoomFor(icon)
    local left, _, _, _, right = icon:GetTexCoord()
    local span = left and right and math.abs(right - left) or 1
    if span < 0.7 then return 1 end
    return math.max(1, span / VISIBLE)
end

local function createParts(button)
    local mask = button:CreateMaskTexture()
    mask:SetTexture(MEDIA .. "Mask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(button)
    local tile = button:CreateTexture(nil, "BACKGROUND", nil, -8)
    tile:SetTexture(MEDIA .. "Tile")
    tile:SetAllPoints(button)
    local gloss = button:CreateTexture(nil, "OVERLAY", nil, 7)
    gloss:SetTexture(MEDIA .. "Gloss")
    gloss:SetAllPoints(button)
    parts[button] = { mask = mask, tile = tile, gloss = gloss }
    return parts[button]
end

function ns.Skin_Apply(button)
    if skinned[button] then return true end
    local icon, hide = inspect(button)
    if not icon then return false end

    local saved = { icon = icon, width = icon:GetWidth(), height = icon:GetHeight(), points = savePoints(icon), alphas = {} }
    skinned[button] = saved
    for _, region in ipairs(hide) do
        saved.alphas[region] = region:GetAlpha()
        region:SetAlpha(0)
    end

    local own = parts[button] or createParts(button)
    own.tile:Show()
    own.gloss:Show()
    icon:AddMaskTexture(own.mask)
    icon:ClearAllPoints()
    icon:SetPoint("CENTER", button, "CENTER", 0, 0)
    local side = math.max(button:GetWidth(), button:GetHeight()) * zoomFor(icon)
    icon:SetSize(side, side)
    return true
end

function ns.Skin_Remove(button)
    local saved = skinned[button]
    if not saved then return end
    skinned[button] = nil
    for region, alpha in pairs(saved.alphas) do region:SetAlpha(alpha) end
    local own = parts[button]
    own.tile:Hide()
    own.gloss:Hide()
    saved.icon:RemoveMaskTexture(own.mask)
    saved.icon:SetSize(saved.width, saved.height)
    restorePoints(saved.icon, saved.points)
end
