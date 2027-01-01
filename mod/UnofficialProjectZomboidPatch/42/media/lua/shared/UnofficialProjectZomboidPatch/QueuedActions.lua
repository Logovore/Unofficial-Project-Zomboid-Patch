-- Unofficial Project Zomboid Patch: on a server, a player does all queued actions and not only the first one.
--
-- When an action is done, the server sends its result, for example that the grass is gone, and then the word that the action is done. In
-- between, isValid() in the player's game sees the result and says that the action makes no sense any more, because there is no grass. That
-- counts as a failure, and the game drops the rest of the queue. This file lets a started action wait a moment for the server's word.

require("TimedActions/ISBaseTimedAction")
require("TimedActions/ISGetCompost")
require("TimedActions/ISPickUpGroundCoverItem")
require("TimedActions/ISRemoveSheetAction")
require("TimedActions/ISTakeCarBatteryChargerAction")
require("TimedActions/ISTakeGenerator")
require("TimedActions/ISTakeTrap")
require("TimedActions/Fishing/TimedActions/ISCheckFishingNetAction")
require("Farming/TimedActions/ISHarvestPlantAction")
require("Farming/TimedActions/ISSeedActionNew")
require("Farming/TimedActions/ISShovelAction")
require("Moveables/ISMoveablesAction")
require("Vehicles/TimedActions/ISRemoveBurntVehicle")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

---In milliseconds.
local LONGEST_WAIT = 1000

---The game's actions that their own result makes invalid. Each of them has been tried on a server with this file.
---@type string[]
local waitingActions = {
    -- plants, ground, windows and furniture
    "ISRemoveGrass", "ISRemoveBush", "ISChopTreeAction", "ISPickUpGroundCoverItem", "ISShovelGround", "ISTakeBricks",
    "ISAddSheetAction", "ISRemoveSheetAction", "ISAddSheetRope", "ISRemoveSheetRope", "ISRemoveBrokenGlass", "ISUnbarricadeAction",
    "ISMoveablesAction",
    -- items
    "ISDropWorldItemAction", "ISEquipHeavyItem", "ISWringClothing", "ISUpgradeWeapon", "ISFixAction", "ISConsolidateDrainable",
    "ISDumpContentsAction", "ISFluidEmptyAction", "ISFluidTransferAction", "ISDrinkFluidAction",
    -- medicine
    "ISTakePillAction", "ISDisinfect", "ISStitch", "ISSplint", "ISComfreyCataplasm", "ISGarlicCataplasm", "ISPlantainCataplasm",
    -- electricity
    "ISPlugGenerator", "ISActivateGenerator", "ISFixGenerator", "ISTakeGenerator",
    "ISPlaceCarBatteryChargerAction", "ISConnectCarBatteryToChargerAction", "ISActivateCarBatteryChargerAction",
    "ISRemoveCarBatteryFromChargerAction", "ISTakeCarBatteryChargerAction",
    "ISDeviceBatteryAction", "ISDeviceMediaAction", "ISRadioAction",
    "ISInsertLightSourceFuelAction", "ISRemoveLightSourceFuelAction", "ISSetComboWasherDryerMode",
    -- fire
    "ISLightFromLiterature", "ISRemoveCampfireAction", "ISBBQLightFromLiterature", "ISBBQLightFromPetrol", "ISBBQExtinguish",
    "ISBBQInsertPropaneTank", "ISBBQRemovePropaneTank",
    -- farming
    "ISPlowAction", "ISSeedActionNew", "ISWaterPlantAction", "ISFertilizeAction", "ISCurePlantAction", "ISHarvestPlantAction",
    "ISShovelAction", "ISAddCompost", "ISGetCompost",
    -- trapping and fishing
    "ISPlaceTrap", "ISTakeTrap", "ISAddBaitAction", "ISRemoveTrapAction",
    "ISPlaceFishingNetAction", "ISAddBaitToFishNetAction", "ISCheckFishingNetAction", "ISChangeFishingRodEquip", "AddChumToWaterAction",
    "AIAttachLureAction",
    -- animals
    "ISPickupAnimal", "ISKillAnimalInInventory", "ISFeedAnimalFromHand", "ISAddAnimalInTrailer",
    "ISPutAnimalInHutch", "ISHutchGrabCorpseAction", "ISHutchCleanNest", "ISHutchCleanFloor",
    -- vehicles
    "ISUninstallVehiclePart", "ISOpenCloseVehicleWindow", "ISLockVehicleDoor", "ISRemoveBurntVehicle",
}

