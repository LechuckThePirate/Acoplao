dofile("setupTests.lua")

describe("Finder", function()
    local ns
    before_each(function() WowMock.Reset(); ns = LoadAddon(); StartAddon(ns) end)

    it("finds LibDBIcon and hand-made buttons, and leaves pins and Blizzard's buttons", function()
        WowMock.secure.MinimapZoomIn = true
        for _, name in ipairs({ "LibDBIcon10_Questie", "FabrikaoMinimapButton", "MinimapZoomIn", "TTMinimapButton3",
            "QuestieFrame12", "HandyNotesPin4", "SomeOtherButton" }) do
            CreateFrame("Button", name, Minimap)
        end
        CreateFrame("Frame", "SparklesMinimapHolder", Minimap)
        CreateFrame("Button", nil, Minimap)
        CreateFrame("Button", "LibDBIcon10_Secure", Minimap)._protected = true
        local names = {}
        for name in pairs(ns.Finder_Scan()) do names[#names + 1] = name end
        table.sort(names)
        assert.are.same({ "FabrikaoMinimapButton", "LibDBIcon10_Questie" }, names)
    end)

    it("names the buttons after their addon", function()
        assert.equal("Questie", ns.Finder_Label("LibDBIcon10_Questie"))
        assert.equal("Fabrikao", ns.Finder_Label("FabrikaoMinimapButton"))
        assert.equal("MinimapThing", ns.Finder_Label("MinimapThing"))
    end)
end)
