-- Unofficial Project Zomboid Patch: crops in a greenhouse stay healthy while no player is near.
--
-- With the setting "Kill Crops Grown Inside", crops in a building lose health, unless it is a greenhouse. SFarmingSystem:changeHealth()
-- recognizes a greenhouse by its square, so only while its land is loaded. The map of all rooms is always there.

if isClient() then return end

require("Farming/SFarmingSystem")
require("Farming/farming_vegetableconf")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

local originalChangeHealth = SFarmingSystem.changeHealth

---@param plant SPlantGlobalObject
---@return boolean
local function isInUnloadedGreenhouse(plant)
    if plant.exterior or plant.state == "plow" or not plant:isAlive() or plant:getSquare() then return false end

    local x, y, z = plant.x --[[@as integer]], plant.y --[[@as integer]], plant.z --[[@as integer]]
    local roomDef = getWorld():getMetaGrid():getRoomAt(x, y, z)
    return roomDef ~= nil and roomDef:getName():lower():find("greenhouse", 1, true) ~= nil
end

---@class UnofficialProjectZomboidPatch.Crop
---@field isHouseplant boolean?

---The game treats houseplants in a building the same way as crops in a greenhouse. So for this call, the crop is one.
---@param farmingSystem SFarmingSystem
---@param plant SPlantGlobalObject
local function changeHealthInGreenhouse(farmingSystem, plant)
    ---@type UnofficialProjectZomboidPatch.Crop?
    local crop = farming_vegetableconf.props[plant.typeOfSeed]
    -- The crop can come from a mod that is gone.
    if not crop then return end

    local onlyThisPlant = {
        getLuaObjectCount = function() return 1 end,
        getLuaObjectByIndex = function() return plant end,
    }
    local isHouseplant = crop.isHouseplant
    crop.isHouseplant = true
    originalChangeHealth(setmetatable(onlyThisPlant, { __index = farmingSystem }))
    crop.isHouseplant = isHouseplant
end

function SFarmingSystem:changeHealth()
    ---@type { plant: SPlantGlobalObject, health: number }[]
    local greenhousePlants = {}
    for i = 1, Switches.isOn("Greenhouses") and self:getLuaObjectCount() or 0 do
        local plant = self:getLuaObjectByIndex(i) --[[@as SPlantGlobalObject]]
        if isInUnloadedGreenhouse(plant) then greenhousePlants[#greenhousePlants + 1] = { plant = plant, health = plant.health } end
    end

    originalChangeHealth(self)

    for i = 1, #greenhousePlants do
        greenhousePlants[i].plant.health = greenhousePlants[i].health
        changeHealthInGreenhouse(self, greenhousePlants[i].plant)
    end
end