---@type table<string, boolean>
local canWait = {}
for i = 1, #waitingActions do
    canWait[waitingActions[i]] = true
end

---The game's perform() of these actions marks their item's container for drawing. An item that is used up or broken has none.
---@type table<string, boolean>
local performNeedsContainer = {
    ISBBQLightFromLiterature = true, ISDrinkFluidAction = true, ISDumpContentsAction = true, ISLightFromLiterature = true,
    ISPlowAction = true, ISShovelAction = true, ISTakePillAction = true,
}

---@class UnofficialProjectZomboidPatch.QueuedAction : ISBaseTimedAction
---@field isValid fun(self: ISBaseTimedAction): boolean
---@field item InventoryItem?
---@field invalidSince number? the time in milliseconds. While it is set, the action waits for the server's word.
---@field waitingKind string? the action's name in waitingActions, as soon as waitForServer() has changed the action's functions

---Mods derive actions of their own from the game's. Such an action can wait, too, if it has the game's perform(). One that a mod has
---written may need things that are gone by then.
---@param action UnofficialProjectZomboidPatch.QueuedAction
---@return string? name in waitingActions
local function findWaitingKind(action)
    ---@type ISBaseTimedAction?
    local class = action
    while class and not canWait[class.Type] do
        local parent = class.SuperType
        ---@cast parent ISBaseTimedAction?
        class = parent
    end
    return class and class.perform == action.perform and class.Type or nil
end

local function doNothing() end

---@param action UnofficialProjectZomboidPatch.QueuedAction
---@param originalIsValid fun(self: ISBaseTimedAction): boolean
---@return boolean
local function askIsValid(action, originalIsValid)
    if action.waitingKind ~= "ISMoveablesAction" then return originalIsValid(action) end

    -- ISMoveablesAction:isValid() calls stop() itself, and that would empty the queue.
    local originalStop = action.stop
    action.stop = doNothing
    local isValid = originalIsValid(action)
    action.stop = originalStop
    return isValid
end

---@param action UnofficialProjectZomboidPatch.QueuedAction
local function waitForServer(action)
    action.invalidSince = nil
    -- The game can begin the same action again.
    if action.waitingKind then return end

    local waitingKind = findWaitingKind(action)
    if not waitingKind then return end

    action.waitingKind = waitingKind
    local originalIsValid = action.isValid
    local originalUpdate = action.update
    local originalPerform = action.perform

    ---@param self UnofficialProjectZomboidPatch.QueuedAction
    ---@return boolean
    function action.isValid(self)
        if not self:isStarted() then return originalIsValid(self) end
        if self.invalidSince then return getTimestampMs() - self.invalidSince < LONGEST_WAIT end

        if not askIsValid(self, originalIsValid) then self.invalidSince = getTimestampMs() end
        return true
    end

    ---The game calls isValid() just before. An action that waits has nothing left to do, and what it works on may be gone. The game's
    ---update() would leave an error in the log then, for example because it turns the player to the plant.
    ---@param self UnofficialProjectZomboidPatch.QueuedAction
    function action.update(self)
        if not self.invalidSince then originalUpdate(self) end
    end

    ---The game calls this when the server has sent its word.
    ---@param self UnofficialProjectZomboidPatch.QueuedAction
    function action.perform(self)
        local item = performNeedsContainer[waitingKind] and self.item
        if not item or item:getContainer() then
            originalPerform(self)
            return
        end

        local noContainer = item:getContainer()
        item:setContainer(self.character:getInventory())
        originalPerform(self)
        item:setContainer(noContainer)
    end
