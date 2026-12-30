-- Unofficial Project Zomboid Patch: the settings of other mods stay when the game saves its options.
--
-- All mods keep their settings in one file, each on its own line as "type|mod|setting|value". When the player accepts the options, the game
-- writes the settings of the mods that are active. For the others, it needs the lines that it has read before. But it reads them only when
-- an active mod has settings, and it writes them without line breaks. In both cases, the other mods start with their default settings the
-- next time.

require("PZAPI/ModOptions")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

---The types of settings that the game saves. One of them ends with another one, so the longer one comes first.
local settingTypes = { "multipletickbox", "tickbox", "textentry", "combobox", "colorpicker", "keybind", "slider" }

---@param text string the value of a setting and the type of the next one, such as "0.4tickbox"
---@return string? separated the same with a line break between them. nil if the text doesn't end with a type
local function separateValueAndType(text)
    for i = 1, #settingTypes do
        local value = text:match("^(.*)" .. settingTypes[i] .. "$")
        if value then return value .. "\n" .. settingTypes[i] end
    end
    return nil
end

---A file that was saved without this fix can have many settings on one line: "slider|Clocks|volume|0.4tickbox|Clocks|tick|false".
---@param line string
---@return string[] settings each as a line of its own
local function separateSettings(line)
    local parts = luautils.split(line, "|")
    if #parts <= 4 then return { line } end

    for i = 4, #parts - 1, 3 do
        local separated = separateValueAndType(parts[i])
        -- A text that the player has typed can have a "|" in it.
        if not separated then return { line } end

        parts[i] = separated
    end
    return luautils.split(table.concat(parts, "|"), "\n")
end

---@return string[] settings each as a line of its own
---@return boolean hasJoinedLine true if the file has several settings on one line
local function readSettings()
    local lines, settings, isKnown, hasJoinedLine = GameFile.MOD_OPTIONS:lines(), {}, {}, false
    for i = 0, lines:size() - 1 do
        local separated = separateSettings(lines:get(i))
        if #separated > 1 then hasJoinedLine = true end
        for j = 1, #separated do
            local parts = luautils.split(separated[j], "|")
            local name = tostring(parts[2]) .. "|" .. tostring(parts[3])
            -- The game writes the settings of active mods first. So when a setting is there twice, the first one is newer.
            if #parts > 0 and not isKnown[name] then
                isKnown[name] = true
                settings[#settings + 1] = separated[j]
            end
        end
    end
    return settings, hasJoinedLine
end

---@param setting string "type|mod|setting|value"
---@return boolean
local function isOfActiveMod(setting)
    local parts = luautils.split(setting, "|")
    local options = PZAPI.ModOptions.Dict[parts[2]]
    return options ~= nil and options.dict[parts[3]] ~= nil
end

local originalLoad = PZAPI.ModOptions.load

function PZAPI.ModOptions:load()
    if Switches.isOn("ModSettings") then
        local settings, hasJoinedLine = readSettings()
        -- The game can only read a setting that is on a line of its own.
        local writer = hasJoinedLine and GameFile.MOD_OPTIONS:writer()
        if writer then
            for i = 1, #settings do writer:write(settings[i] .. "\r\n") end
            writer:close()
        end
    end
    originalLoad(self)
end

local originalSave = PZAPI.ModOptions.save

function PZAPI.ModOptions:save()
    if Switches.isOn("ModSettings") then
        local settings, otherLines = readSettings(), {}
        for i = 1, #settings do
            if not isOfActiveMod(settings[i]) then otherLines[#otherLines + 1] = settings[i] .. "\r\n" end
        end
        -- The game writes these lines after the ones of the active mods.
        PZAPI.ModOptions.OtherOptions = otherLines
    end
    originalSave(self)
end
