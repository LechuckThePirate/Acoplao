dofile("setupTests.lua")

describe("Locale", function()
    it("has a Spanish translation for every key used, and no leftovers", function()
        local ns = LoadAddon()
        local used, missing, unused = {}, {}, {}
        for _, path in ipairs(TocFiles()) do
            if path ~= "Localization/Locale.lua" then
                local f = io.open(path, "r")
                for key in f:read("*a"):gmatch('L%["(.-)"%]') do used[key] = true end
                f:close()
            end
        end
        for key in pairs(used) do if not ns.L_ES[key] then missing[#missing + 1] = key end end
        for key in pairs(ns.L_ES) do if not used[key] then unused[#unused + 1] = key end end
        assert.are.same({}, missing)
        assert.are.same({}, unused)
    end)
end)
