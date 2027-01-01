-- Unofficial Project Zomboid Patch: "Wear" skips a selected thing that can't be worn, such as a purse.
--
-- The menu offers "Wear" as soon as one of the selected things can be worn, and then queues all of them. A purse has no place on the body,
-- so its action ends with an error.

require("ISUI/ISInventoryPaneContextMenu")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

---@param item InventoryItem
---@return boolean
local function hasPlaceOnBody(item)
    return item:getBodyLocation() ~= nil or item:canBeEquipped() ~= nil
end

local originalWearItem = ISInventoryPaneContextMenu.wearItem

---@param item InventoryItem
---@param player integer
function ISInventoryPaneContextMenu.wearItem(item, player)
    if Switches.isOn("WearingBags") and not hasPlaceOnBody(item) then return end

    originalWearItem(item, player)
end
