dofile("setupTests.lua")

local FAR = { 400, 450 } -- away from everything

describe("Dock", function()
    local ns, bar, a, b, c
    local function start(db)
        WowMock.Reset()
        ns = LoadAddon()
        a, b, c = WowMock.AddButton("AMinimapButton"), WowMock.AddButton("BMinimapButton"), WowMock.AddButton("LibDBIcon10_C")
        WowMock.cursor = FAR
        StartAddon(ns, db)
        bar = AcoplaoDock
        WowMock.Run(1)
    end

    -- puts the mouse on the resting place of the i-th icon
    local function hover(i)
        local along = 7 + 18 + (i - 1) * 42
        if bar:GetWidth() > bar:GetHeight() then
            WowMock.cursor = { bar:GetLeft() + along, bar:GetBottom() + 25 }
        else
            WowMock.cursor = { bar:GetLeft() + 25, bar:GetBottom() + bar:GetHeight() - along }
        end
    end
    local function leave() WowMock.cursor = FAR; WowMock.Run(1.5) end
    local function size(button) return button:GetScale() * 31 end
    local function offset(button)
        local _, _, _, x, y = button:GetPoint(1)
        return x * button:GetScale(), y * button:GetScale()
    end
    local function isAsleep()
        for _, f in ipairs(WowMock.frames) do
            if f._scripts.OnUpdate and f:IsShown() then return false end
        end
        return true
    end
    local function openFromMinimap()
        WowMock.cursor = { AcoplaoMinimapButton:GetCenter() }
        WowMock.Fire(AcoplaoMinimapButton, "OnEnter")
        WowMock.Run(0.5)
    end

    describe("floating", function()
        before_each(function() start() end)

        it("is the initial mode, closed, letting the mouse through and doing nothing", function()
            assert.equal("float", ns.db.mode)
            assert.equal(0, bar:GetAlpha())
            assert.is_false(a:IsMouseEnabled())
            assert.is_false(AcoplaoTrigger:IsShown())
            assert.is_true(isAsleep())
        end)

        it("opens next to the minimap icon with the mouse over it, and stays while the mouse is there", function()
            openFromMinimap()
            WowMock.Run(3)
            assert.equal(1, bar:GetAlpha())
            assert.is_true(a:IsMouseEnabled())
            assert.near(AcoplaoMinimapButton:GetLeft() - 4, bar:GetRight(), 1e-6)
        end)

        it("stays open crossing from the icon to the bar, and closes when the mouse leaves", function()
            openFromMinimap()
            WowMock.cursor = { bar:GetRight() + 2, bar:GetBottom() + 25 } -- the gap
            WowMock.Run(0.1)
            hover(2)
            WowMock.Run(2)
            assert.equal(1, bar:GetAlpha())
            assert.near(36 * 1.8, size(b), 0.01)
            leave()
            assert.equal(0, bar:GetAlpha())
            assert.near(36, size(b), 1e-6)
            assert.is_false(a:IsMouseEnabled())
            assert.is_true(isAsleep())
        end)

        it("waits the chosen time before closing", function()
            ns.db.closeDelay = 2
            openFromMinimap()
            WowMock.cursor = FAR
            WowMock.Run(1.8)
            assert.equal(1, bar:GetAlpha())
            WowMock.Run(1)
            assert.equal(0, bar:GetAlpha())
        end)

        it("sounds when it opens, when the mouse goes to another icon and when it closes; or not at all", function()
            local function visit()
                WowMock.sounds = {}
                openFromMinimap()
                hover(1)
                WowMock.Run(0.2)
                hover(2)
                WowMock.Run(0.2)
                leave()
                local names = {}
                for i, file in ipairs(WowMock.sounds) do names[i] = file:match("(%a+)%.ogg$") end
                return names
            end
            assert.are.same({ "Open", "Tick", "Close" }, visit())
            ns.db.sounds = false
            assert.are.same({}, visit())
        end)

        it("closes on a left click, without hiding the buttons, and opens again from the icon", function()
            openFromMinimap()
            hover(1)
            WowMock.Run(0.5)
            WowMock.Fire(a, "OnMouseUp", "LeftButton")
            WowMock.Run(1.5)
            assert.equal(0, bar:GetAlpha())
            assert.is_true(a:IsVisible())
            openFromMinimap()
            assert.equal(1, bar:GetAlpha())
        end)

        it("stays open on a right click: the addon may have opened a menu", function()
            openFromMinimap()
            hover(1)
            WowMock.Fire(a, "OnMouseUp", "RightButton")
            WowMock.Run(1.5)
            assert.equal(1, bar:GetAlpha())
        end)

        it("opens from the loose icon, to the side with more room", function()
            ns.db.floatIcon = true
            ns.db.iconPos = { x = -500, y = 0 }
            ns.Launchers_Update()
            WowMock.cursor = { AcoplaoLooseIcon:GetCenter() }
            WowMock.Fire(AcoplaoLooseIcon, "OnEnter")
            WowMock.Run(1)
            assert.equal(1, bar:GetAlpha())
            assert.near(AcoplaoLooseIcon:GetRight() + 4, bar:GetLeft(), 1e-6)
        end)
    end)

    describe("docked", function()
        before_each(function() start({ mode = "dock" }) end)

        it("waits out of the screen behind its tab, and comes out with the mouse at the edge", function()
            assert.is_true(bar:GetBottom() >= 900)
            assert.is_true(AcoplaoTrigger:IsShown())
            assert.is_true(isAsleep())
            WowMock.cursor = { 800, 899 }
            WowMock.Fire(AcoplaoTrigger, "OnEnter")
            WowMock.Run(1)
            assert.near(900 - 4 - 50, bar:GetBottom(), 1e-6)
            assert.is_false(AcoplaoTrigger:IsShown())
            assert.is_true(size(b) > 36)
            WowMock.cursor = { 800, 700 }
            WowMock.Run(1.5)
            assert.is_true(bar:GetBottom() >= 900)
            assert.is_true(isAsleep())
        end)

        it("does not close on a click", function()
            WowMock.cursor = { 800, 899 }
            WowMock.Fire(AcoplaoTrigger, "OnEnter")
            WowMock.Run(1)
            WowMock.Fire(b, "OnMouseUp", "LeftButton")
            WowMock.Run(1.5)
            assert.equal(1, bar:GetAlpha())
        end)

        it("works on the four edges: vertical on the sides, growing inwards", function()
            for edge, point in pairs({ TOP = { 800, 899 }, BOTTOM = { 800, 1 }, LEFT = { 1, 450 }, RIGHT = { 1599, 450 } }) do
                start({ mode = "dock", edge = edge })
                local vertical = edge == "LEFT" or edge == "RIGHT"
                assert.equal(vertical, bar:GetHeight() > bar:GetWidth(), edge)
                WowMock.cursor = point
                WowMock.Fire(AcoplaoTrigger, "OnEnter")
                WowMock.Run(1)
                assert.equal(1, bar:GetAlpha(), edge)
                local x, y = offset(b)
                assert.near(36 * 1.8, size(b), 0.01, edge)
                assert.is_true(bar:GetLeft() >= 0 and bar:GetRight() <= 1600 and bar:GetBottom() >= 0, edge)
                if edge == "TOP" then assert.is_true(y < 25) elseif edge == "BOTTOM" then assert.is_true(y > 25)
                elseif edge == "LEFT" then assert.is_true(x > 25) else assert.is_true(x < 25) end
                local _, ya = offset(a)
                if vertical then assert.is_true(ya > y, "the first one on top") end
            end
        end)

        it("pinned, it is always in view and still sleeps", function()
            ns.db.pinned = true
            ns.ApplySettings()
            WowMock.Run(1)
            assert.equal(1, bar:GetAlpha())
            assert.is_true(bar:GetBottom() < 900)
            assert.is_true(isAsleep())
            ns.db.pinned = false
            ns.ApplySettings()
            WowMock.Run(1)
            assert.is_true(bar:GetBottom() >= 900)
        end)

        it("dragging it takes it to the nearest edge", function()
            WowMock.cursor = { 800, 899 }
            WowMock.Fire(AcoplaoTrigger, "OnEnter")
            WowMock.Run(1)
            WowMock.mouseDown, WowMock.shift = true, true
            WowMock.Fire(a, "OnDragStart")
            WowMock.cursor = { 10, 300 }
            WowMock.Run(0.2)
            WowMock.mouseDown = false
            WowMock.Run(0.1)
            assert.equal("LEFT", ns.db.edge)
            local _, y = bar:GetCenter()
            assert.near(300, y, 1e-6)
        end)
    end)

    describe("in any mode", function()
        before_each(function() start({ mode = "dock", pinned = true }) end)

        it("takes the buttons off the minimap and lines them up by name", function()
            assert.are.same({ "AMinimapButton", "BMinimapButton", "LibDBIcon10_C" }, ns.Dock_Names())
            assert.equal(bar, a:GetParent())
            assert.near(42, offset(b) - offset(a), 1e-6)
            assert.near(36, size(a), 1e-6)
        end)

        it("raises above the plate the buttons with a fixed strata (LibDBIcon), and fixes it again on the way back", function()
            local d = WowMock.AddButton("LibDBIcon10_D")
            d:SetFixedFrameStrata(true)
            d:SetFixedFrameLevel(true)
            ns.Dock_Scan()
            assert.equal(bar:GetFrameStrata(), d:GetFrameStrata())
            assert.equal(8, d:GetFrameLevel())
            ns.Dock_SetIncluded("LibDBIcon10_D", false)
            assert.equal("MEDIUM", d:GetFrameStrata())
            assert.is_true(d:HasFixedFrameStrata())
            assert.is_true(d:HasFixedFrameLevel())
        end)

        it("ignores the addon when it places its button around the minimap again", function()
            a:ClearAllPoints()
            a:SetPoint("CENTER", Minimap, "CENTER", 10, 10)
            assert.equal(1, a:GetNumPoints())
            assert.equal(bar, (select(2, a:GetPoint(1))))
        end)

        it("closes the gap when a button hides, and hides with the last one", function()
            local width = bar:GetWidth()
            b:Hide()
            assert.are.same({ "AMinimapButton", "LibDBIcon10_C" }, ns.Dock_Names())
            assert.near(width - 42, bar:GetWidth(), 1e-6)
            a:SetShown(false)
            c:Hide()
            assert.is_false(bar:IsShown())
            b:Show()
            assert.is_true(bar:IsShown())
        end)

        it("shows the buttons their addon hides if asked to, and hides them again without the option", function()
            local d = WowMock.AddButton("DMinimapButton")
            d:Hide()
            ns.Dock_Scan()
            assert.equal(3, ns.Dock_Count())
            assert.is_true(ns.Dock_Known()[4].hidden)
            ns.db.showHidden = true
            ns.ApplySettings()
            assert.equal(4, ns.Dock_Count())
            d:Hide() -- its addon insists
            assert.equal(4, ns.Dock_Count())
            assert.is_true(d:IsShown())
            ns.db.showHidden = false
            ns.ApplySettings()
            assert.equal(3, ns.Dock_Count())
            assert.is_false(d:IsShown())
            d:Show()
            assert.equal(4, ns.Dock_Count())
        end)

        it("a hidden button goes back hidden to the minimap", function()
            ns.db.showHidden = true
            ns.ApplySettings()
            b:Hide()
            ns.Dock_SetIncluded("BMinimapButton", false)
            assert.equal(Minimap, b:GetParent())
            assert.is_false(b:IsShown())
        end)

        it("dragging an icon changes the order, which is remembered along with absent buttons", function()
            ns.db.order = { "AMinimapButton", "Gone", "BMinimapButton", "LibDBIcon10_C" }
            ns.Dock_Refresh()
            WowMock.mouseDown = true
            hover(1)
            WowMock.Fire(a, "OnDragStart")
            hover(3)
            WowMock.Run(0.1)
            WowMock.mouseDown = false
            WowMock.Run(1)
            assert.are.same({ "BMinimapButton", "LibDBIcon10_C", "AMinimapButton" }, ns.Dock_Names())
            assert.are.same({ "BMinimapButton", "Gone", "LibDBIcon10_C", "AMinimapButton" }, ns.db.order)
            assert.equal(1, a:GetAlpha())
        end)

        it("drags without the game's OnDragStart, and the drop is not a click", function()
            hover(1)
            WowMock.mouseDown = true
            WowMock.Fire(a, "OnMouseDown", "LeftButton")
            WowMock.Run(0.1)
            assert.equal("AMinimapButton", ns.Dock_Names()[1], "a still press is not a drag")
            assert.is_true(a:IsMouseEnabled())
            hover(2)
            WowMock.Run(0.1)
            assert.is_false(a:IsMouseEnabled())
            WowMock.mouseDown = false
            WowMock.Run(0.1)
            assert.are.same({ "BMinimapButton", "AMinimapButton", "LibDBIcon10_C" }, ns.Dock_Names())
            assert.is_true(a:IsMouseEnabled())
            hover(3)
            WowMock.Run(0.1)
            assert.equal("AMinimapButton", ns.Dock_Names()[2], "released")
        end)

        it("the dragged icon follows the mouse, bigger and above the others, which dim; then it goes to its place", function()
            hover(1)
            WowMock.mouseDown = true
            WowMock.Fire(a, "OnMouseDown", "LeftButton")
            WowMock.Run(0.1)
            hover(2)
            WowMock.cursor[2] = WowMock.cursor[2] - 40 -- out of the row, but still close
            WowMock.Run(1)
            local x, y = offset(a)
            assert.near(WowMock.cursor[1], bar:GetLeft() + x, 1e-6)
            assert.near(WowMock.cursor[2], bar:GetBottom() + y, 1e-6)
            assert.is_true(size(a) > size(b) and a:GetFrameLevel() > b:GetFrameLevel())
            assert.near(36, size(b), 1e-6)
            assert.equal(1, a:GetAlpha())
            assert.is_true(b:GetAlpha() < 1)
            WowMock.mouseDown = false
            WowMock.Run(0.1)
            WowMock.cursor = FAR
            WowMock.Run(1.5)
            assert.near(42, offset(a) - offset(b), 1e-6)
            assert.near(36, size(a), 1e-6)
            assert.equal(1, b:GetAlpha())
            assert.equal(a:GetFrameLevel(), b:GetFrameLevel())
            assert.is_true(isAsleep())
        end)

        it("an icon dropped away from the bar leaves it, and can be put back", function()
            hover(2)
            WowMock.mouseDown = true
            WowMock.Fire(b, "OnMouseDown", "LeftButton")
            WowMock.Run(0.1)
            WowMock.cursor = FAR
            WowMock.Run(0.3)
            assert.equal("Release to take it out", GameTooltip:GetText())
            assert.equal(3, ns.Dock_Count(), "not until it is dropped")
            WowMock.sounds = {}
            WowMock.mouseDown = false
            WowMock.Run(0.1)
            assert.are.same({ "AMinimapButton", "LibDBIcon10_C" }, ns.Dock_Names())
            assert.are.same({ "Interface\\AddOns\\Acoplao\\Media\\Pop.ogg" }, WowMock.sounds)
            assert.equal(Minimap, b:GetParent())
            assert.equal(1, b:GetScale())
            assert.is_true(ns.db.excluded.BMinimapButton)
            assert.equal(1, a:GetAlpha())
            WowMock.Run(2)
            assert.is_true(isAsleep())
            ns.Dock_SetIncluded("BMinimapButton", true)
            assert.equal(3, ns.Dock_Count())
        end)

        it("an icon that comes back to the bar before the drop stays", function()
            hover(1)
            WowMock.mouseDown = true
            WowMock.Fire(a, "OnMouseDown", "LeftButton")
            WowMock.cursor = FAR
            WowMock.Run(0.3)
            hover(3)
            WowMock.Run(0.1)
            assert.is_false(GameTooltip:IsShown())
            WowMock.mouseDown = false
            WowMock.Run(1)
            assert.are.same({ "BMinimapButton", "LibDBIcon10_C", "AMinimapButton" }, ns.Dock_Names())
        end)

        it("dragging Acoplao's own button out unchecks its option", function()
            ns.db.ownButton = true
            ns.ApplySettings()
            assert.equal(4, ns.Dock_Count())
            ns.Dock_TakeOut("AcoplaoBarButton")
            assert.is_false(ns.db.ownButton)
            assert.equal(3, ns.Dock_Count())
        end)

        it("drags in a client where IsMouseButtonDown never says yes, until the global mouse up", function()
            hover(1)
            WowMock.Fire(a, "OnMouseDown", "LeftButton")
            hover(3)
            WowMock.Run(0.2)
            FireEvent("GLOBAL_MOUSE_UP", "LeftButton")
            assert.equal("AMinimapButton", ns.Dock_Names()[3])
            hover(1)
            WowMock.Run(0.1)
            assert.equal("AMinimapButton", ns.Dock_Names()[3])
        end)

        it("does not drag anything when locked", function()
            ns.db.locked = true
            WowMock.mouseDown = true
            WowMock.Fire(a, "OnDragStart")
            hover(3)
            WowMock.Run(0.1)
            assert.equal("AMinimapButton", ns.Dock_Names()[1])
        end)

        it("bounces the clicked icon and lands it where it was", function()
            local _, y = offset(a)
            WowMock.Fire(a, "OnMouseUp", "LeftButton")
            WowMock.Run(0.1)
            assert.are_not.equal(y, (select(2, offset(a))))
            WowMock.Run(1)
            assert.near(y, (select(2, offset(a))), 1e-6)
        end)

        it("gives an excluded button back to the minimap as it was, and takes it again", function()
            local drag = function() end
            local d = WowMock.AddButton("DMinimapButton")
            d:SetScript("OnDragStart", drag)
            ns.Dock_Scan()
            assert.are_not.equal(drag, d:GetScript("OnDragStart"))
            ns.db.mode = "float" -- closed: its buttons don't catch the mouse
            ns.ApplySettings()
            WowMock.Run(1)
            ns.Dock_SetIncluded("DMinimapButton", false)
            assert.equal(Minimap, d:GetParent())
            assert.is_true(d:IsMouseEnabled())
            assert.equal(1, d:GetScale())
            assert.equal(drag, d:GetScript("OnDragStart"))
            assert.are.same({ "CENTER", Minimap, "CENTER", 80, 0 }, { d:GetPoint(1) })
            assert.equal(17, d.testIcon:GetWidth())
            assert.equal(1, d.testRing:GetAlpha())
            ns.Dock_SetIncluded("DMinimapButton", true)
            assert.equal(bar, d:GetParent())
        end)

        it("square icons lose the ring and the backing; without the option they get them back", function()
            assert.equal(0, a.testRing:GetAlpha())
            assert.equal(0, a.testBacking:GetAlpha())
            assert.is_not_nil(a.testIcon._mask)
            ns.db.square = false
            ns.ApplySettings()
            assert.equal(1, a.testRing:GetAlpha())
            assert.is_nil(a.testIcon._mask)
            assert.equal(17, a.testIcon:GetWidth())
        end)

        it("moves the addon's tooltip to the free side of the bar", function()
            a:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self) GameTooltip:Show() end)
            WowMock.Fire(a, "OnEnter")
            assert.are.same({ "TOP", a, "BOTTOM", 0, -8 }, { GameTooltip:GetPoint(1) })
        end)
    end)

    describe("in the other styles", function()
        local function center(button)
            local x, y = offset(button)
            return bar:GetLeft() + x, bar:GetBottom() + y
        end
        local function each(run)
            for i = 2, #ns.STYLES do
                start({ style = ns.STYLES[i] })
                run(ns.STYLES[i])
            end
        end

        it("opens from the icon, magnifies in place, closes and goes to sleep", function()
            each(function()
                assert.equal(0, bar:GetAlpha())
                assert.is_true(isAsleep())
                openFromMinimap()
                WowMock.Run(1)
                assert.equal(1, bar:GetAlpha())
                assert.is_true(b:IsMouseEnabled())
                local x, y = center(b)
                WowMock.cursor = { x, y }
                WowMock.Run(2)
                assert.equal(1, bar:GetAlpha())
                assert.near(36 * 1.8, size(b), 0.6)
                assert.is_true(b:GetFrameLevel() > a:GetFrameLevel())
                local x2, y2 = center(b)
                assert.near(x, x2, 6) -- the portal's icons float a little
                assert.near(y, y2, 6)
                WowMock.Fire(b, "OnMouseUp", "LeftButton")
                WowMock.Run(1.5)
                assert.equal(0, bar:GetAlpha())
                assert.is_false(b:IsMouseEnabled())
                leave()
                assert.is_true(isAsleep())
            end)
        end)

        it("reorders by dragging, and takes out what is dropped far away", function()
            each(function()
                openFromMinimap()
                WowMock.Run(1)
                local ax, ay = center(a)
                local cx, cy = center(c)
                WowMock.cursor = { ax, ay }
                WowMock.Fire(a, "OnDragStart")
                WowMock.cursor = { cx, cy }
                WowMock.Run(0.3)
                WowMock.Fire(a, "OnDragStop")
                assert.equal("AMinimapButton", ns.Dock_Names()[3])
                WowMock.Fire(a, "OnDragStart")
                WowMock.cursor = FAR
                WowMock.Run(0.1)
                WowMock.Fire(a, "OnDragStop")
                assert.are.same({ "BMinimapButton", "LibDBIcon10_C" }, ns.Dock_Names())
                assert.equal(Minimap, a:GetParent())
                assert.equal(1, a:GetAlpha())
            end)
        end)

        it("the key opens it around the mouse and keeps it open while it is down", function()
            start({ style = "radial" })
            WowMock.cursor = { 600, 400 }
            Acoplao_Key("down")
            WowMock.Run(1)
            assert.near(600, (bar:GetCenter()), 1)
            WowMock.cursor = { 1000, 100 }
            WowMock.Run(3)
            assert.equal(1, bar:GetAlpha())
            Acoplao_Key("up")
            WowMock.Run(1.5)
            assert.equal(0, bar:GetAlpha())
            assert.is_true(isAsleep())
        end)

        it("the wheel turns the ring", function()
            start({ style = "minimap" })
            openFromMinimap()
            WowMock.Run(1)
            local x, y = center(a)
            for _, f in ipairs(WowMock.frames) do WowMock.Fire(f, "OnMouseWheel", 1) end
            WowMock.Run(1)
            local x2, y2 = center(a)
            assert.is_true(math.abs(x - x2) + math.abs(y - y2) > 20)
        end)

        it("only live in floating mode: choosing one leaves the dockbar, and the dockbar brings back the bar", function()
            start({ mode = "dock" })
            SlashCmdList.ACOPLAO("style chest")
            assert.equal("float", ns.db.mode)
            assert.equal("chest", ns.db.style)
            ns.SetMode("dock")
            assert.equal("bar", ns.db.style)
            ns.SetStyle("bar")
            assert.equal("dock", ns.db.mode)
            assert.equal(1, a:GetAlpha())
        end)
    end)
end)
