-- Test tool only, never part of the mod.
-- A character eats or cooks with food out of a fridge, with the game's own queue and its actions for putting things back.

ISInventoryPage, ItemTag, CharacterTrait, CharacterStat = {}, {}, {}, {}
require("TimedActions/ISTimedActionQueue")
require("TimedActions/ISInventoryTransferAction")
require("TimedActions/ISInventoryTransferUtil")
require("ISUI/ISCraftingUI")
loadFix()

-- What isn't running here: the land, the windows and the sounds
function getCell() return { getGridSquare = function() end } end
function getSpecificPlayer() end
function getPlayerLoot() return { selectButtonForContainer = function() end } end
function getTimestamp() return now / 1000 end
function removeItemTransaction() end
function round(number) return number end
ItemPicker = { updateOverlaySprite = function() end }
local isStandIn = instanceof
function instanceof(object, name) return isStandIn(object, name) or type(object) == "table" and object.javaParent == name end
ISTransferAction = { transferItem = function(_, _, item, from, to)
    from.items[item], to.items[item] = nil, true
    return item
end }

---@param kind string
---@param isOnCharacter boolean
local function newContainer(kind, isOnCharacter)
    local container = { items = {} }
    function container:contains(item) return self.items[item] == true end
    function container:getType() return kind end
    function container:isInCharacterInventory() return isOnCharacter end
    for _, name in pairs({ "isExistYet", "hasRoomFor", "isRemoveItemAllowed", "isItemAllowed" }) do container[name] = function() return true end end
    for _, name in pairs({ "isInside", "isVehicleSeat" }) do container[name] = function() return false end end
    for _, name in pairs({ "getEffectiveCapacity", "getCapacityWeight", "getMaxWeight" }) do container[name] = function() return 50 end end
    for _, name in pairs({ "getParent", "getTakeSound", "getPutSound", "getContainerPosition", "getFreezerPosition", "getContainingItem", "setDrawDirty",
            "setHasBeenLooted", "getSourceGrid" }) do
        container[name] = function() end
    end
    return container
end

local inventory, fridge
local function newItem(name)
    local item = { javaType = "Food", javaParent = "InventoryItem" }
    function item:getFullType() return "Base." .. name end
    function item:getType() return name end
    function item:getName() return name end
    function item:getWeight() return 1 end
    function item:getActualWeight() return 1 end
    function item:getBloodLevel() return 0 end
    function item:getJobType() return "" end
    function item:getContainer() return inventory.items[self] and inventory or fridge.items[self] and fridge or nil end
    for _, key in pairs({ "getIsCraftingConsumed", "isFavorite" }) do item[key] = function() return false end end
    for _, key in pairs({ "setJobType", "setJobDelta", "setChef" }) do item[key] = function() end end
    return item
end

---Eats, cooks or only counts. complete() is where the food gets used up, as in ISEatFoodAction and ISAddItemInRecipe.
local ISTestJob = ISBaseTimedAction:derive("ISTestJob")
local jobsDone = 0
function ISTestJob:isValid() return true end
function ISTestJob:complete()
    if self.usesUp then self.character:getInventory().items[self.usesUp] = nil else jobsDone = jobsDone + 1 end
    return true
end

local function newCook()
    local character = newCharacter()
    inventory, fridge, jobsDone = newContainer("none", true), newContainer("fridge", false), 0
    function character:getInventory() return inventory end
    function character:getFullName() return "Ann" end
    function character:getEmitter()
        return { isPlaying = function() return false end, playSound = function() return 1 end, stopSound = function() end, stopOrTriggerSound = function() end }
    end
    for _, name in pairs({ "hasTrait", "isPlayerMoving", "isWearingAwkwardGloves", "isSittingOnFurniture", "pressedMovement" }) do
        character[name] = function() return false end
    end
    for _, name in pairs({ "getX", "getY", "getZ" }) do character[name] = function() return 0 end end
    for _, name in pairs({ "getCurrentSquare", "clearVariable", "updateEquippedRadioFreq" }) do character[name] = function() end end
    return character
end

---@param usedUp table? the food that is gone when the job is done
local function addJob(character, usedUp)
    local action = ISBaseTimedAction.new(ISTestJob, character)
    action.maxTime, action.usesUp = 20, usedUp
    ISTimedActionQueue.add(action)
end

---The character has taken these out of the fridge and is going to use the first one.
---@param isUsedUp boolean
---@param names string[]
---@return string inFridge what is in the fridge in the end
local function cook(isUsedUp, names)
    local character, items, inFridge = newCook(), {}, {}
    for i = 1, #names do
        items[i] = newItem(names[i])
        inventory.items[items[i]] = true
    end
    addJob(character, isUsedUp and items[1] or nil)
    jobsDone = isUsedUp and 0 or -1
    for i = 1, #items do ISCraftingUI.ReturnItemToContainer(character, items[i], fridge) end
    addJob(character)
    workUntilDone(character)
    for i = 1, #items do if fridge.items[items[i]] then inFridge[#inFridge + 1] = names[i] end end
    return table.concat(inFridge, " ")
end

local inFridge = cook(false, { "Apple" })
check("what is left of an apple goes back into the fridge, and the next job gets done", inFridge == "Apple" and jobsDone == 1, inFridge .. " " .. jobsDone)
inFridge = cook(true, { "Apple" })
checkBug("the next job is lost after the apple has been eaten up", jobsDone == 0, jobsDone)
check("nothing goes back into the fridge", inFridge == "", inFridge)
inFridge = cook(true, { "Carrot", "Pot" })
checkBug("the pot doesn't go back into the fridge after the carrot has been used up", inFridge == "", inFridge)
if IS_FIXED then check("the pot goes back, and the next job gets done", inFridge == "Pot" and jobsDone == 1, inFridge .. " " .. jobsDone) end
inFridge = cook(false, { "Carrot", "Pot" })
check("both go back when something is left of the carrot", inFridge == "Carrot Pot" and jobsDone == 1, inFridge .. " " .. jobsDone)

-- This one isn't about putting something back. When its item is gone, the game stops everything, and that stays so.
local character, apple = newCook(), newItem("Apple")
inventory.items[apple] = true
addJob(character, apple)
ISTimedActionQueue.add(ISInventoryTransferUtil.newInventoryTransferAction(character, apple, inventory, fridge))
addJob(character)
workUntilDone(character)
check("a transfer that somebody has chosen stops as before when its item is gone", jobsDone == 0 and not fridge.items[apple], jobsDone)
check("no errors", #errors == 0, errors[1])
