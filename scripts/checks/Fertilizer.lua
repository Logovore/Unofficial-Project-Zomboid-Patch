-- Test tool only, never part of the mod.
-- A character fertilizes plants, with the game's own cursor, queue and action.

load(TOOLS .. "/screen.lua")
ItemTag = { FERTILIZER = "FERTILIZER", COMPOST = "COMPOST" }
CharacterActionAnims = {}
for _, name in pairs({ "TimedActions/ISTimedActionQueue", "Farming/ISUI/ISFarmingMenu", "Farming/TimedActions/ISFertilizeAction" }) do require(name) end
-- Only its name and its condition matter here.
ISEquipWeaponAction = ISBaseTimedAction:derive("ISEquipWeaponAction")
function ISEquipWeaponAction:isValid() return self.character:getInventory():getItemWithID(self.item:getID()) ~= nil end
function ISEquipWeaponAction:complete()
    self.character.hand = self.item
    return true
end
-- Another mod can change the same function first, and look at the square. The game's own function doesn't.
local gamesIsFertilizeValid, seenSquare = ISFarmingMenu.isFertilizeValid, nil
function ISFarmingMenu:isFertilizeValid(square)
    seenSquare = square
    return gamesIsFertilizeValid(self)
end
loadFix()

local plants = {}
SFarmingSystem = { instance = { getLuaObjectAt = function(_, x) return plants[x] end } }
CFarmingSystem = { instance = { getLuaObjectOnSquare = function(_, x) return plants[x] end } }
farming_vegetableconf = { getObjectName = function() return "Cabbages" end }
function ISFarmingMenu.walkToPlant() return true end
function sendRemoveItemFromContainer() end

