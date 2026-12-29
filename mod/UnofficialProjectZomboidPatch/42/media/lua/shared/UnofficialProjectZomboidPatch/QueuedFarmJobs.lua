-- Unofficial Project Zomboid Patch: on a server, a player does all queued farm jobs and not only the first one.
--
-- When a job is done, the server sends its result, such as the new furrow, and then the word that the job is done. In between, isValid()
-- in the player's game sees the result and says that the job makes no sense any more, because there is already a furrow. That counts as a
-- failure, and the game drops the rest of the queue. This file lets a started job wait a moment for the server's word.

require("Farming/TimedActions/ISPlowAction")
require("Farming/TimedActions/ISSeedActionNew")
require("Farming/TimedActions/ISWaterPlantAction")
require("Farming/TimedActions/ISFertilizeAction")
require("Farming/TimedActions/ISCurePlantAction")
require("Farming/TimedActions/ISHarvestPlantAction")
require("Farming/TimedActions/ISShovelAction")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

---In milliseconds.
local LONGEST_WAIT = 1000

---@type ISBaseTimedAction[]
local farmJobs = {
    ISPlowAction, ISSeedActionNew, ISWaterPlantAction, ISFertilizeAction, ISCurePlantAction, ISHarvestPlantAction, ISShovelAction,
}

---@class UnofficialProjectZomboidPatch.FarmJob : ISBaseTimedAction
---@field invalidSince number? the time in milliseconds. While it is set, the job waits for the server's word.

---@param farmJob ISBaseTimedAction
local function waitForServer(farmJob)
    local originalIsValid = farmJob.isValid
    local originalUpdate = farmJob.update

    ---@param self UnofficialProjectZomboidPatch.FarmJob
    ---@return boolean
    function farmJob.isValid(self)
        if originalIsValid(self) then
            self.invalidSince = nil
            return true
        end
        -- Only a joined player has to wait for a server.
        if not isClient() or not self:isStarted() or not Switches.isOn("QueuedFarmJobs") then return false end

        self.invalidSince = self.invalidSince or getTimestampMs()
        return getTimestampMs() - self.invalidSince < LONGEST_WAIT
    end

    ---The game calls isValid() just before. A job that waits has nothing left to do, and its plant may be gone. The game's update() would
    ---leave an error in the log then, because it turns the player to the plant.
    ---@param self UnofficialProjectZomboidPatch.FarmJob
    function farmJob.update(self)
        if not self.invalidSince then originalUpdate(self) end
    end
end

for i = 1, #farmJobs do
    waitForServer(farmJobs[i])
end

-- While a job waits, another player can get ahead, or the seeds can leave the inventory. The game's complete() doesn't check that, so a
-- plant could be harvested twice, or sown without seeds. When complete() returns false, the server tells the player's game to stop.

---@param job { plant: { x: number, y: number, z: number } }
---@return SPlantGlobalObject?
local function getPlant(job)
    local farmingSystem = SFarmingSystem.instance
    return farmingSystem and farmingSystem:getLuaObjectAt(job.plant.x, job.plant.y, job.plant.z)
end

local originalHarvestComplete = ISHarvestPlantAction.complete
local originalSeedComplete = ISSeedActionNew.complete
local originalShovelComplete = ISShovelAction.complete

---@return boolean success
function ISHarvestPlantAction:complete()
    local plant = isServer() and getPlant(self)
    if isServer() and not (plant and plant:canHarvest()) then return false end

    return originalHarvestComplete(self)
end

---@return boolean success
function ISSeedActionNew:complete()
    if isServer() and not self.character:getInventory():containsID(self.seed:getID()) then return false end

    return originalSeedComplete(self)
end

---@return boolean success
function ISShovelAction:complete()
    if isServer() and not getPlant(self) then return false end

    return originalShovelComplete(self)
end
