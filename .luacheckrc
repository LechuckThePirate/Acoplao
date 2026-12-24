-- luacheck: Lua 5.1, the game's version. Runs in CI; locally:
--   luacheck -q -- Acoplao.lua Localization Modules Acoplao.test.lua test setupTests.lua
std = "lua51"
max_line_length = 160
codes = true

exclude_files = {
    "tools/",
    ".github/",
    "images/",
    ".claude/",
}

-- what the addon defines as globals
globals = {
    "AcoplaoDB",
    "SlashCmdList", "SLASH_ACOPLAO1", "SLASH_ACOPLAO2",
    "Acoplao_Key", "BINDING_NAME_ACOPLAO_OPEN",
}

-- the game's API and frames it uses
read_globals = {
    "C_AddOns", "C_Timer", "CreateFrame", "GameTooltip", "GetAddOnMetadata", "GetCursorPosition", "GetLocale", "GetTime",
    "IsMouseButtonDown", "IsShiftKeyDown", "LibStub", "Minimap", "MinimapBackdrop", "MinimapCluster", "PlaySoundFile", "STANDARD_TEXT_FONT",
    "UIParent", "hooksecurefunc", "issecurevariable", "strtrim",
}

-- tests (busted): they define and change the simulated game's globals on purpose
files["**/*.test.lua"] = { std = "+busted", globals = { "_G" }, allow_defined_top = true, ignore = { "111", "112", "113", "121", "122" } }
files["setupTests.lua"] = { std = "+busted", allow_defined_top = true, ignore = { "111", "112", "113", "121", "122" } }
files["test/"] = { std = "+busted", allow_defined_top = true, ignore = { "111", "112", "113", "121", "122", "131", "212" } }
