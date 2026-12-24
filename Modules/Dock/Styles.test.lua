dofile("setupTests.lua")

describe("Styles", function()
    local ns
    before_each(function()
        WowMock.Reset()
        ns = LoadAddon()
    end)

    local function options(size) return { size = size or 36, gap = 6, pad = 7, spin = 0 } end
    local function screen(x, y, pointer)
        return { width = 1600, height = 900, x = x, y = y, half = pointer and 0 or 15, pointer = pointer, mapX = 1510, mapY = 810, mapRadius = 70 }
    end
    local PLACES = { { 1440, 760 }, { 20, 20 }, { 800, 450 }, { 1590, 450 }, { 800, 890 } }

    it("keep every icon on the screen and apart from the others, wherever they open", function()
        for _, style in ipairs(ns.STYLES) do
            for _, n in ipairs(style == "bar" and {} or { 1, 2, 5, 14, 40 }) do
                for _, at in ipairs(PLACES) do
                    for _, pointer in ipairs({ false, true }) do
                        local o = options()
                        local s = ns.Style_Compute(style, n, o, screen(at[1], at[2], pointer))
                        assert.equal(n, #s)
                        for i, t in ipairs(s) do
                            if t.alpha > 0 then
                                local x, y = s.x + t.x, s.y + t.y
                                assert.is_true(x >= o.size / 2 - 2 and x <= 1602 - o.size / 2 and y >= o.size / 2 - 2 and y <= 902 - o.size / 2,
                                    ("%s: %d of %d out of the screen"):format(style, i, n))
                                for j = i + 1, n do
                                    local d = math.sqrt((t.x - s[j].x) ^ 2 + (t.y - s[j].y) ^ 2)
                                    assert.is_true(s[j].alpha < 1 or t.alpha < 1 or d > o.size * 0.95, ("%s: %d and %d of %d overlap"):format(style, i, j, n))
                                end
                            end
                        end
                    end
                end
            end
        end
    end)

    it("end their way out exactly at the resting place, and the icons are inside the shape", function()
        for i = 2, #ns.STYLES do
            local style, o = ns.STYLES[i], options()
            local s = ns.Style_Compute(style, 9, o, screen(1440, 760))
            for _, t in ipairs(s) do
                local x, y, size = ns.Style_Path(style, s, o, t, 1)
                assert.are.same({ t.x, t.y, 1 }, { x, y, size })
                x, y, size = ns.Style_Path(style, s, o, t, 0.9999)
                assert.near(t.x, x, 0.5)
                assert.near(t.y, y, 0.5)
                assert.near(1, size, 0.01)
                if t.alpha > 0.5 then assert.is_true(ns.Style_IsInside(style, s, o, t.x, t.y, 0)) end
            end
        end
    end)

    it("the wheel brings the ring's hidden icons into view", function()
        local o, seen = options(), {}
        for turn = 0, 30 do
            o.spin = turn * 42
            for i, t in ipairs(ns.Style_Compute("minimap", 20, o, screen(1440, 760))) do
                if t.alpha == 1 then seen[i] = true end
            end
        end
        assert.equal(20, #seen)
    end)
end)
