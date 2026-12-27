local ADDON, ns = ...
local L = ns.L

-- The bar: takes the addon buttons off the minimap, lines them up on a plate and magnifies them under the mouse.
-- The buttons are the addons' own ones (clicks, tooltips and menus keep working); here they are only re-parented,
-- scaled and placed, and ns.Dock_SetIncluded(name, false) gives one back to the minimap as it was.
--
-- Two modes (ns.db.mode):
--   "float": opens next to its launcher (Launchers.lua) with the mouse over it; closes on a click or when the mouse leaves.
--            Its icons are laid out in one of several styles (ns.db.style): the bar, or a shape from Styles.lua.
--   "dock":  lives on an edge of the screen, slid out of view behind a small tab; vertical on the left and right.
--
-- A closed bar is transparent and lets the mouse through, but its buttons are never hidden: an addon's menu usually
-- closes when the button it hangs from is hidden.

local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
local STRATA, PLATE_LEVEL, BUTTON_LEVEL = "HIGH", 2, 8
local EASING = 14          -- how fast the magnification and the opening come and go
local BOUNCE_TIME = 0.6    -- seconds
local CLICK_DELAY = 0.3    -- the floating bar closes this long after a click, which lets the bounce be seen
local PREVIEW_TIME = 1.5   -- how long a setting being changed keeps the bar in view
local TOOLTIP_DELAY = 0.5  -- the plate's tooltip waits: crossing the gap between two icons must not flash it
local MARGIN = 4           -- dock mode: from the edge of the screen to the bar
local TRIGGER = 8          -- dock mode: thickness of the strip of the edge that opens the bar
local TAB_LENGTH, TAB_THICKNESS = 70, 5
local LAUNCHER_GAP = 4
local LIFTED = 1.6         -- size of the icon being dragged
local DIMMED = 0.45        -- opacity of the others meanwhile
local POP_TIME, POP_PUFFS = 0.4, 9
local OPEN_TIME, SHUT_TIME = 0.45, 0.2 -- seconds; the styles other than the bar
local HOVER_REACH = 1.2    -- the same: icons from the mouse that the magnification reaches
local DRAG_DISTANCE = 5    -- how far the mouse has to move with the button pressed to start dragging

