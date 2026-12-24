dofile("setupTests.lua")

describe("Launchers", function()
    local ns
    before_each(function()
        WowMock.Reset()
        ns = LoadAddon()
        WowMock.AddButton("AMinimapButton")
        StartAddon(ns)
    end)

    it("the minimap icon stays on the minimap and is not offered for the bar", function()
        assert.equal(Minimap, AcoplaoMinimapButton:GetParent())
        assert.is_true(AcoplaoMinimapButton:IsShown())
        assert.are.same({ "AMinimapButton" }, ns.Dock_Names())
        assert.equal(1, #ns.Dock_Known())
    end)

    it("a click opens the preferences", function()
        WowMock.Fire(AcoplaoMinimapButton, "OnClick", "LeftButton")
        assert.is_true(ns.Prefs_IsShown())
    end)

    it("Acoplao's button can be included in the bar, where it opens the preferences; the minimap icon stays", function()
        ns.db.ownButton = true
        ns.ApplySettings()
        ns.Dock_Scan()
        assert.equal(2, ns.Dock_Count())
        assert.equal(1, #ns.Dock_Known())
        assert.equal(AcoplaoDock, AcoplaoBarButton:GetParent())
        assert.equal(Minimap, AcoplaoMinimapButton:GetParent())
        WowMock.Fire(AcoplaoBarButton, "OnClick", "LeftButton")
        assert.is_true(ns.Prefs_IsShown())
        ns.db.ownButton = false
        ns.db.showHidden = true
        ns.ApplySettings()
        assert.equal(1, ns.Dock_Count())
        assert.is_false(AcoplaoBarButton:IsShown())
        ns.db.ownButton = true
        ns.ApplySettings()
        assert.equal(2, ns.Dock_Count())
    end)

    it("without the minimap icon the loose one appears, so the floating bar can always be opened", function()
        assert.is_nil(AcoplaoLooseIcon)
        SlashCmdList.ACOPLAO("minimap")
        assert.is_false(AcoplaoMinimapButton:IsShown())
        assert.is_true(AcoplaoLooseIcon:IsShown())
        SlashCmdList.ACOPLAO("mode")
        assert.equal("dock", ns.db.mode)
        assert.is_false(AcoplaoLooseIcon:IsShown())
    end)
end)