local function newPlant()
    local plant = { x = #plants + 1, doses = "" }
    function plant:updateFromIsoObject() end
    function plant:getIsoObject() return self end
    function plant:getObject() return self end
    function plant:fertilize(args) self.doses = self.doses .. (args.compost and "compost " or "fertilizer ") end
    plants[#plants + 1] = plant
    return plant
end

local lastId = 0
---@param kind string
---@param portions integer a tool is used up like a bag with one portion
local function newItem(kind, portions)
    lastId = lastId + 1
    local item = { id = lastId, portions = portions }
    function item:getID() return self.id end
    function item:getType() return kind end
    function item:hasTag(tag) return tag == "COMPOST" and kind == "CompostBag" or tag == "FERTILIZER" and kind == "Fertilizer" end
    function item:getCurrentUses() return self.portions end
    function item:UseAndSync()
        self.portions = self.portions - 1
        if self.portions <= 0 then self.bag.items[self] = nil end
    end
    for _, name in pairs({ "setJobType", "setJobDelta", "getPourType", "getContainer" }) do item[name] = function() end end
    return item
end

---@param items table[] the first one is in the hand
local function newGardener(items)
    local character, inventory = newCharacter(), { items = {} }
    ---@param isRight fun(item: table): boolean
    function inventory:getFirstEvalRecurse(isRight)
        for i = 1, #items do if self.items[items[i]] and isRight(items[i]) then return items[i] end end
        return nil
    end
    function inventory:containsEvalRecurse(isRight) return self:getFirstEvalRecurse(isRight) ~= nil end
    function inventory:containsTagRecurse(tag) return self:containsEvalRecurse(function(item) return item:hasTag(tag) end) end
    function inventory:containsTypeRecurse(kind) return self:containsEvalRecurse(function(item) return item:getType() == kind end) end
    function inventory:getItemWithID(id) return self:getFirstEvalRecurse(function(item) return item.id == id end) end
    inventory.getItemWithIDRecursiv = inventory.getItemWithID
    function inventory:Find() end
    for i = 1, #items do inventory.items[items[i]], items[i].bag = true, inventory end
    character.hand = items[1]
    function character:getInventory() return inventory end
    function character:getPrimaryHandItem() return inventory.items[self.hand] and self.hand or nil end
    return character
end

---A bag that is used up is gone.
function isKnownToServer(value) return type(value) ~= "table" or not value.bag or value.bag.items[value] == true end

ISWorldObjectContextMenu = { equip = function(character, handItem, kind)
    if handItem and handItem:getType() == kind then return handItem end
    local item = character:getInventory():getFirstEvalRecurse(function(one) return one:getType() == kind end)
    local action = ISBaseTimedAction.new(ISEquipWeaponAction, character)
    action.item, action.maxTime = item, 5
    ISTimedActionQueue.add(action)
    return item
end }

---The job that comes after the plants
local ISNextJob = ISBaseTimedAction:derive("ISNextJob")
local isNextJobDone = false
function ISNextJob:isValid() return true end
function ISNextJob:complete()
    isNextJobDone = true
    return true
end

---Clicks on new plants with the game's cursor and then chooses another job.
---@param onClick fun(menu: table) the game's function for a click
---@return string doses what each plant has got
local function clickOnPlants(character, count, onClick)
    local doses, clicked = {}, {}
    isNextJobDone = false
    for i = 1, count do
        clicked[i] = newPlant()
        ISFarmingMenu.cursor = { character = character, sq = clicked[i].x }
        onClick(ISFarmingMenu)
    end
    local job = ISBaseTimedAction.new(ISNextJob, character)
    job.maxTime = 5
    ISTimedActionQueue.add(job)
    workUntilDone(character)
    for i = 1, count do doses[i] = clicked[i].doses end
    return table.concat(doses, ", ")
end

---@return boolean
local function offersFertilizing(character)
    local square = newPlant().x
    ISFarmingMenu.cursor = { character = character, sq = square }
    local isOffered = ISFarmingMenu:isFertilizeValid(square)
    if seenSquare ~= square then error("the other mod's function didn't get the square") end
    return isOffered
end

for _, side in ipairs({ "single-player", "client" }) do
    SIDE = side
    -- ---------------------------------------------------------------- the cursor
    check(side .. ": the cursor works with fertilizer", offersFertilizing(newGardener({ newItem("Fertilizer", 8) })))
    check(side .. ": the cursor doesn't work without anything", not offersFertilizing(newGardener({ newItem("Hammer", 1) })))
    checkBug(side .. ": the cursor for fertilizing works with compost", offersFertilizing(newGardener({ newItem("Hammer", 1), newItem("CompostBag", 4) })))

    -- ---------------------------------------------------------------- one bag is enough
    local fertilize, compost = ISFarmingMenu.onFertilizeSquareSelected, ISFarmingMenu.onCompostSquareSelected
    local bag = newItem("Fertilizer", 8)
    local doses = clickOnPlants(newGardener({ bag }), 3, fertilize)
    check(side .. ": three plants get fertilizer out of a full bag", doses == "fertilizer , fertilizer , fertilizer " and bag.portions == 5 and isNextJobDone,
        doses .. bag.portions)

    -- ---------------------------------------------------------------- the bag is empty before the last plant
    bag = newItem("Fertilizer", 2)
    doses = clickOnPlants(newGardener({ bag }), 3, fertilize)
    if side == "single-player" then
        checkBug(side .. ": the third plant gets fertilizer out of an empty bag", doses == "fertilizer , fertilizer , fertilizer ", doses)
    else
        checkBug(side .. ": the next job is lost when the bag is empty", not isNextJobDone)
    end
    if IS_FIXED then
        check(side .. ": two portions are enough for two plants, and then comes the next job", doses == "fertilizer , fertilizer , " and isNextJobDone, doses)
    end

    -- ---------------------------------------------------------------- there is a second bag
    local secondBag, compostBag = newItem("Fertilizer", 8), newItem("CompostBag", 4)
    doses = clickOnPlants(newGardener({ newItem("Fertilizer", 1), compostBag, secondBag }), 3, fertilize)
    if IS_FIXED then
        check(side .. ": the character goes on with the second bag", doses == "fertilizer , fertilizer , fertilizer " and secondBag.portions == 6
            and compostBag.portions == 4 and isNextJobDone, doses .. secondBag.portions)
    end
    secondBag = newItem("CompostBag", 4)
    doses = clickOnPlants(newGardener({ newItem("CompostBag", 1), newItem("Fertilizer", 8), secondBag }), 2, compost)
    if IS_FIXED then
        check(side .. ": and with the second bag of compost", doses == "compost , compost " and secondBag.portions == 3 and isNextJobDone, doses .. secondBag.portions)
    end

    -- ---------------------------------------------------------------- quick clicks, before the bag is in the hand
    bag = newItem("Fertilizer", 1)
    doses = clickOnPlants(newGardener({ newItem("Hammer", 1), bag }), 2, fertilize)
    checkBug(side .. ": the next job is lost when the character was going to take the bag into the hand again", not isNextJobDone)
    check(side .. ": the first plant has its fertilizer", plants[#plants - 1].doses == "fertilizer ", doses)
end
check("no errors", #errors == 0, errors[1])
