-- Unofficial Project Zomboid Patch: a spice or a sauce is gone when the cook has used it up.
--
-- A dish takes a whole portion of a spice, also when there is less left. Then the amount goes below nothing (EvolvedRecipe.useSpice). The
-- game doesn't look at the sign, so the spice seems to have something left, and it lasts forever.

require("TimedActions/ISAddItemInRecipe")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

---Food that fills has a value below 0, and nothing is left at 0.
---@param item InventoryItem
---@return boolean
local function isOverdrawn(item)
    if not instanceof(item, "Food") then return false end

    ---@cast item Food
    return item:getBaseHunger() < 0 and item:getHungChange() > 0
end

local originalComplete = ISAddItemInRecipe.complete

---Runs in single-player and on a server.
---@return boolean success
function ISAddItemInRecipe:complete()
    local isDone = originalComplete(self)
    local item = self.usedItem
    local container = item:getContainer()
    if container and isOverdrawn(item) and Switches.isOn("UsedUpSpices") then
        container:Remove(item)
        sendRemoveItemFromContainer(container, item)
    end
    return isDone
end
