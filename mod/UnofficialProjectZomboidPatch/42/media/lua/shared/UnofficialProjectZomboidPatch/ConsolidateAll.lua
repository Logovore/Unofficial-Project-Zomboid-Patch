-- Unofficial Project Zomboid Patch: "Consolidate all" goes on until all items are combined.
--
-- When the item that gets filled is full, ISConsolidateDrainable:perform() goes on with the item that it has just poured from. If that one
-- is empty now, it disappears a moment later, and the next step has no item to fill.

require("TimedActions/ISConsolidateDrainable")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

---The game removes an item with this much or less (ISConsolidateDrainable:complete).
local EMPTY = 0.0001

---@param character IsoGameCharacter
---@param item InventoryItem
---@return boolean
local function isUsedUp(character, item)
    -- On a server, the item can already be gone by now.
    return item:getCurrentUsesFloat() <= EMPTY or not character:getInventory():containsID(item:getID())
end

local originalRunAgain = ISConsolidateDrainable.runAgain

---@param drainable DrainableComboItem? the item to pour from
---@param intoItem DrainableComboItem? the item to fill
function ISConsolidateDrainable:runAgain(drainable, intoItem)
    if drainable and intoItem and Switches.isOn("ConsolidateAll") and isUsedUp(self.character, intoItem) then
        drainable, intoItem = self:nextItem(), drainable
    end
    -- The game's function checks both for nil.
    ---@diagnostic disable-next-line: param-type-mismatch
    originalRunAgain(self, drainable, intoItem)
end
