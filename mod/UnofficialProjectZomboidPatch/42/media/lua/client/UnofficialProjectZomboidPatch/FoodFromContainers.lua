-- Unofficial Project Zomboid Patch: in single player, the queue goes on after a character has used up something out of a container.
--
-- After a meal, the game queues an action that puts back what is left. It starts just before the food is gone, and then it stops, because
-- there is nothing to put back. That empties the queue. The same happens with the last bit of an ingredient, and then the dish isn't put
-- back either. The action knows that an item can be missing (allowMissingItems), but update() doesn't ask for it.

require("TimedActions/ISInventoryTransferAction")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

---@class UnofficialProjectZomboidPatch.TransferAction : ISInventoryTransferAction
---@field allowMissingItems boolean?
---@field item InventoryItem isValid() has made sure that there is one

---@param action UnofficialProjectZomboidPatch.TransferAction
---@return boolean
local function hasNothingToPutBack(action)
    return action.allowMissingItems == true and not isClient() and not action.srcContainer:contains(action.item)
        and Switches.isOn("FoodFromContainers")
end

local originalUpdate = ISInventoryTransferAction.update

function ISInventoryTransferAction:update()
    if hasNothingToPutBack(self) then
        -- start() does the same when the item is missing by then. The action ends at once and counts as done.
        self.action:setTime(0)
        return
    end

    originalUpdate(self)
end
