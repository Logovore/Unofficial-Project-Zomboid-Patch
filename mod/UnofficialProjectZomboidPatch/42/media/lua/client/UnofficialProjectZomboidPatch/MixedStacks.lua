-- Unofficial Project Zomboid Patch: a right-click on food opens the menu, also when something else in the stack has the same name.
--
-- The inventory stacks items by their names. The game's menu looks at the first item of a stack to find out whether it is food, and then asks
-- each item how filling it is. With an item that isn't food, this is an error, and no menu opens.

require("ISUI/ISInventoryPaneContextMenu")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

---@param items InventoryItem[]
---@return InventoryItem?
local function findOtherThanFood(items)
    for i = 1, #items do
        if not instanceof(items[i], "Food") then return items[i] end
    end
    return nil
end

---@param source table
---@return table copy
local function copyFields(source)
    local copy = {}
    for key, value in pairs(source) do copy[key] = value end
    return copy
end

---Makes the item that isn't food the title of a mixed stack. Then the menu leaves out "Eat", and has everything else.
---@param stack umbrella.ISInventoryPane.ItemRecord its first item is there twice, because the inventory shows it as the title
---@return umbrella.ISInventoryPane.ItemRecord
local function getStackForMenu(stack)
    if not instanceof(stack.items[1], "Food") then return stack end

    local title = findOtherThanFood(stack.items)
    if not title then return stack end

    local items = { title }
    for i = 2, #stack.items do items[i] = stack.items[i] end
    -- The inventory goes on showing the stack itself.
    ---@type umbrella.ISInventoryPane.ItemRecord
    local copy = copyFields(stack)
    copy.items = items
    return copy
end

local originalCreateMenu = ISInventoryPaneContextMenu.createMenu

---@param player integer
---@param isInPlayerInventory boolean
---@param items (InventoryItem|umbrella.ISInventoryPane.ItemRecord)[] what the player has selected
---@param ... any
---@return ISContextMenu?
function ISInventoryPaneContextMenu.createMenu(player, isInPlayerInventory, items, ...)
    if Switches.isOn("MixedStacks") then
        local stacks = {}
        for i = 1, #items do
            local entry = items[i]
            if not instanceof(entry, "InventoryItem") then
                ---@cast entry umbrella.ISInventoryPane.ItemRecord
                entry = getStackForMenu(entry)
            end
            stacks[i] = entry
        end
        items = stacks
    end
    return originalCreateMenu(player, isInPlayerInventory, items, ...)
end
