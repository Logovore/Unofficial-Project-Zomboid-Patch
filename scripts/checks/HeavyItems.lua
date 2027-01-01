-- Test tool only, never part of the mod.
-- A character takes heavy things into both hands, with the game's own action.

ItemTag = {}
for _, name in pairs({ "ISTransferAction", "ISEquipWeaponAction", "ISEquipHeavyItem" }) do require("TimedActions/" .. name) end
loadFix()

ISInventoryPage = {}
DesignationZoneAnimal = { removeItemFromGround = function() end }
function ZombRandFloat() return 0.5 end
function getCore() return { getOptionDropItemsOnSquareCenter = function() return false end } end
function sendEquip() end
---What the server has told the players about containers
local messages = {}
function sendAddItemToContainer(container, item) messages[#messages + 1] = item.name .. " into " .. container.kind end
function sendRemoveItemFromContainer(container, item) messages[#messages + 1] = item.name .. " out of " .. container.kind end

---@param kind string
---@param character table? whose inventory it is
local function newContainer(kind, character)
    local container = { kind = kind, items = {} }
    function container:getType() return kind end
    function container:getCharacter() return character end
    function container:getParent() return nil end
    function container:getVehiclePart() return nil end
    function container:contains(item) return self.items[item] == true end
    function container:DoRemoveItem(item) self.items[item], item.container = nil, nil end
    container.Remove = container.DoRemoveItem
    function container:AddItem(item)
        -- As in the game, a thing is in one container at a time.
        if item.container then item.container.items[item] = nil end
        self.items[item], item.container = true, self
    end
    return container
end
ItemContainer = { new = newContainer, chainContainsContainingItem = function() return false end }

---@type table<table, boolean> the things on the ground
local onGround = {}
local square = {
    transmitRemoveItemFromSquare = function() end,
    removeWorldObject = function(_, worldItem) onGround[worldItem.item] = nil end,
    getApparentZ = function() return 0 end,
    getZ = function() return 0 end,
}
function square:AddWorldInventoryItem(item) onGround[item], item.worldItem = true, { item = item, getSquare = function() return square end } end

local function newThing(name)
    local thing = { name = name }
    function thing:getID() return 1 end
    function thing:getType() return name end
    function thing:getContainer() return self.container end
    function thing:getWorldItem() return self.worldItem end
    function thing:setWorldItem(worldItem) self.worldItem = worldItem end
    function thing:isForceDropHeavyItem() return true end
    for _, key in pairs({ "setJobType", "setJobDelta" }) do thing[key] = function() end end
    return thing
end

local function newCarrier()
    local character = newCharacter()
    character.hands = {}
    local inventory = newContainer("inventory", character)
    function character:getInventory() return inventory end
    function character:getCurrentSquare() return square end
    function character:getZ() return 0 end
    function character:isSeatedInVehicle() return false end
    function character:getPrimaryHandItem() return self.hands[1] end
    function character:getSecondaryHandItem() return self.hands[2] end
    function character:setPrimaryHandItem(item) self.hands[1] = item end
    function character:setSecondaryHandItem(item) self.hands[2] = item end
    function character:removeFromHands() self.hands = {} end
    return character
end

---@return boolean isInHands
local function carries(character, thing) return character.hands[1] == thing and character.hands[2] == thing and character:getInventory():contains(thing) end

---Ends the action, as the game or the server does it.
---@return string result "done", "refused" or "error"
local function take(character, thing)
    messages = {}
    local hasRun, isDone = pcall(ISEquipHeavyItem.complete, setmetatable({ character = character, item = thing }, ISEquipHeavyItem))
    return not hasRun and "error" or isDone and "done" or "refused"
end

for _, side in ipairs({ "single-player", "server" }) do
    SIDE = side
    -- In single player, the window for loot has put the thing into a container for the ground.
    local ore, character = newThing("Ore"), newCarrier()
    square:AddWorldInventoryItem(ore)
    if side == "single-player" then newContainer("floor"):AddItem(ore) end
    local result = take(character, ore)
    if side == "single-player" then
        checkBug(side .. ": a piece of ore is in the hands and on the ground", carries(character, ore) and onGround[ore], result)
    else
        checkBug(side .. ": taking a piece of ore from the ground is an error", result == "error", result)
    end
    if IS_FIXED then
        check(side .. ": it's only in the hands", result == "done" and carries(character, ore) and not onGround[ore] and not ore:getWorldItem(), result)
        if side == "server" then
            check(side .. ": the players hear of it", messages[#messages] == "Ore into inventory", table.concat(messages, ", "))
        end

        -- What the character has carried falls to the ground.
        local generator = newThing("Generator")
        square:AddWorldInventoryItem(generator)
        result = take(character, generator)
        check(side .. ": a generator takes the place of the ore", result == "done" and carries(character, generator) and onGround[ore] and not onGround[generator], result)

        result = take(character, nil)
        check(side .. ": whoever finds the place empty keeps the generator", result == "refused" and carries(character, generator), result)
    end

    -- From a container, it works without the fix.
    local crate, sack = newContainer("crate"), newThing("Sack")
    character = newCarrier()
    crate:AddItem(sack)
    result = take(character, sack)
    check(side .. ": a heavy thing out of a crate is in the hands", result == "done" and carries(character, sack) and not crate:contains(sack), result)
    SAME(side .. ": messages about the crate", table.concat(messages, ", "))

    -- Two players want the same thing.
    local other = newCarrier()
    result = take(other, sack)
    checkBug(side .. ": a thing jumps out of another player's hands", result == "done" and carries(other, sack), result)
    if IS_FIXED then check(side .. ": whoever was faster keeps it", result == "refused" and carries(character, sack) and not other.hands[1], result) end
end
check("no errors", #errors == 0, errors[1])
