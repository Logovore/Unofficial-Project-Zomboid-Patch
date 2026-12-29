-- Unofficial Project Zomboid Patch: the settings of other mods stay when the game saves its options.
--
-- All mods keep their settings in one file. When the player accepts the options, the game writes the settings of the mods that are active.
-- For the others, it needs the lines that it has read before. But it reads them only when an active mod has settings, and it writes them
-- without line breaks. In both cases, the other mods start with their default settings the next time.

require("PZAPI/ModOptions")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

---@param line string "type|mod|setting|value"
---@return boolean
local function isOfActiveMod(line)
    local parts = luautils.split(line, "|")
    local options = PZAPI.ModOptions.Dict[parts[2]]
    return options ~= nil and options.dict[parts[3]] ~= nil
end

---@return string[]
local function readOtherLines()
    local lines, otherLines = GameFile.MOD_OPTIONS:lines(), {}
    for i = 0, lines:size() - 1 do
        ---@type string
        local line = lines:get(i)
        if line ~= "" and not isOfActiveMod(line) then otherLines[#otherLines + 1] = line .. "\r\n" end
    end
    return otherLines
end

local originalSave = PZAPI.ModOptions.save

function PZAPI.ModOptions:save()
    -- The game writes these lines after the ones of the active mods.
    if Switches.isOn("ModSettings") then PZAPI.ModOptions.OtherOptions = readOtherLines() end
    originalSave(self)
end
