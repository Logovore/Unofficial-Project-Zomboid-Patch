-- Test tool only, never part of the mod.
-- A player swaps clothes with a mannequin, with the game's own button, items and characters. The steps that the game would do go into a list.

load(TOOLS .. "/screen.lua")
load(TOOLS .. "/game_items.lua")
require("luautils")
require("ISUI/LootWindow/Handlers/MannequinSwitchOutfit")

local steps = {}
---@param text string
---@param item InventoryItem
local function addStep(text, item) steps[#steps + 1] = text .. " " .. item:getType() end
function ISTimedActionQueue.add() end
ISUnequipAction = { new = function(_, _, item) addStep("take off", item) end }
ISWearClothing = { new = function(_, _, item) addStep("put on", item) end }
ISInventoryTransferUtil = { newInventoryTransferAction = function(_, item) addStep("give the mannequin", item) end }
ISInventoryPaneContextMenu = { transferIfNeeded = function(_, item) addStep("take", item) end }
function luautils.walkAdj() return true end
function isGamePaused() return false end
loadFix()

local SCRATCH, BANDAGE = "Base.Wound_Chest_Scratch_Female", "Base.Bandage_Abdomen"

---@param itemNames string[]
---@return IsoPlayer
local function newDressedCharacter(itemNames)
    local character = newGameCharacter()
    for i = 1, #itemNames do
        local item = give(character, itemNames[i])
        character:setWornItem(item:getBodyLocation(), item)
    end
    return character
end

---@param playerItems string[]
---@param mannequinItems string[]
---@return string steps
---@return IsoPlayer player
---@return IsoPlayer mannequin
local function switch(playerItems, mannequinItems)
    local player, mannequin = newDressedCharacter(playerItems), newDressedCharacter(mannequinItems)
    local object = {
        getWornItems = function() return mannequin:getWornItems() end,
        getContainer = function() return mannequin:getInventory() end,
        getSquare = function() end,
    }
    steps = {}
    ISLootWindowObjectControlHandler_MannequinSwitchOutfit.perform({ object = object, playerObj = player })
    return table.concat(steps, ", "), player, mannequin
end

---@param character IsoPlayer
---@param itemNames string[]
---@return boolean
local function wears(character, itemNames)
    local wornItems, count = character:getWornItems(), 0
    for i = 1, #itemNames do
        for j = 0, wornItems:size() - 1 do
            local wornItem = wornItems:get(j)
            if wornItem:getItem():getFullType() == itemNames[i] and wornItem:getLocation() == wornItem:getItem():getBodyLocation() then count = count + 1 end
        end
    end
    return count == #itemNames and wornItems:size() == #itemNames
end

local shirt, jacket = "Base.Tshirt_ArmyGreen", "Base.Jacket_Padded"
local expected = switch({ shirt }, { jacket })
check("without a wound, the player and the mannequin swap their clothes",
    expected == "take off Tshirt_ArmyGreen, take Jacket_Padded, put on Jacket_Padded, give the mannequin Tshirt_ArmyGreen", expected)

for _, kind in ipairs({ { "a wound", SCRATCH }, { "a bandage", BANDAGE } }) do
    local name, item = kind[1], kind[2]
    local result, player = switch({ item, shirt }, { jacket })
    checkBug("the game treats " .. name .. " as clothes", result:contains(item:gsub("Base.", "")), result)
    if IS_FIXED then check("with " .. name .. ", the steps are the same as without", result == expected, result) end
    check(name .. " stays with the player, and the clothes, too", wears(player, { item, shirt }))
end

local result, _, mannequin = switch({ shirt }, { SCRATCH, jacket })
checkBug("the player puts on a wound that is on the mannequin", result:contains("put on Wound"), result)
if IS_FIXED then
    check("the player takes only clothes from the mannequin", result == expected, result)
    check("the wound stays where it is", wears(mannequin, { SCRATCH, jacket }))

    function luautils.walkAdj() error("a test") end
    local player = newDressedCharacter({ SCRATCH, BANDAGE, shirt })
    local isDone = pcall(ISLootWindowObjectControlHandler_MannequinSwitchOutfit.perform, { object = player, playerObj = player })
    takeGameErrors()
    check("after an error, the player still has the wound and the bandage", not isDone and wears(player, { SCRATCH, BANDAGE, shirt }))
end
