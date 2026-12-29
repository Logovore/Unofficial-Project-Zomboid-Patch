-- Test tool only, never part of the mod.
-- The game's own code loads small test mods here, first as a server, and then as the game of a player who joins it. The server kicks the
-- player if their Lua checksums are different. This fix has no switch, so it also works in the run "with the fix off".

IS_FIXED = HAS_MOD

---@param id string
---@param settings string more lines for mod.info
---@param files table<string, string> the text of each file in the folder "media"
local function writeMod(id, settings, files)
    writeFile("mods/" .. id .. "/42/mod.info", "name=" .. id .. "\nid=" .. id .. "\n" .. settings)
    for path, text in pairs(files) do writeFile("mods/" .. id .. "/42/media/" .. path, text) end
end

---A mod with files that the server compares.
---@param id string
local function writeContentMod(id)
    writeMod(id, "", { ["lua/shared/" .. id .. ".lua"] = "-- " .. id, ["registries.lua"] = 'filesRun = (filesRun or "") .. "' .. id .. ' "' })
end

---@param id string
---@param requiredMod string?
local function writeTranslationMod(id, requiredMod)
    writeMod(id, requiredMod and "require=" .. requiredMod .. "\n" or "", { ["lua/shared/Translate/EN/UI.json"] = '{ "UI_' .. id .. '": "" }' })
end

for _, id in pairs({ "First", "Second", "Third", "Extra" }) do writeContentMod(id) end
writeTranslationMod("Text")
for _, id in pairs({ "Third", "Extra" }) do writeTranslationMod("TextFor" .. id, id) end
if HAS_MOD then
    writeMod("UnofficialProjectZomboidPatch", "", {})
    -- At its own place in the mod, because the game finds it only there.
    writeFile("mods/" .. FIX_FILE:match("UnofficialProjectZomboidPatch/42/.+$"), readFile(FIX_FILE))
end

local SERVER_MODS = HAS_MOD and "First;UnofficialProjectZomboidPatch;Second;Third" or "First;Second;Third"
local _, serverChecksum = loadServerMods(SERVER_MODS, "server", SERVER_MODS)

---Lets a player join the server.
---@param mainMenuMods string[]
---@param setting string? the server's setting, if somebody has changed it since the server has started
---@return boolean isKicked
---@return string order the mods in the player's game
local function join(mainMenuMods, setting)
    local lines = {}
    for i = 1, #mainMenuMods do lines[i] = "    mod = \\" .. mainMenuMods[i] .. "," end
    writeFile("mods/default.txt", "VERSION = 1,\n\nmods\n{\n" .. table.concat(lines, "\n") .. "\n}\n")

    local order, checksum, game = loadServerMods(SERVER_MODS, "client", setting or SERVER_MODS)
    local filesRun = game.filesRun:trim():split(" ")
    table.sort(filesRun)
    SAME("each registries.lua runs once", table.concat(filesRun, " "))
    for i = 1, #mainMenuMods do check(mainMenuMods[i] .. " is there", order:contains(mainMenuMods[i]), order) end
    return checksum ~= serverChecksum, order
end

check("a player without mods gets in", not join({}))
check("a translation mod that needs no other mod does no harm", not join({ "Text" }))
checkBug("the server kicks you because of a translation mod that needs one of its mods", join({ "TextForThird" }))
checkBug("the server kicks you because of a translation mod that needs a mod that isn't on the server", join({ "TextForExtra" }))
checkBug("the same with several translation mods", join({ "Text", "TextForThird", "TextForExtra" }))
check("a new order in the server's setting changes nothing until the server restarts", not join({}, "Third;Second;First"))
