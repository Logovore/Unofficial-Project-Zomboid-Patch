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
-- A file that the game has saved before: with a new value for the setting of the boats, and with the old one among others on one line.
local oldLine = "slider|Trains|speed|0.4textentry|Trains|name|multipletickbox|Trains|days|true false tickbox|Boats|wake|truekeybind|Cars|horn|35"
writeFile({ "tickbox|Boats|wake|false", oldLine, "textentry|Notes|text|one|two|three" })
local trains = PZAPI.ModOptions:create("Trains", "Trains")
local speed = trains:addSlider("speed", "Speed", 0, 1, 0.1, 1, "")
local days = trains:addMultipleTickBox("days", "Days", "")
days:addTickBox("Monday", false)
days:addTickBox("Tuesday", true)
PZAPI.ModOptions:load()
checkBug("settings that are on one line start with their default values", speed.value == 1 and not days:getValue(1), speed.value)
if IS_FIXED then
    check("settings that were on one line have their values again", speed.value == 0.4 and days:getValue(1) and not days:getValue(2), speed.value)
    check("the newer value of a setting counts", options:getOption("wake").value == false, file)
    PZAPI.ModOptions:save()
    local others = { "textentry|Trains|name|", "keybind|Cars|horn|35", "textentry|Notes|text|one|two|three" }
    check("all of them are on lines of their own", countFound(others) == 3 and #getLines() == 6, file)
end
check("no errors", #errors == 0, errors[1])
