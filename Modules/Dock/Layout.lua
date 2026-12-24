local _, ns = ...

-- The dock's geometry, without frames (so it can be tested). Everything is measured from the left edge of the dock
-- AT REST, and the magnification is computed from the resting positions too, never from the magnified ones: the icon
-- sizes depend only on where the mouse is, so nothing trembles. The magnified row is then shifted so that the point
-- under the mouse stays where it was, which keeps each icon reachable at its resting place.
--
-- o = { size =, gap =, pad =, magnify = }

local REACH = 2.6 -- icons to each side that the magnification reaches

function ns.Layout_RestWidth(n, o)
    return 2 * o.pad + n * o.size + math.max(n - 1, 0) * o.gap
end

-- Which slot (1..n) is at x, at rest.
function ns.Layout_SlotAt(n, o, x)
    local index = math.floor((x - o.pad + o.gap / 2) / (o.size + o.gap)) + 1
    return math.max(1, math.min(n, index))
end

-- The icon size that makes n icons fit in maxWidth (never bigger than the chosen one).
function ns.Layout_FitSize(n, o, maxWidth)
    if n == 0 or ns.Layout_RestWidth(n, o) <= maxWidth then return o.size end
    return math.max(8, (maxWidth - 2 * o.pad - (n - 1) * o.gap) / n)
end

-- mouse: x of the mouse. amount: 0 (at rest) to 1 (fully magnified), for the animation.
-- Fills and returns out = { left =, right =, [i] = { x = center, scale = } }.
function ns.Layout_Compute(n, o, mouse, amount, out)
    out = out or {}
    local pitch = o.size + o.gap
    local start = o.pad - o.gap / 2 -- where the first slot begins (each slot includes half a gap on each side)
    local reach = REACH * pitch
    local x = start
    local under = mouse -- where the point under the mouse ends up before shifting
    for i = 1, n do
        local slotStart = start + (i - 1) * pitch
        local distance = math.abs(slotStart + pitch / 2 - mouse)
        local scale = 1
        if distance < reach then
            scale = 1 + (o.magnify - 1) * amount * (1 + math.cos(math.pi * distance / reach)) / 2
        end
        local width = o.size * scale + o.gap
        local slot = out[i] or {}
        out[i] = slot
        slot.x, slot.scale = x + width / 2, scale
        if mouse >= slotStart and mouse <= slotStart + pitch then
            under = x + (mouse - slotStart) / pitch * width
        end
        x = x + width
    end
    if mouse > start + n * pitch then under = x + mouse - (start + n * pitch) end

    local shift = mouse - under
    for i = 1, n do out[i].x = out[i].x + shift end
    out.left, out.right = shift, x + start + shift
    return out
end

-- Height of the bounce (in icon sides) at progress 0..1: two hops, the second one lower.
function ns.Layout_Bounce(progress)
    if progress <= 0 or progress >= 1 then return 0 end
    return math.abs(math.sin(2 * math.pi * progress)) * (1 - progress) * 0.5
end
