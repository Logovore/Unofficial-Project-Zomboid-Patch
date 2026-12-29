-- Test tool only, never part of the mod.
-- The file with the settings of all mods, with the game's own code that reads and writes it.

local file = ""
local function getLines()
    local lines = {}
    for line in file:gmatch("[^\r\n]+") do lines[#lines + 1] = line end
    return lines
end
GameFile = { MOD_OPTIONS = {
    -- The game goes through the lines as a Java list, with iter().
    lines = function() return javaList(getLines()) end,
    writer = function()
        local parts = {}
        return { write = function(_, text) parts[#parts + 1] = text end, close = function() file = table.concat(parts) end }
    end,
} }
function iter(list)
    local i = -1
    return function()
        i = i + 1
        if i < list:size() then return i, list:get(i) end
        return nil
    end
end

require("luautils")
require("PZAPI/ModOptions")
loadFix()

local clocks = { "tickbox|Clocks|tick|false", "slider|Clocks|volume|0.4" }
local boats = { "tickbox|Boats|wake|true" }
---@param ... string[] lists of lines
local function writeFile(...)
    local parts = {}
    for _, lines in ipairs({ ... }) do
        for i = 1, #lines do parts[#parts + 1] = lines[i] .. "\r\n" end
    end
    file = table.concat(parts)
end
---@param lines string[]
---@return integer count how many of these lines are in the file, each on a line of its own
local function countFound(lines)
    local found, count = {}, 0
    local now = getLines()
    for i = 1, #now do found[now[i]] = true end
    for i = 1, #lines do if found[lines[i]] then count = count + 1 end end
    return count
end

-- No active mod has settings. Then the game doesn't read the file at its start.
writeFile(clocks, boats)
PZAPI.ModOptions:save()
checkBug("without an active mod that has settings, the settings of all mods are gone", file == "", file)
if IS_FIXED then check("they are all there", countFound(clocks) == 2 and countFound(boats) == 1, file) end

-- One active mod has settings, and the player changes one of them.
writeFile(clocks, boats)
local options = PZAPI.ModOptions:create("Boats", "Boats")
options:addTickBox("wake", "Wake", true, "")
PZAPI.ModOptions:load()
check("the game reads the setting of the active mod", options:getOption("wake").value == true)
options:getOption("wake").value = false
PZAPI.ModOptions:save()
check("it saves the change", file:contains("tickbox|Boats|wake|false\r\n") and not file:contains("tickbox|Boats|wake|true"), file)
checkBug("the settings of the other mods end up on one line", countFound(clocks) == 0, file)
if IS_FIXED then
    check("they are all there, each on its own line", countFound(clocks) == 2 and #getLines() == 3, file)
    local saved = file
    PZAPI.ModOptions:load()
    PZAPI.ModOptions:save()
    check("saving again changes nothing", file == saved, file)
end
check("no errors", #errors == 0, errors[1])
