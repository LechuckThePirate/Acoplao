local _, ns = ...

-- The styles other than the bar: where each icon rests and how it gets there. No frames here, so it can be tested.
-- Dock.lua draws them; the bar's own geometry is in Layout.lua. They only exist in floating mode.
--
--   radial: a circle around the mouse or the launcher       minimap: a ring around it; the wheel turns it
--   fan:    arcs that unfold from the launcher              portal: a swirl the icons float out of
--   chest:  opens and throws the icons into a grid
--
-- o = { size =, gap =, pad =, spin = (ring) pixels turned }
-- c = { width =, height = of the screen, x =, y = the launcher's center, half = half its width,
--       pointer = true if it is the mouse and not an icon, mapX =, mapY =, mapRadius = the minimap }
-- A shape: { x =, y = its origin, art = side of its drawing, left =, right =, bottom =, top = its bounds from the
--       origin, [i] = { x =, y = from the origin, alpha = } } plus what each style keeps for itself.

ns.STYLES = { "bar", "radial", "fan", "chest", "minimap", "portal" }

local TAU = 2 * math.pi
local MARGIN = 4
local FAN_SPAN = math.rad(100)
local RING_GAP = 22    -- from the minimap to the ring: leaves Acoplao's own button free
local STAGGER = 0.5    -- share of the opening that passes before the last icon starts

local function clamp(v, low, high) return math.max(low, math.min(high, v)) end
local function atan2(y, x) return (math.atan2 or math.atan)(y, x) end
local function pitch(o) return o.size + o.gap end
local function towardsMiddle(c) return c.x > c.width / 2 and -1 or 1 end

local function bounds(s, left, right, bottom, top)
    s.left, s.right, s.bottom, s.top = left, right, bottom, top
end

local function slot(s, i, x, y)
    local t = s[i] or {}
    s[i] = t
    t.x, t.y, t.alpha = x, y, 1
    return t
end

-- Around the launcher if it fits there, and otherwise beside it, so that no icon opens on top of the launcher.
local function centerCircle(s, c, reach)
    s.x, s.y = c.x, c.y
    local fits = c.x >= reach and c.x <= c.width - reach and c.y >= reach and c.y <= c.height - reach
    if not fits and not c.pointer then s.x = c.x + towardsMiddle(c) * (c.half + MARGIN + reach) end
    bounds(s, -reach, reach, -reach, reach)
end

local function circle(s, n, radius)
    s.radius = radius
    for i = 1, n do
        local angle = TAU / 4 - TAU * (i - 1) / n -- clockwise from the top
        slot(s, i, math.cos(angle) * radius, math.sin(angle) * radius).angle = angle
    end
end

local place = {}

function place.radial(s, n, o, c)
    local radius = math.max(1.6 * o.size, n * pitch(o) / TAU)
    circle(s, n, radius)
    centerCircle(s, c, radius + o.size / 2 + o.pad)
    s.art = s.right * 2
end

function place.portal(s, n, o, c)
    s.art = 2.8 * o.size
    local radius = math.max(s.art / 2 + 0.6 * o.size, n * pitch(o) / TAU)
    circle(s, n, radius)
    centerCircle(s, c, radius + o.size / 2 + o.pad)
end

function place.fan(s, n, o, c)
    s.x, s.y, s.art = c.x, c.y, 0
    local dx, dy = c.width / 2 - c.x, c.height / 2 - c.y
    s.direction = (math.abs(dx) + math.abs(dy) < 1) and TAU / 4 or atan2(dy, dx)
    local radius, i = math.max(1.9 * pitch(o), c.half + o.size), 0
    local left, right, bottom, top = 0, 0, 0, 0
    while i < n do
        local count = math.min(n - i, math.floor(FAN_SPAN * radius / pitch(o)) + 1)
        for j = 1, count do
            i = i + 1
            local angle = s.direction + pitch(o) / radius * ((count - 1) / 2 - (j - 1))
            local t = slot(s, i, math.cos(angle) * radius, math.sin(angle) * radius)
            t.angle, t.radius = angle, radius
            left, right = math.min(left, t.x), math.max(right, t.x)
            bottom, top = math.min(bottom, t.y), math.max(top, t.y)
        end
        s.radius = radius
        radius = radius + pitch(o)
    end
    local half = o.size / 2
    bounds(s, left - half, right + half, bottom - half, top + half)
end

function place.chest(s, n, o, c)
    s.art = 2 * o.size
    local columns = math.max(1, math.ceil(math.sqrt(n * 1.8)))
    local rows = math.ceil(n / columns)
    local halfWidth = math.max(s.art, columns * pitch(o)) / 2
    local side = c.y > c.height / 2 and -1 or 1 -- the grid goes below the chest in the upper half of the screen
    s.x = c.pointer and c.x or c.x + towardsMiddle(c) * (c.half + MARGIN + halfWidth)
    s.y = c.y
    for i = 1, n do
        local row, column = math.floor((i - 1) / columns), (i - 1) % columns
        local inRow = math.min(columns, n - row * columns)
        slot(s, i, (column - (inRow - 1) / 2) * pitch(o), side * (s.art / 2 + (row + 0.5) * pitch(o)))
    end
    local far = s.art / 2 + rows * pitch(o)
    bounds(s, -halfWidth, halfWidth, side < 0 and -far or -s.art / 2, side < 0 and s.art / 2 or far)
end

