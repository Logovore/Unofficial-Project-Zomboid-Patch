-- Test tool only, never part of the mod.
-- The game's own menus for a campfire, with bats that have the same type and different names, like a good and a broken one.

load(TOOLS .. "/screen.lua")
ItemTag, Fluid, ZomboidGlobals = {}, {}, {}
CharacterStat = { ENDURANCE = "endurance" }
function getCampingFuelMax() return 100000 end
campingFuelType, campingFuelCategory = { BaseballBat = 1, Plank = 1 }, {}
campingLightFireType, campingLightFireCategory = { BaseballBat = 1 }, {}
campingText = { addFuel = "add fuel", lightCampfire = "light" }
function round(number) return number end
function string.sort(a, b) return a > b end
function table.isempty(list) return #list == 0 end
ArrayList = { new = function()
    local items = {}
    return {
        add = function(_, item) items[#items + 1] = item end, get = function(_, i) return items[i + 1] end, size = function() return #items end,
        isEmpty = function() return #items == 0 end, clear = function() items = {} end,
    }
end }

CGlobalObjects = { getSystemCount = function() return 0 end }
require("ISUI/ISContextMenu")
require("TimedActions/ISTimedActionQueue")
require("TimedActions/ISQueueActionsAction")
require("Camping/ISCampingMenu")
ISWorldObjectContextMenu = { addToolTip = function() return {} end }
ISCraftingUI = { ReturnItemToContainer = function() end }
function ISCampingMenu.toPlayerInventory() end
function ISCampingMenu.walkToCampfire() return true end
loadFix()

local player, bag = newCharacter(), {}
function player:isEquipped() return false end
function getSpecificPlayer() return player end
local rootMenu
function getPlayerContextMenu() return rootMenu end

local function newItem(itemType, name)
    local item = { itemType = itemType, name = name }
    function item:getName() return self.name end
    function item:getDisplayName() return self.name end
    function item:getType() return self.itemType end
    function item:getFullType() return "Base." .. self.itemType end
    function item:getActualWeight() return 2 end
    function item:getCurrentUses() return 1 end
    function item:getFireFuelRatio() return 0 end
    function item:getCategory() return "Weapon" end
    for _, name in pairs({ "hasTag", "isFavorite", "isEquipped", "IsClothing", "getFluidContainer", "IsDrainable", "IsInventoryContainer", "IsLiterature", "IsMap",
            "getContainer" }) do
        item[name] = function() return false end
    end
    return item
end
ISInventoryPaneContextMenu = { getContainers = function()
    return javaList({ {
        getItems = function() return javaList(bag) end,
        getFirstTypeEvalRecurse = function(_, itemType, isRight)
            for i = 1, #bag do if bag[i]:getFullType() == itemType and isRight(bag[i]) then return bag[i] end end
        end,
        getAllTypeEval = function(_, itemType, isRight, found)
            for i = 1, #bag do if bag[i]:getFullType() == itemType and isRight(bag[i]) then found:add(bag[i]) end end
        end,
        getAllEval = function(_, isRight, found) for i = 1, #bag do if isRight(bag[i]) then found:add(bag[i]) end end end,
    } })
end }

local burnt = {}
---Stands for ISAddFuelAction and ISLightFromLiterature. Both get the item to burn.
local burning = {
    new = function(_, _, first, second)
        local action = ISBaseTimedAction:new(player)
        action.maxTime = 1
        function action:isValid() return true end
        function action:perform()
            burnt[#burnt + 1] = (first.name and first or second).name
            ISBaseTimedAction.perform(self)
        end
        return action
    end,
}
local fire = { getSquare = function() end }

---Opens a menu, clicks its way through the lines with these names, and returns the names of the items that burn.
local function click(addLines, ...)
    rootMenu = ISContextMenu:new(0, 0, 1, 1)
    rootMenu.instanceMap, rootMenu.subMenuPool = {}, {}
    rootMenu:initialise()
    rootMenu:instantiate()
    addLines(rootMenu)
    local menu, names = rootMenu, { ... }
    burnt = {}
    for i = 1, #names do
        local option = menu:getOptionFromName(names[i])
        if not option then return "no line " .. names[i] end
        if option.onSelect then
            option.onSelect(option.target, option.param1, option.param2, option.param3, option.param4, option.param5, option.param6)
            workUntilDone(player)
        end
        menu = option.subOption and menu:getSubMenu(option.subOption)
    end
    return table.concat(burnt, ", ")
end
local function addFuelLines(menu) ISCampingMenu.doAddFuelOption(menu, {}, 0, ISCampingMenu.getNearbyFuelInfo(player), fire, burning, player) end
local lighter = newItem("Lighter", "Lighter")
local function addLightLines(menu)
    local fuelInfo = ISCampingMenu.getNearbyFuelInfo(player)
    fuelInfo.starters = { lighter }
    ISCampingMenu.doLightFireOption(player, menu, {}, true, fuelInfo, fire, burning, burning, burning)
end

local GOOD, BROKEN = "Baseball Bat", "Broken Baseball Bat"
bag = { newItem("BaseballBat", GOOD), newItem("BaseballBat", BROKEN), newItem("Plank", "Plank") }
checkBug("a click on the broken bat burns the good one", click(addFuelLines, "add fuel", BROKEN) == GOOD, table.concat(burnt, ", "))
if IS_FIXED then check("it burns the broken one", burnt[1] == BROKEN and #burnt == 1, table.concat(burnt, ", ")) end
check("a click on the good one burns the good one", click(addFuelLines, "add fuel", GOOD) == GOOD, table.concat(burnt, ", "))
check("a click on another item burns that item", click(addFuelLines, "add fuel", "Plank") == "Plank", table.concat(burnt, ", "))
check("the line for all burns all", click(addFuelLines, "add fuel", "ContextMenu_AllWithCount") == "Baseball Bat, Broken Baseball Bat, Plank", table.concat(burnt, ", "))
checkBug("the same when the broken bat lights the fire", click(addLightLines, "light", BROKEN .. " + Lighter") == GOOD, table.concat(burnt, ", "))

bag = { newItem("BaseballBat", GOOD), newItem("BaseballBat", GOOD), newItem("BaseballBat", BROKEN), newItem("BaseballBat", BROKEN) }
checkBug("with two of each, 'One' burns a good one", click(addFuelLines, "add fuel", BROKEN .. " (2)", "ContextMenu_One") == GOOD, table.concat(burnt, ", "))
checkBug("and 'All' burns the good ones too", click(addFuelLines, "add fuel", BROKEN .. " (2)", "ContextMenu_AllWithCount") == "Baseball Bat, Baseball Bat, Broken Baseball Bat, Broken Baseball Bat",
    table.concat(burnt, ", "))
if IS_FIXED then check("it burns the two broken ones", table.concat(burnt, ", ") == BROKEN .. ", " .. BROKEN, table.concat(burnt, ", ")) end

local walk = ISCampingMenu.walkToCampfire
function ISCampingMenu.walkToCampfire() error("another mod's error") end
click(addFuelLines, "add fuel", BROKEN .. " (2)", "ContextMenu_One")
ISCampingMenu.walkToCampfire = walk
ISTimedActionQueue.queues[player] = nil
player.actions = {}
click(addFuelLines, "add fuel", "ContextMenu_AllWithCount")
check("after an error in a click, the next menu is complete", #burnt == 4, table.concat(burnt, ", "))