end

local originalBegin = ISBaseTimedAction.begin

function ISBaseTimedAction:begin()
    -- Only a joined player has to wait for a server.
    if isClient() and Switches.isOn("QueuedActions") then waitForServer(self) end

    originalBegin(self)
end

-- While an action waits, another player can be faster, or the item can leave the inventory. The game's complete() doesn't notice that in
-- the actions below, so two players could take the same generator, for example. When complete() returns false, the server tells the
-- player's game to stop.

---@param action { complete: fun(self: ISBaseTimedAction): boolean } the class of the action
---@param isStillPossible fun(self: ISBaseTimedAction): boolean
local function askBeforeComplete(action, isStillPossible)
    local originalComplete = action.complete

    ---@param self ISBaseTimedAction
    ---@return boolean success
    function action.complete(self)
        if isServer() and Switches.isOn("QueuedActions") and not isStillPossible(self) then return false end

        return originalComplete(self)
    end
end

---@param self UnofficialProjectZomboidPatch.QueuedAction
---@return boolean
local function isStillValid(self)
    return self:isValid()
end

---@param self ISTakeGenerator
---@return boolean
local function isGeneratorThere(self)
    -- isValid() also asks whether the player reaches the generator, and for the server the player can still be a step away.
    return self.generator:getObjectIndex() ~= -1
end

---@param self ISMoveablesAction
---@return boolean
local function isFurnitureThere(self)
    -- The game itself checks what the other modes need.
    return (self.mode ~= "scrap" and self.mode ~= "repair") or self:isValidObject()
end

---@param self ISCheckFishingNetAction
---@return boolean
local function isNetFull(self)
    if self.trap:getObjectIndex() == -1 then return false end

    -- The game's menu asks for a whole hour, but the clocks of the player and the server can differ a little. If an admin has turned back the
    -- time, the last check lies in the future.
    local lastCheck = self.trap:getSquare():getModData().fishingNetTS or 0
    local minutes = (getGameTime():getCalender():getTimeInMillis() - lastCheck) / 60000
    return minutes < 0 or minutes > 30
end

---@param self { plant: { x: number, y: number, z: number } }
---@return SPlantGlobalObject?
local function getPlant(self)
    local farmingSystem = SFarmingSystem.instance
    return farmingSystem and farmingSystem:getLuaObjectAt(self.plant.x, self.plant.y, self.plant.z)
end

---@param self ISHarvestPlantAction
---@return boolean
local function isPlantRipe(self)
    local plant = getPlant(self)
    return plant ~= nil and plant:canHarvest()
end

---@param self ISSeedActionNew
---@return boolean
local function hasSeeds(self)
    return self.character:getInventory():containsID(self.seed:getID())
end

---@param self ISShovelAction
---@return boolean
local function isPlantThere(self)
    return getPlant(self) ~= nil
end

askBeforeComplete(ISCheckFishingNetAction, isNetFull)
askBeforeComplete(ISGetCompost, isStillValid)
askBeforeComplete(ISHarvestPlantAction, isPlantRipe)
askBeforeComplete(ISMoveablesAction, isFurnitureThere)
askBeforeComplete(ISPickUpGroundCoverItem, isStillValid)
askBeforeComplete(ISRemoveBurntVehicle, isStillValid)
askBeforeComplete(ISRemoveSheetAction, isStillValid)
askBeforeComplete(ISSeedActionNew, hasSeeds)
askBeforeComplete(ISShovelAction, isPlantThere)
askBeforeComplete(ISTakeCarBatteryChargerAction, isStillValid)
askBeforeComplete(ISTakeGenerator, isGeneratorThere)
askBeforeComplete(ISTakeTrap, isStillValid)
