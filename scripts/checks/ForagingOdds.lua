-- Test tool only, never part of the mod.
-- The game's own function for the odds, with a plant that can only be found by day, one that prefers the night, and one that doesn't care.

local time
function getGameTime() return { getTimeOfDay = function() return time end, getMonth = function() return 6 end } end
function getClimateManager()
    return {
        getSeason = function() return { getDawn = function() return 6 end, getDusk = function() return 21 end } end,
        getPrecipitationIntensity = function() return 0 end,
        getSnowStrength = function() return 0 end,
    }
end
function getPuddlesManager() return { getPuddlesSize = function() return 0 end } end

require("Foraging/forageSystem")
loadFix()

local months = { 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1 }
local function newDefinition(dayChance, nightChance)
    return { definition = { zones = { Forest = 10 }, validMonths = months, rainChance = 0, hasRainedChance = 0, snowChance = 0,
        dayChance = dayChance, nightChance = nightChance } }
end
local plants = { sunflower = newDefinition(0, -100), moth = newDefinition(-50, 50), stone = newDefinition(0, 0) }

---@return table<string, number> chances how much of all rolls each plant gets
local function getChances(atTime)
    time = atTime
    local chances = {}
    for name, plant in pairs(plants) do
        local _, rolls = forageSystem.processEntries("Forest", { [name] = plant })
        chances[name] = rolls
    end
    return chances
end

local noon, midnight = getChances(12), getChances(0)
checkBug("at noon, nobody finds what only shows by day, such as sunflower heads", noon.sunflower == 0, noon.sunflower)
checkBug("at noon, what shows by night is found more often than by day", noon.moth == 15, noon.moth)
check("at midnight, the chances stay as they are", midnight.sunflower == 0 and midnight.moth == 15, midnight.sunflower .. " " .. midnight.moth)
check("what doesn't care about the time has the same chance all day", noon.stone == 10 and midnight.stone == 10, noon.stone .. " " .. midnight.stone)
time = 12
check("without a time, and with true or false, the function answers as before", forageSystem.getTimeOfDayBonus(plants.moth.definition) == 0.5
    and forageSystem.getTimeOfDayBonus(plants.moth.definition, true) == 0.5 and forageSystem.getTimeOfDayBonus(plants.moth.definition, false) == 1.5)
