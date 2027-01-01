-- Unofficial Project Zomboid Patch: a heavy thing on the ground, such as a piece of ore, really gets into the hands of whoever takes it.
--
-- ISEquipHeavyItem:complete() is written for things in a container. A thing on the ground gets into the hands, but it also stays on the
-- ground. In single player, it is out of the hands again after a few steps. On a server, it has no container at all, and that is an error.

require("TimedActions/ISEquipHeavyItem")
require("TimedActions/ISTransferAction")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

---While the action runs, another player can be faster. Without this, the thing would jump out of the other player's hands.
---@param action ISEquipHeavyItem
---@return boolean
local function isHeldByOther(action)
    local container = action.item:getContainer()
    local holder = container and container:getCharacter()
    return holder ~= nil and holder ~= action.character
end

---Puts the thing into the inventory. From there, the game's complete() puts it into the hands.
---@param action ISEquipHeavyItem
local function takeFromGround(action)
    ---@diagnostic disable-next-line: param-type-mismatch
    local ground = action.item:getContainer() or ItemContainer.new("floor", nil, nil)
    ISTransferAction:transferItem(action.character, action.item, ground, action.character:getInventory())
end

local originalComplete = ISEquipHeavyItem.complete

---@return boolean success
function ISEquipHeavyItem:complete()
    if not Switches.isOn("HeavyItems") then return originalComplete(self) end

    -- The server finds no item when it has changed its place in the meantime.
    if not self.item or isHeldByOther(self) then return false end

    if self.item:getWorldItem() then takeFromGround(self) end
    return originalComplete(self)
end
