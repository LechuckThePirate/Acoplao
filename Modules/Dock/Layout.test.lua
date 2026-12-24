dofile("setupTests.lua")

local O = { size = 36, gap = 6, pad = 7, magnify = 1.8 }

describe("Layout", function()
    local ns
    before_each(function() WowMock.Reset(); ns = LoadAddon() end)

    it("at rest, icons are evenly spaced and the plate is as wide as the dock", function()
        local g = ns.Layout_Compute(5, O, 60, 0)
        assert.near(0, g.left, 1e-6)
        assert.near(ns.Layout_RestWidth(5, O), g.right, 1e-6)
        for i = 1, 5 do
            assert.near(1, g[i].scale, 1e-6)
            assert.near(7 + 18 + (i - 1) * 42, g[i].x, 1e-6)
        end
    end)

    it("magnifies the icon under the mouse the most, and its neighbours less the farther they are", function()
        local g = ns.Layout_Compute(9, O, 7 + 18 + 4 * 42, 1) -- center of the fifth
        assert.near(1.8, g[5].scale, 1e-6)
        assert.is_true(g[6].scale < g[5].scale and g[7].scale < g[6].scale)
        assert.near(g[4].scale, g[6].scale, 1e-6)
        assert.near(1, g[9].scale, 1e-6)
    end)

    it("keeps under the mouse the icon that is there at rest, wherever the mouse is", function()
        local n = 12
        for x = O.pad, ns.Layout_RestWidth(n, O) - O.pad do
            local g = ns.Layout_Compute(n, O, x, 1)
            local slot = g[ns.Layout_SlotAt(n, O, x)]
            local half = (O.size * slot.scale + O.gap) / 2
            assert.is_true(math.abs(slot.x - x) <= half + 1e-6, "mouse at " .. x)
        end
    end)

    it("never overlaps icons, and the plate always covers them and the resting dock", function()
        local n = 8
        for x = 0, ns.Layout_RestWidth(n, O), 3 do
            local g = ns.Layout_Compute(n, O, x, 1)
            for i = 2, n do
                local room = (g[i].x - g[i].scale * O.size / 2) - (g[i - 1].x + g[i - 1].scale * O.size / 2)
                assert.near(O.gap, room, 1e-6)
            end
            assert.is_true(g.left <= 1e-6 and g.right >= ns.Layout_RestWidth(n, O) - 1e-6)
        end
    end)

    it("moves smoothly: no jumps when the mouse crosses from one icon to the next", function()
        local last
        for x = 0, ns.Layout_RestWidth(6, O), 0.25 do
            local g = ns.Layout_Compute(6, O, x, 1)
            local now = g[3].x
            if last then assert.is_true(math.abs(now - last) < 1) end
            last = now
        end
    end)

    it("shrinks the icons when they don't fit", function()
        assert.equal(36, ns.Layout_FitSize(10, O, 1000))
        local size = ns.Layout_FitSize(40, O, 1000)
        assert.near(1000, ns.Layout_RestWidth(40, { size = size, gap = 6, pad = 7 }), 1e-6)
    end)
end)
