-- Unofficial Project Zomboid Patch: an opened can or jar leaves one empty can or jar, and only when the cook has used it up.
--
-- After a dish, EvolvedRecipe.addItem() lets the game use a little more of an ingredient that is rotten or nearly gone. InventoryItem.Use()
-- hands out the empty can each time, also when something is left. So one can of old tomatoes gives three empty cans.

require("TimedActions/ISAddItemInRecipe")
local Switches = require("UnofficialProjectZomboidPatch/Switches")
-- That fix removes used-up items. It has to come first, so that this one hands out their empty jars.
require("UnofficialProjectZomboidPatch/UsedUpSpices")

---Does what the game does for a used-up item (InventoryItem.Use).
---@param container ItemContainer
---@param item InventoryItem
local function addEmptyCan(container, item)
    local can = container:AddItem(item:getReplaceOnUseFullType())
    if not can then return end

    ---@cast can InventoryItem
    can:setColorRed(item:getColorRed())
    can:setColorGreen(item:getColorGreen())
    can:setColorBlue(item:getColorBlue())
    can:setColor(Color.new(item:getColorRed(), item:getColorGreen(), item:getColorBlue()))
    can:setCustomColor(true)
    can:setModelIndex(item:getModelIndex())
    can:copyConditionStatesFrom(item)
    can:setFavorite(item:isFavorite())
    sendAddItemToContainer(container, can)
end

local originalComplete = ISAddItemInRecipe.complete

---Runs in single-player and on a server.
---@return boolean success
function ISAddItemInRecipe:complete()
    local item = self.usedItem
    local container, emptyCan = item:getContainer(), item:getReplaceOnUse()
    if not container or not emptyCan or not Switches.isOn("EmptyCans") then return originalComplete(self) end

    -- Without this name, the game hands out nothing. pcall, because an error must not leave the item without it.
    ---@diagnostic disable-next-line: param-type-mismatch
    item:setReplaceOnUse(nil)
    local isDone, result = pcall(originalComplete, self)
    item:setReplaceOnUse(emptyCan)
    if not isDone then error(result) end

    if not item:getContainer() then addEmptyCan(container, item) end
    return result
end
