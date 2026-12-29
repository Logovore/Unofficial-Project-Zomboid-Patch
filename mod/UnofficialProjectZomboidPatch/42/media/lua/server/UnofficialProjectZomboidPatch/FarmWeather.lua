-- Unofficial Project Zomboid Patch: crops notice the real temperature and the real sunshine.
--
-- Farming still asks the old weather script (server/Seasons/season.lua), which the game has switched off. So for crops, it is always sunny
-- and -1 °C. Most of them take damage from the cold all year, and aphids, flies and slugs never appear, because these need more than 10 °C.

if isClient() then return end

require("Seasons/season")
require("Farming/SFarmingSystem")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

---The game's weather channel speaks of clouds above this value.
local CLEAR_SKY = 0.4

-- The values that farming reads. At first these are the game's own, and later the ones from this file. If farming has another value,
-- another mod takes care of it.
---@type number
local lastTemperature = -1
local lastWeather = "sunny"

---@return string
local function getSunshine()
    local climate = getClimateManager()
    local isSunny = getGameTime():isDay() and climate:getCloudIntensity() <= CLEAR_SKY and climate:getPrecipitationIntensity() == 0
    return isSunny and "sunny" or "normal"
end

local function passOnWeather()
    if season.currentTemp == lastTemperature then
        lastTemperature = getClimateManager():getTemperature()
        -- The type checker only knows the -1, which is a whole number.
        ---@diagnostic disable-next-line: assign-type-mismatch
        season.currentTemp = lastTemperature
    end
    if getWorld():getWeather() == lastWeather then
        lastWeather = getSunshine()
        getWorld():setWeather(lastWeather)
    end
end

local originalEveryTenMinutes = SFarmingSystem.EveryTenMinutes

function SFarmingSystem:EveryTenMinutes()
    if season and Switches.isOn("FarmWeather") then passOnWeather() end
    originalEveryTenMinutes(self)
end
