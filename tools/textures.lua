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
