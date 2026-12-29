-- Unofficial Project Zomboid Patch: a dead plant doesn't claim to have seeds.
--
-- SPlantGlobalObject:deadPlant() writes "hasSeeds", but the game reads "hasSeed".

if isClient() then return end

require("Farming/SPlantGlobalObject")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

local originalDeadPlant = SPlantGlobalObject.deadPlant

function SPlantGlobalObject:deadPlant()
    -- Before the original, because that one saves the plant.
    if Switches.isOn("DeadPlantSeeds") then self.hasSeed = false end
    originalDeadPlant(self)
end