local holder, plate, driver, trigger
local entries = {}         -- [button] = what is needed to place it and to give it back
local row = {}             -- the visible entries, left to right (or top to bottom)
local known = {}           -- [button name] = true: every button seen this session, in the bar or not
local hooked = setmetatable({}, { __mode = "k" })
local geometry = {}        -- the last Layout_Compute
local options = {}         -- its options, rebuilt by refresh()
local shape = {}           -- the last Style_Compute, with its origin in shape.ox, shape.oy (from the holder's corner)
local mouse, amount = 0, 0 -- where the magnification is centered, and how much of it is applied (0..1)
local mouseX, mouseY = 0, 0 -- the same for a shape, from its origin
local spin, spinTarget = 0, 0 -- ring: how far the wheel has turned it, in pixels
local raised               -- shape: the entry under the mouse, above the others
local held = false         -- the key is down
local cursorAnchor         -- what the bar opens next to with the key: a point where the mouse was
local opened, openness = false, 0 -- whether the bar has to be open, and how open it is right now (0..1)
local insideAt, previewUntil = -math.huge, 0
local clicked = false      -- floating: a click has closed it, even with the mouse still over it
local launcher             -- floating: the frame it opens next to
local dragging, moving
local outside = false      -- the dragged icon is far enough from the bar: dropping it there takes it out
-- A drag is detected here (button pressed + mouse moved) and not only with OnDragStart, which didn't get to the icons in
-- the game. sawDown: IsMouseButtonDown has said "yes" during this press, so its "no" means that it was released.
local slotUnderMouse       -- to tick when the mouse goes to another icon
local pressed, pressX, pressY
local sawDown = false
local plateSince           -- when the mouse entered the bare plate, until its tooltip is shown
local placing, forcing = false, false

---------------------------------------------------------------------------------------------------
-- Placing
---------------------------------------------------------------------------------------------------

local function play(sound)
    if ns.db.sounds then PlaySoundFile(MEDIA .. sound .. ".ogg", "SFX") end
end

local function isDock() return ns.db.mode == "dock" end
local function isBar() return isDock() or ns.db.style == "bar" end
local function isVertical() return isDock() and (ns.db.edge == "LEFT" or ns.db.edge == "RIGHT") end

-- The side the icons rest on; they grow towards the opposite one.
local function baseSide()
    if isDock() then return ns.db.edge end
    local _, y = holder:GetCenter()
    return y ~= nil and y < UIParent:GetHeight() / 2 and "BOTTOM" or "TOP"
end

local function thickness() return options.size + 2 * options.pad end

local function placeEntry(entry)
    if not entry.scale then return end
    placing = true
    entry.button:SetScale(entry.scale)
    entry.button:ClearAllPoints()
    entry.button:SetPoint("CENTER", holder, "BOTTOMLEFT", entry.x / entry.scale, entry.y / entry.scale)
    placing = false
end

-- How far the bar is slid out of the screen.
local function slide()
    return isDock() and (1 - openness) * (thickness() + MARGIN) or 0
end

-- Where everything is on the screen, for Style_Compute.
local function surroundings()
    local screen = UIParent:GetEffectiveScale()
    local c = { width = UIParent:GetWidth(), height = UIParent:GetHeight(), half = 0, pointer = launcher == cursorAnchor }
    c.x, c.y = c.width / 2, c.height / 2
    local x, y
    if launcher then x, y = launcher:GetCenter() end
    if x then
        local scale = launcher:GetEffectiveScale() / screen
        c.x, c.y, c.half = x * scale, y * scale, launcher:GetWidth() * scale / 2
    end
    c.mapX, c.mapY, c.mapRadius = c.x, c.y, 70
    if Minimap then x, y = Minimap:GetCenter() end
    if Minimap and x then
        local scale = Minimap:GetEffectiveScale() / screen
        c.mapX, c.mapY, c.mapRadius = x * scale, y * scale, Minimap:GetWidth() * scale / 2
    end
    return c
end

local function computeShape()
    options.spin = spin
    ns.Style_Compute(ns.db.style, #row, options, surroundings(), shape)
    shape.ox, shape.oy = -shape.left, -shape.bottom
end

local function placeHolder()
    holder:ClearAllPoints()
    if not isBar() then
        return holder:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", shape.x + shape.left, shape.y + shape.bottom)
    end
    if not isDock() then
        if not launcher then return holder:SetPoint("CENTER", UIParent, "CENTER", 0, 0) end
        local x = launcher:GetCenter()
        local scale = launcher:GetEffectiveScale() / UIParent:GetEffectiveScale()
        if x and x * scale > UIParent:GetWidth() / 2 then
            holder:SetPoint("RIGHT", launcher, "LEFT", -LAUNCHER_GAP, 0)
        else
            holder:SetPoint("LEFT", launcher, "RIGHT", LAUNCHER_GAP, 0)
        end
        return
    end
    local edge, inset = ns.db.edge, MARGIN - slide()
    local vertical = isVertical()
    local room = vertical and UIParent:GetHeight() or UIParent:GetWidth()
    local half = ns.Layout_RestWidth(#row, options) / 2
    local along = math.max(half, math.min(room - half, ns.db.edgePos * room))
    if edge == "TOP" then holder:SetPoint("TOP", UIParent, "TOPLEFT", along, -inset)
    elseif edge == "BOTTOM" then holder:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", along, inset)
    elseif edge == "LEFT" then holder:SetPoint("LEFT", UIParent, "BOTTOMLEFT", inset, along)
    else holder:SetPoint("RIGHT", UIParent, "BOTTOMRIGHT", -inset, along) end
    trigger:ClearAllPoints()
    trigger.tab:ClearAllPoints()
    trigger.tab:SetPoint(edge, trigger, edge, 0, 0)
    if vertical then
        trigger:SetPoint(edge, UIParent, "BOTTOM" .. edge, 0, along)
        trigger:SetSize(TRIGGER, half * 2)
        trigger.tab:SetSize(TAB_THICKNESS, TAB_LENGTH)
    else
        trigger:SetPoint(edge, UIParent, edge .. "LEFT", along, 0)
        trigger:SetSize(half * 2, TRIGGER)
        trigger.tab:SetSize(TAB_LENGTH, TAB_THICKNESS)
    end
end

local function cursorOnScreen()
    local scale = UIParent:GetEffectiveScale()
    local x, y = GetCursorPosition()
    return x / scale, y / scale
end

-- The dragged icon leaves the row and goes with the mouse, bigger than any other; a frame marks the place where it would
-- drop. entry.free: 1 while it is dragged, and down to 0 as it goes back to its place.
local function lift(entry, x, y, side)
    if entry == dragging then
        local left, bottom = holder:GetLeft(), holder:GetBottom()
        if left and bottom then
            local cx, cy = cursorOnScreen()
            entry.liftX, entry.liftY = cx - left, cy - bottom
        end
        entry.free = 1
        plate.slot:ClearAllPoints()
        plate.slot:SetPoint("CENTER", holder, "BOTTOMLEFT", x, y)
        plate.slot:SetSize(side, side)
    end
    if not entry.free or not entry.liftX then return x, y, side end
    local free = entry.free
    return x + (entry.liftX - x) * free, y + (entry.liftY - y) * free, side + (options.size * LIFTED - side) * free
end

local function setMouse(entry)
    if not entry.saved.mouse then return end
    entry.catches = opened and entry ~= dragging and (entry.fade or 1) > 0.5
    entry.button:EnableMouse(entry.catches)
end

local function layoutShape()
    local style, n, now = ns.db.style, #row, GetTime()
    for i, entry in ipairs(row) do
        local slot = shape[i]
        local x, y, side = ns.Style_Path(style, shape, options, slot, ns.Style_Progress(i, n, openness))
        local distance = math.sqrt((slot.x - mouseX) ^ 2 + (slot.y - mouseY) ^ 2) / (options.size + options.gap)
        local near = distance < HOVER_REACH and (1 + math.cos(math.pi * distance / HOVER_REACH)) / 2 * amount or 0
        if style == "portal" then y = y + math.sin(now * 1.7 + i * 1.3) * 3 * openness * (1 - near) end
        if entry.bounceStart then
            y = y + ns.Layout_Bounce((now - entry.bounceStart) / BOUNCE_TIME) * options.size
        end
        side = options.size * side * (1 + (options.magnify - 1) * near)
        entry.x, entry.y, side = lift(entry, shape.ox + x, shape.oy + y, side)
        entry.scale = math.max(side, 0.5) / math.max(entry.width, entry.height, 1)
        placeEntry(entry)
        entry.fade = entry == dragging and 1 or slot.alpha
        entry.button:SetAlpha(entry.fade * (dragging and entry ~= dragging and DIMMED or 1))
        if entry.catches ~= (opened and entry ~= dragging and entry.fade > 0.5) then setMouse(entry) end
    end
    local art = plate.art
    if style == "chest" then
        art:SetTexture(MEDIA .. (openness > 0.12 and "ChestOpen" or "ChestClosed"))
    elseif style == "portal" then
        art:SetRotation(-now * 0.9)
    end
    if shape.art > 0 then
        local side = shape.art * (style == "chest" and 1 or math.max(0.01, 1 - (1 - openness) ^ 3))
        art:SetSize(side, side)
    end
    holder:SetAlpha(math.min(1, openness * 4))
end

-- Places the whole row for the current mouse position and animation state.
local function layout()
    local n = #row
    if n == 0 then return end
    if not isBar() then return layoutShape() end
    ns.Layout_Compute(n, options, mouse, amount, geometry)
    local base, vertical = baseSide(), isVertical()
    local width, height = holder:GetWidth(), holder:GetHeight()
    local now = GetTime()
    for i, entry in ipairs(row) do
        local slot = geometry[i]
        local side = options.size * slot.scale
        local rise = options.pad + side / 2 -- from the base side to the center of the icon
        if entry.bounceStart then
            rise = rise + ns.Layout_Bounce((now - entry.bounceStart) / BOUNCE_TIME) * options.size
        end
        if vertical then
            entry.x = base == "LEFT" and rise or width - rise
            entry.y = height - slot.x
        else
            entry.x = slot.x
            entry.y = base == "BOTTOM" and rise or height - rise
        end
        entry.x, entry.y, side = lift(entry, entry.x, entry.y, side)
        entry.scale = side / math.max(entry.width, entry.height, 1)
        placeEntry(entry)
    end
    plate:ClearAllPoints()
    if vertical then
        plate:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -geometry.left)
        plate:SetSize(width, geometry.right - geometry.left)
    else
        plate:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", geometry.left, 0)
        plate:SetSize(geometry.right - geometry.left, height)
    end
    holder:SetAlpha(openness)
end

-- Only an open bar catches the mouse.
local function updateMouse()
    for _, entry in pairs(entries) do setMouse(entry) end
    plate:EnableMouse(opened and isBar()) -- a shape is full of gaps, where the clicks have to go through
    trigger:SetShown(isDock() and #row > 0 and not opened)
end

-- The three pieces of the plate: two caps as long as half its thickness, and a stretched middle.
local function shapePlate(vertical, cap)
    for _, strip in ipairs(plate.strips) do
        local first, middle, last = strip[1], strip[2], strip[3]
        for _, piece in ipairs(strip) do piece:ClearAllPoints() end
        first:SetSize(cap, cap)
        last:SetSize(cap, cap)
        if vertical then
            first:SetTexCoord(0, 1, 0, 0.5)
            middle:SetTexCoord(0, 1, 0.49, 0.51)
            last:SetTexCoord(0, 1, 0.5, 1)
            first:SetPoint("TOPLEFT")
            first:SetPoint("TOPRIGHT")
            last:SetPoint("BOTTOMLEFT")
            last:SetPoint("BOTTOMRIGHT")
            middle:SetPoint("TOPLEFT", first, "BOTTOMLEFT")
            middle:SetPoint("BOTTOMRIGHT", last, "TOPRIGHT")
        else
            first:SetTexCoord(0, 0.5, 0, 1)
            middle:SetTexCoord(0.49, 0.51, 0, 1)
            last:SetTexCoord(0.5, 1, 0, 1)
            first:SetPoint("TOPLEFT")
            first:SetPoint("BOTTOMLEFT")
            last:SetPoint("TOPRIGHT")
            last:SetPoint("BOTTOMRIGHT")
            middle:SetPoint("TOPLEFT", first, "TOPRIGHT")
            middle:SetPoint("BOTTOMRIGHT", last, "BOTTOMLEFT")
        end
    end
end

-- The saved order first; the new ones after it, by name.
local function sortRow()
    local rank = {}
    for i, name in ipairs(ns.db.order) do rank[name] = i end
    table.sort(row, function(a, b)
        local ra, rb = rank[a.name] or math.huge, rank[b.name] or math.huge
        if ra ~= rb then return ra < rb end
        return ns.Finder_Label(a.name):lower() .. a.name < ns.Finder_Label(b.name):lower() .. b.name
    end)
end

-- Buttons that aren't there now (another character's addons) keep their place in the saved order.
local function saveOrder()
    local present, nextInRow, order = {}, 1, {}
    for _, entry in ipairs(row) do present[entry.name] = true end
    for _, name in ipairs(ns.db.order) do
        if present[name] then
            name = row[nextInRow].name
            nextInRow = nextInRow + 1
        end
        order[#order + 1] = name
    end
    for i = nextInRow, #row do order[#order + 1] = row[i].name end
    ns.db.order = order
end

-- The room there is for the bar, along it.
local function availableLength()
    if isVertical() then return UIParent:GetHeight() * 0.96 end
    local width = UIParent:GetWidth()
    if isDock() or not launcher or not launcher:GetLeft() then return width * 0.96 end
    local scale = launcher:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local left, right = launcher:GetLeft() * scale, launcher:GetRight() * scale
    return math.max(left, width - right) - 2 * LAUNCHER_GAP
end

-- The background of the bar, or the drawing of the style.
local ART = { radial = "Disc", portal = "Portal", chest = "ChestClosed" }
local function dressPlate()
    local bar, art = isBar(), plate.art
    for _, strip in ipairs(plate.strips) do
        for _, piece in ipairs(strip) do piece:SetShown(bar) end
    end
    local file = not bar and ART[ns.db.style]
    art:SetShown(file and true or false)
    if bar then return end
    plate:ClearAllPoints()
    plate:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", 0, 0)
    plate:SetSize(holder:GetWidth(), holder:GetHeight())
    if not file then return end
    art:SetTexture(MEDIA .. file)
    art:SetRotation(0)
    art:SetAlpha(ns.db.style == "radial" and ns.db.opacity or 1)
    art:ClearAllPoints()
    art:SetPoint("CENTER", holder, "BOTTOMLEFT", shape.ox, shape.oy)
end

-- Rebuilds the row: after a button comes, goes, is shown or hidden, or a setting changes.
local function refresh()
    if not holder then return end
    for i = #row, 1, -1 do row[i] = nil end
    for button, entry in pairs(entries) do
        if button:IsShown() then row[#row + 1] = entry end
    end
    if #row == 0 then
        holder:Hide()
        return updateMouse()
    end
    sortRow()

    local db = ns.db
    options.size, options.gap, options.magnify = db.size, db.gap, db.magnify
    options.pad = math.floor(db.size * 0.2 + 0.5)
    plate:EnableMouseWheel(false)
    if not isBar() then
        computeShape()
        holder:SetSize(shape.right - shape.left, shape.top - shape.bottom)
        holder:SetClampedToScreen(false) -- the ring may stick out of the screen
        dressPlate()
        placeHolder()
        holder:Show()
        updateMouse()
        layout()
        return driver:Show()
    end
    for button, entry in pairs(entries) do -- what a shape may have left
        entry.fade = nil
        button:SetAlpha(dragging and entry ~= dragging and DIMMED or 1)
    end
    dressPlate()
    options.size = ns.Layout_FitSize(#row, options, availableLength())
    local length, thick = ns.Layout_RestWidth(#row, options), thickness()
    local vertical = isVertical()
    if vertical then holder:SetSize(thick, length) else holder:SetSize(length, thick) end
    holder:SetClampedToScreen(not isDock())
    shapePlate(vertical, thick / 2)
    for _, region in ipairs(plate.strips[1]) do region:SetAlpha(db.opacity) end
    for _, region in ipairs(plate.strips[2]) do region:SetAlpha(math.min(1, db.opacity * 1.4)) end

    if isDock() and db.pinned then opened, openness = true, 1 end
    placeHolder()
    holder:Show()
    updateMouse()
    layout()
    driver:Show() -- it goes back to sleep by itself if there is nothing to do
end
ns.Dock_Refresh = refresh

---------------------------------------------------------------------------------------------------
-- Animation: only runs while the bar is open or something is still moving
---------------------------------------------------------------------------------------------------

local function wake()
    driver:Show()
end

-- With a shape: the mouse from its origin. With the bar:
-- The mouse along the bar (as in Layout_Compute) and its distance to the base side, as if the bar were fully open.
local function mouseInBar()
    local left, bottom = holder:GetLeft(), holder:GetBottom()
    if not left or not bottom then return nil end
    local x, y = cursorOnScreen()
    x, y = x - left, y - bottom
    if not isBar() then return x - shape.ox, y - shape.oy end
    local base = baseSide()
    local along = isVertical() and holder:GetHeight() - y or x
    local depth
    if base == "TOP" then depth = holder:GetHeight() - y
    elseif base == "BOTTOM" then depth = y
    elseif base == "LEFT" then depth = x
    else depth = holder:GetWidth() - x end
    return along, depth - slide()
end

-- The magnified icons stick out of the plate, so the area that keeps the bar open grows with them.
local function isOver(along, depth)
    if not isBar() then return opened and ns.Style_IsInside(ns.db.style, shape, options, along, depth, options.size * 0.4) end
    if not geometry.left or along < geometry.left or along > geometry.right then return false end
    local reach = thickness() + options.size * (options.magnify - 1) * amount
    if isDock() then return depth <= math.max(TRIGGER, reach * openness) end -- up to the very edge of the screen
    return opened and depth >= 0 and depth <= reach
end

local function slotAt(along, depth)
    if isBar() then return ns.Layout_SlotAt(#row, options, along) end
    local slot, distance = ns.Style_Nearest(shape, along, depth)
    return distance < options.size + options.gap and slot or nil
end

local function moveDragged(target)
    if not target then return end
    for i, entry in ipairs(row) do
        if entry == dragging then
            if i ~= target then
                table.insert(row, target, table.remove(row, i))
                saveOrder()
            end
            return
        end
    end
end

-- Dock mode: the bar jumps to the edge nearest to the mouse and follows it along that edge.
local function followMouse()
    local x, y = cursorOnScreen()
    local width, height = UIParent:GetWidth(), UIParent:GetHeight()
    local edge, nearest = "TOP", height - y
    for name, distance in pairs({ BOTTOM = y, LEFT = x, RIGHT = width - x }) do
        if distance < nearest then edge, nearest = name, distance end
    end
    local vertical = edge == "LEFT" or edge == "RIGHT"
    ns.db.edgePos = math.max(0, math.min(1, vertical and y / height or x / width))
    if edge ~= ns.db.edge then
        ns.db.edge = edge
        refresh()
        if ns.Prefs_Refresh then ns.Prefs_Refresh() end
    end
end

local function showDragging()
    for button, entry in pairs(entries) do
        button:SetAlpha(dragging and entry ~= dragging and DIMMED or 1)
        button:SetFrameLevel(entry == dragging and BUTTON_LEVEL + 20 or BUTTON_LEVEL)
    end
    plate.slot:SetShown(dragging ~= nil and not outside)
    raised = nil -- the levels have just been put back
end

local function setOutside(value)
    if outside == value then return end
    outside = value
    if not outside then return GameTooltip:Hide() end
    GameTooltip:SetOwner(plate, "ANCHOR_CURSOR")
    GameTooltip:SetText(L["Release to take it out"])
    GameTooltip:Show()
end

local function isOutside(along, depth)
    if not isBar() then return not ns.Style_IsInside(ns.db.style, shape, options, along, depth, options.size) end
    local slack = options.size * 0.75
    return along < -slack or along > ns.Layout_RestWidth(#row, options) + slack
        or depth > thickness() + slack or (not isDock() and depth < -slack)
end

local function stopDragging()
    pressed = nil
    setOutside(false)
    if dragging then
        dragging.droppedAt = GetTime()
        dragging = nil
        showDragging()
        updateMouse()
    end
    moving = false
    wake()
end

-- Pop! A puff of smoke where the icon was: one cloud in the middle and the rest flying outwards.
local pop
local function playPop(x, y)
    if not pop then
        pop = CreateFrame("Frame", nil, UIParent)
        pop:SetFrameStrata("DIALOG")
        pop:SetSize(1, 1)
        pop.puffs = {}
        for i = 1, POP_PUFFS do
            pop.puffs[i] = pop:CreateTexture(nil, "ARTWORK")
            pop.puffs[i]:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask") -- a white disc
        end
        pop:SetScript("OnUpdate", function(self)
            local progress = (GetTime() - self.start) / POP_TIME
            if progress >= 1 then return self:Hide() end
            local spread = 1 - (1 - progress) ^ 3 -- fast at first
            for i, puff in ipairs(self.puffs) do
                local angle = 2 * math.pi * i / (POP_PUFFS - 1)
                local distance = i == POP_PUFFS and 0 or self.size * (0.25 + 0.65 * spread)
                local side = i == POP_PUFFS and self.size * (0.7 + 0.5 * spread) or self.size * (0.55 - 0.35 * progress)
                puff:SetSize(side, side)
                puff:ClearAllPoints()
                puff:SetPoint("CENTER", self, "CENTER", math.cos(angle) * distance, math.sin(angle) * distance)
                puff:SetAlpha((1 - progress) * (i == POP_PUFFS and 0.5 or 0.85))
            end
        end)
    end
    pop.start, pop.size = GetTime(), options.size * LIFTED
    pop:ClearAllPoints()
    pop:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
    pop:Show()
    play("Pop")
end

-- The mouse button is released: an icon dropped away from the bar leaves it.
local function drop()
    local entry = dragging
    local along, depth = mouseInBar()
    local takeOut = entry ~= nil and along ~= nil and isOutside(along, depth)
    stopDragging()
    if takeOut then
        playPop(cursorOnScreen())
        ns.Dock_TakeOut(entry.name)
    elseif entry then
        play("Drop")
    end
end

local function startMoving()
    if ns.db.locked or not isDock() then return end
    GameTooltip:Hide()
    pressed = nil
    moving = true
    wake()
end

local function startDragging(entry)
    pressed = nil
    if dragging or moving or ns.db.locked then return end
    if IsShiftKeyDown() and isDock() then return startMoving() end
    GameTooltip:Hide()
    dragging = entry
    showDragging()
    updateMouse() -- the dragged icon stops catching the mouse: dropping it must not count as a click on it
    wake()
end

local function followPress()
    if IsMouseButtonDown("LeftButton") then
        sawDown = true
    elseif sawDown then
        sawDown = false
        return drop()
    end
    if pressed then
        local x, y = cursorOnScreen()
        if math.abs(x - pressX) + math.abs(y - pressY) > DRAG_DISTANCE then startDragging(pressed) end
    end
end

local function showPlateTooltip()
    local distance = options.size * (options.magnify - 1) + 8
    local base = baseSide()
    GameTooltip:SetOwner(plate, "ANCHOR_NONE")
    if base == "TOP" then GameTooltip:SetPoint("TOP", plate, "BOTTOM", 0, -distance)
    elseif base == "BOTTOM" then GameTooltip:SetPoint("BOTTOM", plate, "TOP", 0, distance)
    elseif base == "LEFT" then GameTooltip:SetPoint("LEFT", plate, "RIGHT", distance, 0)
    else GameTooltip:SetPoint("RIGHT", plate, "LEFT", -distance, 0) end
    GameTooltip:SetText("Acoplao!!")
    if not ns.db.locked then
        if isDock() then GameTooltip:AddLine(L["Drag: move the bar to any edge"], 1, 1, 1) end
        GameTooltip:AddLine(L["Drag an icon: change the order"], 1, 1, 1)
        GameTooltip:AddLine(L["Drag it out of the bar: take it out"], 1, 1, 1)
    end
    GameTooltip:AddLine(L["Right-click: preferences"], 1, 1, 1)
    GameTooltip:Show()
end

-- Shape: the icon under the mouse goes above its neighbours, which it overlaps as it grows.
local function raise(entry)
    if raised == entry then return end
    if raised and entries[raised.button] and raised ~= dragging then raised.button:SetFrameLevel(BUTTON_LEVEL) end
    raised = entry
    if entry and entry ~= dragging then entry.button:SetFrameLevel(BUTTON_LEVEL + 10) end
end

local function turnRing(elapsed)
    if spin == spinTarget then return end
    spin = spin + (spinTarget - spin) * (1 - math.exp(-EASING * elapsed))
    if math.abs(spinTarget - spin) < 0.3 then spin = spinTarget end
    computeShape()
end

local function ease(value, target, elapsed)
    value = value + (target - value) * (1 - math.exp(-EASING * elapsed))
    return math.abs(target - value) < 0.004 and target or value
end

local function onUpdate(_, elapsed)
    if #row == 0 then return driver:Hide() end
    if pressed or dragging or moving then followPress() end
    if moving then followMouse() end
    local along, depth = mouseInBar()
    if not along then return driver:Hide() end
    local bar = isBar()

    local now = GetTime()
    local over = not moving and not clicked and (dragging ~= nil or isOver(along, depth))
    local onLauncher = not isDock() and not clicked and launcher ~= nil and launcher:IsVisible() and launcher:IsMouseOver()
    if over or onLauncher or moving or held then insideAt = now end
    local open = (isDock() and ns.db.pinned) or held or now - insideAt < (clicked and CLICK_DELAY or ns.db.closeDelay) or now < previewUntil
    if open ~= opened then
        opened = open
        updateMouse()
        play(open and "Open" or "Close")
        if not open then
            clicked, plateSince, insideAt = false, nil, -math.huge
            local owner = GameTooltip:GetOwner()
            if owner == plate or entries[owner or false] then GameTooltip:Hide() end
        end
    end
    if bar then
        openness = ease(openness, opened and 1 or 0, elapsed)
    else
        openness = opened and math.min(1, openness + elapsed / OPEN_TIME) or math.max(0, openness - elapsed / SHUT_TIME)
        turnRing(elapsed)
        plate:EnableMouseWheel(over and ns.db.style == "minimap") -- only there: over the minimap it keeps zooming
    end

    if over then
        if bar then
            mouse = math.max(0, math.min(ns.Layout_RestWidth(#row, options), along))
        else
            mouseX, mouseY = along, depth
        end
        local slot = slotAt(bar and mouse or along, depth)
        if dragging then
            setOutside(isOutside(along, depth))
            plate.slot:SetShown(not outside)
            if not outside then moveDragged(slot) end
        end
        if slot and slotUnderMouse and slot ~= slotUnderMouse and not outside then play("Tick") end
        slotUnderMouse = slot or slotUnderMouse
        if not bar then raise(slot and row[slot]) end
    else
        raise(nil)
        slotUnderMouse = nil
    end
    local target = over and not dragging and 1 or 0 -- while dragging, only the dragged icon is big
    amount = ease(amount, target, elapsed)

    local bouncing = false
    for _, entry in ipairs(row) do
        if entry.free and entry ~= dragging then
            entry.free = ease(entry.free, 0, elapsed)
            if entry.free == 0 then entry.free = nil else bouncing = true end
        end
        if entry.bounceStart then
            if now - entry.bounceStart >= BOUNCE_TIME then entry.bounceStart = nil else bouncing = true end
        end
    end
    if isDock() then placeHolder() end
    layout()
    if plateSince and now - plateSince > TOOLTIP_DELAY then
        plateSince = nil
        if not dragging and not moving then showPlateTooltip() end
    end
    local resting = openness == (opened and 1 or 0) and amount == target and not bouncing
    local pinned = opened and isDock() and ns.db.pinned
    if resting and not over and not moving and (not opened or pinned) then driver:Hide() end
end

-- From a launcher, with the mouse over it. In dock mode it shows where the bar is.
function ns.Dock_Open(from)
    if not holder then return end
    if isDock() then return ns.Dock_Preview() end
    clicked = false
    insideAt = GetTime()
    if launcher ~= from then
        launcher = from
        openness = 0 -- it moves to the other launcher: it must not be seen jumping
    end
    refresh()
end

-- Where the floating bar is when it opens by itself (Dock_Preview).
function ns.Dock_SetLauncher(frame)
    launcher = frame
    refresh()
end

-- Opens the bar for a moment, to see what a setting does or where it is.
function ns.Dock_Preview()
    if not holder then return end
    clicked = false
    previewUntil = GetTime() + PREVIEW_TIME
    wake()
end

function ns.Dock_IsOpen() return opened end

-- The key: open while it is down, around the mouse (the ring, around the minimap as always).
function ns.Dock_Key(down)
    if not holder then return end
    held = down
    if not down then return wake() end
    if isDock() then return wake() end
    cursorAnchor = cursorAnchor or CreateFrame("Frame", nil, UIParent)
    cursorAnchor:SetSize(1, 1)
    cursorAnchor:ClearAllPoints()
    cursorAnchor:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cursorOnScreen())
    launcher = nil -- the mouse may be elsewhere since the last time
    ns.Dock_Open(cursorAnchor)
end

---------------------------------------------------------------------------------------------------
-- The buttons
---------------------------------------------------------------------------------------------------

local function onDragStart(button)
    if entries[button] then startDragging(entries[button]) end
end

-- Tooltips open on the free side of the dock, centered on the icon: where the addons put them (next to a minimap
-- button) they would cover the other icons.
local function moveTooltip(button)
    local lib = LibStub and LibStub("LibDBIcon-1.0", true)
    for _, tooltip in ipairs({ GameTooltip, lib and lib.tooltip or nil }) do
        if tooltip:IsShown() and tooltip:GetOwner() == button then
            if tooltip.SetAnchorType then tooltip:SetAnchorType("ANCHOR_NONE") end
            tooltip:ClearAllPoints()
            local base = baseSide()
            local x = holder:GetCenter()
            if not isBar() then -- outside the shape, on the side with more room
                if x and x > UIParent:GetWidth() / 2 then tooltip:SetPoint("RIGHT", holder, "LEFT", -8, 0)
                else tooltip:SetPoint("LEFT", holder, "RIGHT", 8, 0) end
            elseif base == "TOP" then tooltip:SetPoint("TOP", button, "BOTTOM", 0, -8)
            elseif base == "BOTTOM" then tooltip:SetPoint("BOTTOM", button, "TOP", 0, 8)
            elseif base == "LEFT" then tooltip:SetPoint("LEFT", button, "RIGHT", 8, 0)
            else tooltip:SetPoint("RIGHT", button, "LEFT", -8, 0) end
        end
    end
end

-- entry.wanted: whether its addon wants the button in view. With showHidden it is shown regardless, without touching
-- the addon's settings.
local function applyVisibility(entry)
    forcing = true
    entry.button:SetShown(entry.wanted or ns.db.showHidden)
    forcing = false
end

-- The hooks can't be taken away, so they check that the button is (still) in the dock.
local function hookButton(button)
    if hooked[button] then return end
    hooked[button] = true
    -- the addons keep placing their button around the minimap (at login, when their options change...)
    hooksecurefunc(button, "SetPoint", function(self)
        if not placing and entries[self] then placeEntry(entries[self]) end
    end)
    local function onVisibility(self, wanted)
        local entry = entries[self]
        if forcing or not entry then return end
        local changed = entry.wanted ~= wanted
        entry.wanted = wanted
        applyVisibility(entry)
        if changed then refresh() end
    end
    hooksecurefunc(button, "Show", function(self) onVisibility(self, true) end)
    hooksecurefunc(button, "Hide", function(self) onVisibility(self, false) end)
    hooksecurefunc(button, "SetShown", function(self, shown) onVisibility(self, shown and true or false) end)
    button:HookScript("OnEnter", function(self)
        if not entries[self] then return end
        wake()
        if dragging or moving then GameTooltip:Hide() else moveTooltip(self) end
    end)
    button:HookScript("OnMouseDown", function(self, mouseButton)
        if mouseButton ~= "LeftButton" or not entries[self] then return end
        pressed, sawDown = entries[self], false
        pressX, pressY = cursorOnScreen()
        wake()
    end)
    button:HookScript("OnMouseUp", function(self, mouseButton)
        local entry = entries[self]
        pressed = nil
        if not entry or dragging or moving then return end
        if entry.droppedAt and GetTime() - entry.droppedAt < 0.1 then return end
        if ns.db.bounce then entry.bounceStart = GetTime() end
        -- the right click usually opens the addon's menu, so it leaves the bar open
        if mouseButton == "LeftButton" and not isDock() then
            clicked, held = true, false
            insideAt = GetTime()
        end
        wake()
    end)
end

-- LibDBIcon (and others) fix the strata and the level of their buttons: while they are fixed, setting them does
-- nothing and the button stays behind the plate.
local function isFixed(button, what)
    local get = button["HasFixedFrame" .. what]
    return get ~= nil and get(button) == true
end
local function setFixed(button, strata, level)
    if button.SetFixedFrameStrata then button:SetFixedFrameStrata(strata) end
    if button.SetFixedFrameLevel then button:SetFixedFrameLevel(level) end
end

local function adopt(button, name)
    hookButton(button)
    local entry = {
        button = button, name = name, wanted = button:IsShown(),
        width = button:GetWidth(), height = button:GetHeight(),
        saved = {
            parent = button:GetParent(), scale = button:GetScale(), alpha = button:GetAlpha(),
            strata = button:GetFrameStrata(), level = button:GetFrameLevel(), clamped = button:IsClampedToScreen(),
            fixedStrata = isFixed(button, "Strata"), fixedLevel = isFixed(button, "Level"),
            points = ns.SavePoints(button), mouseover = button.showOnMouseover, mouse = button:IsMouseEnabled(),
            dragStart = button:GetScript("OnDragStart"), dragStop = button:GetScript("OnDragStop"),
        },
    }
    if button.showOnMouseover then -- LibDBIcon's "only visible with the mouse over the minimap"
        button.showOnMouseover = false
        if button.fadeOut then button.fadeOut:Stop() end
    end
    setFixed(button, false, false)
    button:SetParent(holder)
    button:SetFrameStrata(STRATA)
    button:SetFrameLevel(BUTTON_LEVEL)
    button:SetClampedToScreen(false)
    button:SetAlpha(1)
    button:RegisterForDrag("LeftButton")
    button:SetScript("OnDragStart", onDragStart)
    button:SetScript("OnDragStop", drop)
    if ns.db.square then ns.Skin_Apply(button) end
    entries[button] = entry
    applyVisibility(entry)
end

local function release(button)
    local entry = entries[button]
    if not entry then return end
    if dragging == entry then stopDragging() end
    if raised == entry then raised = nil end
    entries[button] = nil
    ns.Skin_Remove(button)
    local saved = entry.saved
    button.showOnMouseover = saved.mouseover
    button:SetShown(entry.wanted)
    button:SetParent(saved.parent)
    button:SetFrameStrata(saved.strata)
    button:SetFrameLevel(saved.level)
    setFixed(button, saved.fixedStrata, saved.fixedLevel)
    button:SetClampedToScreen(saved.clamped)
    button:SetScale(saved.scale)
    button:SetAlpha(saved.alpha)
    if saved.mouse then button:EnableMouse(true) end
    button:SetScript("OnDragStart", saved.dragStart)
    button:SetScript("OnDragStop", saved.dragStop)
    ns.RestorePoints(button, saved.points)
end

-- Acoplao's button in the bar: a separate one, because the minimap icon has to stay out to open the floating bar.
local ownButton
local function updateOwnButton()
    if ns.db.ownButton then
        ownButton = ownButton or ns.CreateBarButton()
        if not entries[ownButton] then
            ownButton:Show()
            adopt(ownButton, ownButton:GetName())
        end
    elseif ownButton and entries[ownButton] then
        release(ownButton)
        ownButton:Hide()
    end
end

-- Looks for buttons on the minimap and takes the ones that aren't excluded.
function ns.Dock_Scan()
    if not holder then return end
    for button, entry in pairs(entries) do
        -- its addon (or another one) has taken it elsewhere: forget it; if it is back on the minimap it is found below
        if button:GetParent() ~= holder then
            entries[button] = nil
            ns.Skin_Remove(button)
            button:SetShown(entry.wanted)
        end
    end
    for name, button in pairs(ns.Finder_Scan()) do
        known[name] = true
        if not entries[button] and not ns.db.excluded[name] then adopt(button, name) end
    end
    updateOwnButton()
    refresh()
end

function ns.Dock_SetIncluded(name, included)
    ns.db.excluded[name] = not included or nil
    if not included then
        for button, entry in pairs(entries) do
            if entry.name == name then
                release(button)
                break
            end
        end
    end
    ns.Dock_Scan()
end

-- Dragged out of the bar: the same as unchecking it in the preferences.
function ns.Dock_TakeOut(name)
    if ownButton and name == ownButton:GetName() then
        ns.db.ownButton = false
        ns.ApplySettings()
    else
        ns.Dock_SetIncluded(name, false)
    end
    ns.Print(L["%s is out of the bar. The preferences can put it back: /acoplao"]:format(ns.Finder_Label(name)))
    ns.Prefs_Refresh()
end

-- Every button seen this session, by label: { { name =, label =, included =, hidden = by its addon } }
function ns.Dock_Known()
    local list, hidden = {}, {}
    for _, entry in pairs(entries) do hidden[entry.name] = not entry.wanted end
    for name in pairs(known) do
        list[#list + 1] = { name = name, label = ns.Finder_Label(name), included = not ns.db.excluded[name],
            hidden = hidden[name] == true }
    end
    table.sort(list, function(a, b) return a.label:lower() .. a.name < b.label:lower() .. b.name end)
    return list
end

function ns.Dock_Count() return #row end

-- The names in the row, left to right.
function ns.Dock_Names()
    local names = {}
    for i, entry in ipairs(row) do names[i] = entry.name end
    return names
end

-- After a change in the settings.
function ns.ApplySettings()
    if not holder then return end
    updateOwnButton()
    for button, entry in pairs(entries) do
        applyVisibility(entry)
        if ns.db.square then ns.Skin_Apply(button) else ns.Skin_Remove(button) end
    end
    refresh()
end

---------------------------------------------------------------------------------------------------
-- Frames
---------------------------------------------------------------------------------------------------

local function createStrip(file, layer)
    local strip = {}
    for i = 1, 3 do
        strip[i] = plate:CreateTexture(nil, layer)
        strip[i]:SetTexture(MEDIA .. file)
    end
    return strip
end

function ns.Dock_Init()
    if holder then return end
    holder = CreateFrame("Frame", "AcoplaoDock", UIParent)
    holder:SetFrameStrata(STRATA)
    holder:SetFrameLevel(1)
    holder:SetSize(100, 50)
    holder:SetAlpha(0)
    holder:Hide()

    plate = CreateFrame("Frame", nil, holder)
    plate:SetFrameLevel(PLATE_LEVEL)
    plate.strips = { createStrip("Plate", "BACKGROUND"), createStrip("PlateRim", "BORDER") }
    plate.art = plate:CreateTexture(nil, "BACKGROUND")
    plate:SetScript("OnMouseWheel", function(_, delta)
        spinTarget = spinTarget + delta * (options.size + options.gap)
        wake()
    end)
    plate.slot = plate:CreateTexture(nil, "ARTWORK")
    plate.slot:SetTexture(MEDIA .. "PlateRim")
    plate.slot:Hide()
    plate:RegisterForDrag("LeftButton")
    plate:SetScript("OnDragStart", startMoving)
    plate:SetScript("OnDragStop", stopDragging)
    plate:SetScript("OnMouseUp", function(_, mouseButton)
        if mouseButton == "RightButton" then ns.Prefs_Toggle() end
    end)
    plate:SetScript("OnEnter", function()
        plateSince = GetTime()
        wake()
    end)
    plate:SetScript("OnLeave", function(self)
        plateSince = nil
        if GameTooltip:GetOwner() == self then GameTooltip:Hide() end
    end)

    -- dock mode: the strip of the edge that opens the bar, with the tab that shows it is there
    trigger = CreateFrame("Frame", "AcoplaoTrigger", UIParent)
    trigger:SetFrameStrata(STRATA)
    trigger:EnableMouse(true)
    trigger:SetScript("OnEnter", wake)
    trigger.tab = trigger:CreateTexture(nil, "ARTWORK")
    trigger.tab:SetColorTexture(0.85, 0.88, 0.95, 0.6)
    trigger:Hide()

    driver = CreateFrame("Frame")
    driver:Hide()
    driver:SetScript("OnUpdate", onUpdate)
    pcall(driver.RegisterEvent, driver, "GLOBAL_MOUSE_UP") -- not in every client; followPress covers for it
    driver:SetScript("OnEvent", function(_, _, mouseButton)
        if mouseButton == "LeftButton" and (dragging or moving) then drop() end
    end)
end
