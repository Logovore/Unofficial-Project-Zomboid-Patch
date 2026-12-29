-- Test tool only, never part of the mod.
-- Harvests of the game's own farming code, with each value of the sandbox setting "Farming Abundance".

load(TOOLS .. "/farm.lua")
loadFarming()
loadFix()

---@param abundance number
---@param health integer
---@return number average
---@return integer smallest
local function harvest(abundance, health)
    sandbox.FarmingAmountNew = abundance
    local plant = { health = health, aphidLvl = 0, slugsLvl = 0 }
    local sum, smallest, times = 0, 1000, 2000
    for _ = 1, times do
        local count = getVegetablesNumber(4, 7, 4, 7, plant, 0)
        sum, smallest = sum + count, math.min(smallest, count)
    end
    return sum / times, smallest
end

local normal = harvest(1, 80)
check("a healthy plant gives four to seven vegetables", normal > 5 and normal < 6.5, normal)
SAME("harvests with the normal setting", normal)
local double, half = harvest(2, 80), harvest(0.5, 80)
checkBug("the setting for twice as much changes nothing", math.abs(double - normal) < 0.2, double)
checkBug("the setting for half as much changes nothing", math.abs(half - normal) < 0.2, half)
if IS_FIXED then
    check("twice as much is twice as much", math.abs(double - 2 * normal) < 0.4, double)
    -- The game rounds down.
    check("half as much is about half", half < normal * 0.55 and half > normal * 0.35, half)
end
local _, smallest = harvest(0.1, 50)
check("each plant gives something", smallest >= 1 and (smallest == 1 or not IS_FIXED), smallest)
check("no errors", #errors == 0, errors[1])
