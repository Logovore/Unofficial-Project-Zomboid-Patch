-- Unofficial Project Zomboid Patch: foraging uses the odds for the day during the day.
--
-- forageSystem.processEntries() asks forageSystem.getTimeOfDay() for the time, and hands the answer, "isDay" or "isNight", to
-- forageSystem.getTimeOfDayBonus(). But that function waits for true or false. It takes any text for the night.

require("Foraging/forageSystem")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

local originalGetTimeOfDayBonus = forageSystem.getTimeOfDayBonus

---@type table<string, boolean>
local isDayByName = { isDay = true, isNight = false }

---@param definition umbrella.Foraging.ItemDefinition|umbrella.Foraging.CategoryDefinition
---@param isDay boolean|string|nil nil stands for the current time
---@return number factor
local function getTimeOfDayBonus(definition, isDay)
    if type(isDay) == "string" and Switches.isOn("ForagingOdds") then isDay = isDayByName[isDay] end

    -- With the fix off, the text goes on to the game's function.
    ---@diagnostic disable-next-line: param-type-mismatch
    return originalGetTimeOfDayBonus(definition, isDay)
end

local onlyByDay = { dayChance = 100, nightChance = 0 }
-- When the game's own function understands the text, the bug is gone.
---@diagnostic disable-next-line: param-type-mismatch
local dayFactor = originalGetTimeOfDayBonus(onlyByDay, "isDay")
if dayFactor ~= 2 then forageSystem.getTimeOfDayBonus = getTimeOfDayBonus end
