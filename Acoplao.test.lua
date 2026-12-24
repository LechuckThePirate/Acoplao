dofile("setupTests.lua")

describe("Acoplao", function()
    local ns
    before_each(function()
        WowMock.Reset()
        ns = LoadAddon()
        WowMock.AddButton("AMinimapButton")
        WowMock.AddButton("LibDBIcon10_B")
        StartAddon(ns)
    end)

    local function run(msg) SlashCmdList.ACOPLAO(msg) end
    local function lastLine() return WowMock.printed[#WowMock.printed] end

    it("/acoplao opens and closes the preferences, which list the buttons", function()
        run("")
        assert.is_true(ns.Prefs_IsShown())
        local listed = {}
        for _, f in ipairs(WowMock.frames) do
            if f._kind == "CheckButton" and f.name and f:IsShown() then listed[f.name] = f end
        end
        assert.is_true(listed.LibDBIcon10_B:GetChecked())
        listed.LibDBIcon10_B:SetChecked(false)
        WowMock.Fire(listed.LibDBIcon10_B, "OnClick")
        assert.are.same({ "AMinimapButton" }, ns.Dock_Names())
        run("prefs")
        assert.is_false(ns.Prefs_IsShown())
    end)

    it("a slider changes the bar at once", function()
        run("")
        local slider = WowMock.frames[1]
        for _, f in ipairs(WowMock.frames) do
            if f._kind == "Slider" then slider = f break end
        end
        slider:SetValue(48)
        assert.equal(48, ns.db.size)
        assert.near(48, AMinimapButton:GetScale() * 31, 1e-6)
        run("reset")
        assert.equal(36, ns.db.size)
    end)

    it("add and remove work with any frame by name", function()
        local odd = CreateFrame("Button", "OddThing", UIParent)
        odd:SetSize(20, 20)
        run("add OddThing")
        assert.equal(3, ns.Dock_Count())
        run("remove OddThing")
        assert.equal(2, ns.Dock_Count())
        assert.equal(UIParent, odd:GetParent())
        run("add Nothing")
        assert.matches("no button called Nothing", lastLine())
    end)

    it("prints the usage for an unknown command", function()
        run("whatever")
        assert.matches("Usage", lastLine())
        run("add")
        assert.matches("Usage", lastLine())
    end)

    it("warns when another addon gathers the buttons too", function()
        WowMock.Reset()
        WowMock.loaded.MBB = true
        StartAddon(LoadAddon())
        assert.matches("MBB is also gathering", lastLine())
    end)

    it("keeps the saved settings and fills in the missing ones", function()
        WowMock.Reset()
        ns = StartAddon(LoadAddon(), { size = 50, order = "broken" })
        assert.equal(50, ns.db.size)
        assert.are.same({}, ns.db.order)
        assert.equal(1.8, ns.db.magnify)
    end)
end)
