-- Loading the addon in tests: the files in TOC order (like the game), each with ("Acoplao", ns).
function TocFiles()
    local files = {}
    for line in io.lines("Acoplao.toc") do
        line = line:gsub("\r", ""):gsub("%s+$", "")
        if line ~= "" and not line:match("^##") and line:match("%.lua$") then
            files[#files + 1] = (line:gsub("\\", "/"))
        end
    end
    return files
end

function LoadAddon()
    local ns = {}
    for _, f in ipairs(TocFiles()) do
        local chunk = assert(loadfile(f))
        chunk("Acoplao", ns)
    end
    return ns
end

-- Every frame that registered the event and has an OnEvent receives it (as if the game fired it).
function FireEvent(event, ...)
    for _, f in ipairs(WowMock.frames) do
        local handler = f._scripts.OnEvent
        if handler and f._events and f._events[event] then handler(f, event, ...) end
    end
end

-- ADDON_LOADED + PLAYER_ENTERING_WORLD, with fresh saved variables (or the ones passed in).
function StartAddon(ns, db)
    AcoplaoDB = db
    FireEvent("ADDON_LOADED", "Acoplao")
    FireEvent("PLAYER_ENTERING_WORLD")
    return ns
end
