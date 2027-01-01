-- Unofficial Project Zomboid Patch: only fertilizer fertilizes, and when a bag is used up, the character takes the next one.
--
-- With a compost bag but no fertilizer, the game's cursor for fertilizing still works. It takes what is in the hand, and a tool is gone
-- afterwards. With empty hands, there is an error in every frame. And when more plants are queued than the bag is enough for, the queue is
-- lost after the last portion. If the bag was in the hand from the start, single player gives the rest of the fertilizer for free instead.

require("Farming/ISUI/ISFarmingMenu")
require("Farming/TimedActions/ISFertilizeAction")
require("TimedActions/ISTimedActionQueue")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

---@param item InventoryItem
---@return boolean
local function isFertilizer(item)
    return item:hasTag(ItemTag.FERTILIZER) or item:getType() == "Fertilizer"
end

---@param item InventoryItem
---@return boolean
local function isCompost(item)
    return item:hasTag(ItemTag.COMPOST) or item:getType() == "CompostBag"
end

local originalIsFertilizeValid = ISFarmingMenu.isFertilizeValid

---The game asks this in every frame while the cursor for fertilizing is there.
---@param square IsoGridSquare
---@return boolean
function ISFarmingMenu:isFertilizeValid(square)
    local cursor = ISFarmingMenu.cursor
    -- The game's own function doesn't look at the square, but the one of another mod can.
    ---@diagnostic disable-next-line: redundant-parameter
    if not cursor or not originalIsFertilizeValid(self, square) then return false end

    return not Switches.isOn("Fertilizer") or cursor.character:getInventory():containsEvalRecurse(isFertilizer)
end

---@param action ISFertilizeAction
---@return boolean
local function isBagUsedUp(action)
    local bag = action.character:getInventory():getItemWithIDRecursiv(action.item:getID())
    if not bag then return true end

    -- In single player, the action takes its own portion only after perform().
    local ownPortion = isClient() and 0 or 1
    return bag:getCurrentUses() <= ownPortion
end

---@param action ISFertilizeAction
---@return InventoryItem?
local function findNextBag(action)
    -- The game uses the same action for compost.
    local isSameKind = isCompost(action.item) and isCompost or isFertilizer
    return action.character:getInventory():getFirstEvalRecurse(function(item)
        return isSameKind(item) and item:getCurrentUses() > 0 and item:getID() ~= action.item:getID()
    end)
end

---The queued actions that count on the used up bag get the next one. If there is none, they have nothing left to do.
---@param completedAction ISFertilizeAction the first one in the queue
local function replaceUsedUpBag(completedAction)
    local queue = ISTimedActionQueue.getTimedActionQueue(completedAction.character).queue
    local usedUpBag, nextBag = completedAction.item, findNextBag(completedAction)
    for i = #queue, 2, -1 do
        local action = queue[i]
        ---@cast action ISFertilizeAction
        local isFertilizing = action.Type == completedAction.Type
        if action.item == usedUpBag and isFertilizing and nextBag then
            action.item = nextBag
        elseif action.item == usedUpBag and (isFertilizing or action.Type == "ISEquipWeaponAction") then
            action:forceCancel()
            table.remove(queue, i)
        end
    end
end

local originalPerform = ISFertilizeAction.perform

---The next action in the queue already begins in here.
function ISFertilizeAction:perform()
    if Switches.isOn("Fertilizer") and isBagUsedUp(self) then replaceUsedUpBag(self) end
    originalPerform(self)
end
