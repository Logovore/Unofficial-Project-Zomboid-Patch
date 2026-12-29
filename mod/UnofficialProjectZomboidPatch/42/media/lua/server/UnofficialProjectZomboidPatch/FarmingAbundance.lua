-- Unofficial Project Zomboid Patch: the sandbox setting "Farming Abundance" changes how much a harvest gives.
--
-- getVegetablesNumber() multiplies the harvest with the setting and keeps the result in a global variable, numberOfVeg. Then it returns the
-- number from before.

if isClient() then return end

require("Farming/farming_vegetableconf")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

local originalGetVegetablesNumber = getVegetablesNumber

---This function and the variable are global, because the game's own are.
---@param ... any
---@return number
function getVegetablesNumber(...)
    ---@diagnostic disable-next-line: global-in-non-module
    numberOfVeg = nil
    local harvest = originalGetVegetablesNumber(...)
    if not numberOfVeg or not Switches.isOn("FarmingAbundance") then return harvest end

    -- As in the game, each plant gives something.
    return math.max(numberOfVeg, 1)
end