-- The longest stretch of the ring where a whole icon fits on the screen: first angle and length, in radians.
local function visibleArc(s, o, c)
    local STEPS = 180
    local half = o.size / 2
    local best, bestStart, run = 0, 0, 0
    for i = 0, 2 * STEPS - 1 do -- two turns: the stretch may go through angle 0
        local angle = TAU * i / STEPS
        local x, y = s.x + math.cos(angle) * s.radius, s.y + math.sin(angle) * s.radius
        if x >= half and x <= c.width - half and y >= half and y <= c.height - half then
            run = run + 1
            if run > best then best, bestStart = run, i - run + 1 end
        else
            run = 0
        end
    end
    if best >= STEPS then return 0, TAU, true end
    return TAU * bestStart / STEPS, TAU * (best - 1) / STEPS, false
end

-- A belt that runs along the visible arc: the icons that don't fit wait their turn out of sight (alpha 0).
function place.minimap(s, n, o, c)
    s.x, s.y, s.art = c.mapX, c.mapY, 0
    s.radius = c.mapRadius + RING_GAP + o.size / 2
    s.inner = c.mapRadius
    local first, arc, full = visibleArc(s, o, c)
    local step = pitch(o)
    if arc * s.radius < 3 * step then first, arc, full = 0, TAU, true end -- the minimap is somewhere odd
    local length = arc * s.radius
    local fits = n * step <= length
    if full and fits then step = length / n end
    local belt = math.max(length, n * step)
    local start = fits and (length - n * step) / 2 or 0
    for i = 1, n do
        local along = (start + (i - 0.5) * step + (o.spin or 0)) % belt
        local angle = first + along / s.radius
        local t = slot(s, i, math.cos(angle) * s.radius, math.sin(angle) * s.radius)
        t.angle = angle
        if not (full and fits) then t.alpha = clamp(math.min(along, length - along) / (step / 2), 0, 1) end
    end
    local reach = s.radius + o.size / 2
    bounds(s, -reach, reach, -reach, reach)
end

local function compute(style, n, o, c, s)
    for i = #s, n + 1, -1 do s[i] = nil end
    place[style](s, n, o, c)
    if style == "minimap" then return end
    s.x = clamp(s.x, -s.left, math.max(-s.left, c.width - s.right))
    s.y = clamp(s.y, -s.bottom, math.max(-s.bottom, c.height - s.top))
end

-- Fills and returns the shape s. o.size goes down if the icons don't fit on the screen.
function ns.Style_Compute(style, n, o, c, s)
    s = s or {}
    compute(style, n, o, c, s)
    while style ~= "minimap" and o.size > 8 and (s.right - s.left > c.width * 0.96 or s.top - s.bottom > c.height * 0.96) do
        o.size = math.max(8, o.size * 0.92)
        compute(style, n, o, c, s)
    end
    return s
end

-- Whether the point (from the origin) is on the shape, or less than slack away from it.
function ns.Style_IsInside(style, s, o, x, y, slack)
    local distance = math.sqrt(x * x + y * y)
    local half = o.size / 2 + slack
    if style == "minimap" then return distance >= s.inner - slack + o.size / 2 and distance <= s.radius + half end
    if style == "chest" then
        return x >= s.left - slack and x <= s.right + slack and y >= s.bottom - slack and y <= s.top + slack
    end
    if distance > s.radius + half then return false end
    if style ~= "fan" or distance < half then return true end
    local turn = (atan2(y, x) - s.direction + TAU / 2) % TAU - TAU / 2
    return math.abs(turn) <= FAN_SPAN / 2 + half / distance
end

-- The icon whose resting place is nearest to the point, and how far it is.
function ns.Style_Nearest(s, x, y)
    local best, nearest = nil, math.huge
    for i, t in ipairs(s) do
        local distance = math.sqrt((t.x - x) ^ 2 + (t.y - y) ^ 2)
        if t.alpha > 0.5 and distance < nearest then best, nearest = i, distance end
    end
    return best, nearest
end

-- How far the i-th icon is in its own way out (0..1): they leave one after another.
function ns.Style_Progress(i, n, openness)
    local delay = n > 1 and STAGGER * (i - 1) / (n - 1) or 0
    return clamp((openness - delay) / (1 - STAGGER), 0, 1)
end

local function settle(t) return 1 - (1 - t) ^ 3 end
local function overshoot(t) return 1 + 2.7 * (t - 1) ^ 3 + 1.7 * (t - 1) ^ 2 end

-- Where the icon of slot t is at that progress: x, y from the origin, and its size (1 = its own).
function ns.Style_Path(style, s, o, t, progress)
    if progress >= 1 then return t.x, t.y, 1 end
    local e = settle(progress)
    if style == "radial" then
        local out = overshoot(progress)
        return t.x * out, t.y * out, e
    elseif style == "fan" then
        local angle = s.direction + FAN_SPAN / 2 + (t.angle - s.direction - FAN_SPAN / 2) * e
        local radius = t.radius * (0.3 + 0.7 * e)
        return math.cos(angle) * radius, math.sin(angle) * radius, 0.4 + 0.6 * e
    elseif style == "chest" then
        return t.x * progress, t.y * progress + 6 * o.size * progress * (1 - progress), 0.3 + 0.7 * e
    elseif style == "minimap" then
        local radius = s.inner + (s.radius - s.inner) * e
        return math.cos(t.angle) * radius, math.sin(t.angle) * radius, math.max(0, overshoot(progress))
    end
    local angle = t.angle + (1 - e) * 2.6 -- portal: out in a spiral
    return math.cos(angle) * s.radius * e, math.sin(angle) * s.radius * e, e
end
