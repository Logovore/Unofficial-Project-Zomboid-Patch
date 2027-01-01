-- Test tool only, never part of the mod.
-- "Wear" in the inventory, with the game's own menu, action, items and characters.

load(TOOLS .. "/screen.lua")
load(TOOLS .. "/game_items.lua")
require("luautils")
require("TimedActions/ISWearClothing")
require("ISUI/ISInventoryPane")
require("ISUI/ISInventoryPaneContextMenu")
loadFix()

local player
function getSpecificPlayer() return player end
---@type ISWearClothing[]
local queue = {}
function ISTimedActionQueue.add(action) queue[#queue + 1] = action end

---Selects these items, chooses "Wear", and ends each queued action.
---@param itemNames string[]
---@return string worn the types of what the player wears then
---@return integer errorCount
local function wear(itemNames)
    player = newGameCharacter()
    local items, worn, errorCount = {}, {}, 0
    for i = 1, #itemNames do items[i] = give(player, itemNames[i]) end
    queue = {}
    ISInventoryPaneContextMenu.onWearItems(items, 0)
    for i = 1, #queue do
        queue[i]:complete()
        if takeGameErrors() ~= "" then errorCount = errorCount + 1 end
    end
    local wornItems = player:getWornItems()
    for i = 0, wornItems:size() - 1 do worn[i + 1] = wornItems:get(i):getItem():getType() end
    table.sort(worn)
    return table.concat(worn, " "), errorCount
end

local SHIRT, PURSE, TROUSERS = "Base.Tshirt_ArmyGreen", "Base.Purse", "Base.Trousers_Denim"
local worn, errorCount = wear({ SHIRT, TROUSERS })
check("the player puts on two garments", worn == "Trousers_Denim Tshirt_ArmyGreen" and errorCount == 0, worn)
SAME("two garments", worn)
worn, errorCount = wear({ SHIRT, "Base.Bag_Schoolbag" })
check("the player puts on a shirt and a school bag", worn == "Bag_Schoolbag Tshirt_ArmyGreen" and errorCount == 0, worn)
SAME("a shirt and a school bag", worn)
worn = wear({ SHIRT, "Base.WristWatch_Right_ClassicBlack" })
check("the player puts on a shirt and a watch", worn == "Tshirt_ArmyGreen WristWatch_Right_ClassicBlack", worn)
SAME("a shirt and a watch", worn)

worn, errorCount = wear({ SHIRT, PURSE, TROUSERS })
checkBug("a purse among the selected things is an error", errorCount == 1, errorCount)
checkBug("the player is supposed to wear the purse", #queue == 3, #queue)
check("the garments are on", worn == "Trousers_Denim Tshirt_ArmyGreen", worn)
wear({ PURSE })
check("a purse alone is skipped, too", #queue == (IS_FIXED and 0 or 1), #queue)
