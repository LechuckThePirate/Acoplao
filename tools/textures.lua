-- Draws the addon's textures (Media/*.tga and Icons/Acoplao.tga). From the repo root:  lua tools/textures.lua
-- 32-bit uncompressed TGA with power-of-two sides, which every client loads.

local function clamp(v, low, high) return math.max(low, math.min(high, v)) end
local function mix(a, b, t) return a + (b - a) * clamp(t, 0, 1) end

-- Signed distance to a rounded square centered at (cx, cy): negative inside.
local function box(x, y, cx, cy, half, radius)
    local dx, dy = math.abs(x - cx) - (half - radius), math.abs(y - cy) - (half - radius)
    local ox, oy = math.max(dx, 0), math.max(dy, 0)
    return math.sqrt(ox * ox + oy * oy) + math.min(math.max(dx, dy), 0) - radius
end
local function coverage(distance) return clamp(0.5 - distance, 0, 1) end
local function ring(distance, width) return coverage(distance) * (1 - coverage(distance + width)) end

-- pixel(x, y) -> r, g, b, a (0..1), y down
local function save(path, side, pixel)
    local f = assert(io.open(path, "wb"))
    f:write(string.char(0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, side % 256, math.floor(side / 256), side % 256, math.floor(side / 256), 32, 8))
    local function byte(v) return math.floor(clamp(v, 0, 1) * 255 + 0.5) end
    for row = side - 1, 0, -1 do -- bottom row first
        local line = {}
        for col = 0, side - 1 do
            local r, g, b, a = pixel(col + 0.5, row + 0.5)
            line[#line + 1] = string.char(byte(b), byte(g), byte(r), byte(a))
        end
        f:write(table.concat(line))
    end
    f:close()
    print(path)
end

-- One color over another, both with alpha.
local function over(r, g, b, a, r2, g2, b2, a2)
    local out = a2 + a * (1 - a2)
    if out <= 0 then return 0, 0, 0, 0 end
    local function channel(under, top) return (top * a2 + under * a * (1 - a2)) / out end
    return channel(r, r2), channel(g, g2), channel(b, b2), out
end

local S, C = 128, 64
local HALF, RADIUS = 61, 28 -- the icon's rounded square; the transparent margin keeps the mask's border clean

save("Media/Mask.tga", S, function(x, y)
    local a = coverage(box(x, y, C, C, HALF, RADIUS))
    return a, a, a, a
end)

-- behind icons with transparent areas
save("Media/Tile.tga", S, function(x, y)
    local t = y / S
    return mix(0.30, 0.13, t), mix(0.32, 0.14, t), mix(0.37, 0.17, t), coverage(box(x, y, C, C, HALF, RADIUS))
end)

-- over the icon: light from above, a light rim and a thin dark outline
save("Media/Gloss.tga", S, function(x, y)
    local d = box(x, y, C, C, HALF, RADIUS)
    local r, g, b, a = 1, 1, 1, coverage(d) * mix(0.20, 0, y / (S * 0.5))
    r, g, b, a = over(r, g, b, a, 0, 0, 0, coverage(d) * mix(0, 0.22, (y - S * 0.6) / (S * 0.4)))
    r, g, b, a = over(r, g, b, a, 1, 1, 1, ring(d + 2.5, 2.5) * mix(0.55, 0.10, y / S))
    return over(r, g, b, a, 0, 0, 0, ring(d, 2.5) * 0.55)
end)

local PLATE_HALF, PLATE_RADIUS = 63, 34
save("Media/Plate.tga", S, function(x, y)
    local t = y / S
    return mix(0.36, 0.17, t), mix(0.38, 0.18, t), mix(0.44, 0.22, t), coverage(box(x, y, C, C, PLATE_HALF, PLATE_RADIUS))
end)
save("Media/PlateRim.tga", S, function(x, y)
    local d = box(x, y, C, C, PLATE_HALF, PLATE_RADIUS)
    local r, g, b, a = 1, 1, 1, ring(d + 2, 2.5) * mix(0.75, 0.30, y / S)
    return over(r, g, b, a, 0, 0, 0, ring(d, 2) * 0.6)
end)

-- the addon's icon: a dock with its middle icon magnified, on a blue background; radius: of the background's corners
local function dockIcon(x, y, radius)
    local t = y / S
    local r, g, b, a = mix(0.25, 0.05, t), mix(0.62, 0.22, t), mix(0.98, 0.62, t), coverage(box(x, y, C, C, 63, radius))
    local dx = math.abs(x - C) - 40
    local plate = math.sqrt(math.max(dx, 0) ^ 2 + math.max(math.abs(y - 86) - 6, 0) ^ 2) - 12
    r, g, b, a = over(r, g, b, a, 1, 1, 1, coverage(plate) * 0.38)
    local icons = { { 28, 82, 11, 0.98, 0.36, 0.33 }, { 64, 65, 25, 1.0, 0.78, 0.20 }, { 100, 82, 11, 0.30, 0.82, 0.38 } }
    for _, i in ipairs(icons) do
        local d = box(x, y, i[1], i[2], i[3], i[3] * 0.45)
        local shade = mix(1.12, 0.85, (y - i[2] + i[3]) / (2 * i[3]))
        r, g, b, a = over(r, g, b, a, i[4] * shade, i[5] * shade, i[6] * shade, coverage(d))
        r, g, b, a = over(r, g, b, a, 1, 1, 1, ring(d, 1.5) * 0.6)
    end
    return r, g, b, a
end
save("Icons/Acoplao.tga", S, function(x, y) return dockIcon(x, y, 28) end)
save("Icons/Minimap.tga", S, function(x, y) return dockIcon(x, y, 63) end) -- round, for the minimap button

-- radial style: a dark disc that fades towards its middle, where the launcher is
save("Media/Disc.tga", 256, function(x, y)
    local distance = math.sqrt((x - 128) ^ 2 + (y - 128) ^ 2)
    local t = y / 256
    local fade = clamp((distance / 128 - 0.12) / 0.4, 0, 1)
    local r, g, b, a = mix(0.36, 0.17, t), mix(0.38, 0.18, t), mix(0.44, 0.22, t), coverage(distance - 126) * fade
    r, g, b, a = over(r, g, b, a, 1, 1, 1, ring(distance - 124, 2.5) * mix(0.55, 0.22, t))
    return over(r, g, b, a, 0, 0, 0, ring(distance - 126, 2) * 0.5)
end)

-- portal style: three arms of light around a bright core; Dock.lua turns it
save("Media/Portal.tga", 256, function(x, y)
    local dx, dy = x - 128, y - 128
    local distance = math.sqrt(dx * dx + dy * dy) / 124
    if distance >= 1 then return 0, 0, 0, 0 end
    local angle = (math.atan2 or math.atan)(dy, dx)
    local arms = (0.5 + 0.5 * math.sin(3 * angle + 11 * distance ^ 0.6)) ^ 1.6
    local fine = 0.5 + 0.5 * math.sin(7 * angle + 19 * distance ^ 0.7)
    local core = math.exp(-(distance / 0.2) ^ 2)
    local rim = math.exp(-((distance - 0.86) / 0.06) ^ 2)
    local light = clamp(0.62 * arms + 0.14 * fine + core + 0.55 * rim, 0, 1)
    local alpha = clamp((1 - distance) / 0.12, 0, 1) * (0.55 + 0.45 * light)
    return mix(0.05, 0.72, light ^ 1.5), mix(0.09, 0.94, light), mix(0.30, 1.0, light ^ 0.7), alpha
end)

-- chest style, closed and open
local function rect(x, y, left, top, right, bottom, radius)
    local cx, cy = (left + right) / 2, (top + bottom) / 2
    local dx, dy = math.abs(x - cx) - (right - left) / 2 + radius, math.abs(y - cy) - (bottom - top) / 2 + radius
    return math.sqrt(math.max(dx, 0) ^ 2 + math.max(dy, 0) ^ 2) + math.min(math.max(dx, dy), 0) - radius
end
local function chest(open)
    return function(x, y)
        local r, g, b, a = 0, 0, 0, 0
        local function paint(distance, r2, g2, b2, alpha) r, g, b, a = over(r, g, b, a, r2, g2, b2, coverage(distance) * (alpha or 1)) end
        local function wood(left, top, right, bottom, radius, light)
            local d = rect(x, y, left, top, right, bottom, radius)
            paint(d, 0.13, 0.07, 0.03)
            local shade = light * mix(1.1, 0.75, (y - top) / (bottom - top)) * ((y - top) % 14 < 1.6 and 0.72 or 1)
            paint(d + 3, 0.56 * shade, 0.33 * shade, 0.15 * shade)
        end
        local function gold(left, top, right, bottom, radius)
            local d = rect(x, y, left, top, right, bottom, radius)
            local shade = mix(1.1, 0.72, (y - top) / (bottom - top))
            paint(d, 0.28, 0.17, 0.03)
            paint(d + 1.8, 0.96 * shade, 0.74 * shade, 0.26 * shade)
        end
        if open then
            wood(14, 16, 114, 62, 16, 0.72) -- the lid, seen from inside
            gold(28, 14, 40, 62, 4)
            gold(88, 14, 100, 62, 4)
            paint(rect(x, y, 14, 50, 114, 78, 5), 0.08, 0.04, 0.02)
            local glow = math.exp(-((x - 64) / 36) ^ 2 - ((y - 62) / 17) ^ 2)
            r, g, b, a = over(r, g, b, a, 1, 0.87, 0.42, glow * 0.95)
        else
            wood(12, 30, 116, 74, 20, 1.08)
            gold(28, 28, 40, 72, 4)
            gold(88, 28, 100, 72, 4)
        end
        wood(12, 66, 116, 116, 6, 1)
        gold(28, 66, 40, 117, 3)
        gold(88, 66, 100, 117, 3)
        gold(10, 64, 118, 74, 3)
        gold(53, 62, 75, 88, 5)
        paint(math.sqrt((x - 64) ^ 2 + (y - 72) ^ 2) - 3.4, 0.12, 0.07, 0.02)
        paint(rect(x, y, 62.4, 72, 65.6, 82, 1), 0.12, 0.07, 0.02)
        return r, g, b, a
    end
end
save("Media/ChestClosed.tga", S, chest(false))
save("Media/ChestOpen.tga", S, chest(true))
