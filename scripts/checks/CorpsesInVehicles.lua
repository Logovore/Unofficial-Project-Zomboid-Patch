-- Test tool only, never part of the mod.
-- A player takes a corpse out of a vehicle and puts it back in, with the game's own functions for the menu, its queue and its actions.
-- The vehicle follows BaseVehicle.java, ItemContainer.java and the game's Lua functions for vehicles.

load(TOOLS .. "/screen.lua")
load(TOOLS .. "/game_items.lua")
JoypadState = { players = {} }
for _, name in pairs({ "luautils", "ISUI/ISContextMenu", "ISUI/ISInventoryPane", "ISUI/ISInventoryPaneContextMenu", "TimedActions/ISTimedActionQueue",
        "TimedActions/ISQueueActionsAction", "TimedActions/ISGrabCorpseItem", "TimedActions/ISDropCorpseIntoContainer",
        "Vehicles/TimedActions/ISPathFindAction", "Vehicles/TimedActions/ISOpenVehicleDoor", "Vehicles/TimedActions/ISCloseVehicleDoor",
        "Vehicles/TimedActions/ISUnlockVehicleDoor", "Vehicles/ISUI/ISVehicleMenu", "BodyDragging/corpseStorageCheck" }) do
    require(name)
end
loadFix()

-- What isn't running here: the other windows, and the messages between a server and its players
for _, name in pairs({ "forceDropHeavyItems", "sendRemoveItemFromContainer" }) do _G[name] = function() end end
function getGameSpeed() return 1 end
function getPlayerLoot() return setmetatable({}, { __index = function() return function() end end }) end
function getPlayerInventory() return { inventory = "the player's inventory" } end
BehaviorResult = { Failed = "Failed", Succeeded = "Succeeded" }

-- ---------------------------------------------------------------- the player and the vehicle
---What the player and the vehicle do, one after the other.
local steps = {}
---The game often sends a player to the same place twice. That takes no time and doesn't matter here.
local function addStep(text)
    if steps[#steps] ~= text then steps[#steps + 1] = text end
end

---How many frames the news about a door needs from the server to the player's game. The word that the action is done needs answerDelay.
local doorDelay = 10
local doorNews = {}
Events.OnTick.Add(function()
    for i = 1, #doorNews do
        local news = doorNews[i]
        news.framesLeft = news.framesLeft - 1
        if news.framesLeft == 0 then news.door.values.client = { isOpen = news.isOpen, isLocked = news.isLocked } end
    end
end)

local player
function getSpecificPlayer() return player end

---@param hasKey boolean
---@param draggedCorpse string? what the player drags along
local function newPlayer(hasKey, draggedCorpse)
    player = newCharacter()
    player.hasKey, player.corpse, player.isAtVehicle = hasKey, draggedCorpse, false
    function player:isDraggingCorpse() return self.corpse ~= nil end
    function player:getGrapplingTarget() return self.corpse end
    function player:throwGrappledIntoInventory(container)
        addStep("put in")
        container.corpse, self.corpse = self.corpse, nil
    end
    function player:pickUpCorpseItem(item) addStep("take") self.corpse = item.name end
    function player:isItemInBothHands() return false end
    function player:getPrimaryHandItem() return nil end
    function player:getSecondaryHandItem() return nil end
    function player:getInventory() return "the player's inventory" end
    function player:getIndex() return 0 end
    function player:getVehicle() return nil end
    function player:PlayAnim() end
    function player:getSpriteDef() return { isFinished = function() return true end } end
    function player:setPath2() end
    function player:clearVariable() end
    function player:pressedMovement() return false end
    function player:pressedCancelAction() return false end
    local pathFinder = { cancel = function() end }
    function pathFinder:pathToVehicleArea(_, area) self.area = area end
    function pathFinder:update()
        addStep("walk to " .. self.area)
        player.isAtVehicle = true
        return BehaviorResult.Succeeded
    end
    function player:getPathFindBehavior2() return pathFinder end
end

---@param doorId string "TrunkDoor", or the ID of the door of a seat
---@param isOpen boolean
---@param isLocked boolean
---@param corpse string?
---@return ItemContainer
local function newContainer(doorId, isOpen, isLocked, corpse)
    local isSeat = doorId ~= "TrunkDoor"
    -- A server and the player's game each have their own state of the door.
    local values = { server = { isOpen = isOpen, isLocked = isLocked }, client = { isOpen = isOpen, isLocked = isLocked } }
    local function get() return isClient() and values.client or values.server end
    local door = { values = values, isOpen = function() return get().isOpen end, isLocked = function() return get().isLocked end }
    function door:isLockBroken() return false end
    function door:setOpen(isOpenNow)
        addStep(isOpenNow and "open " .. doorId or "close " .. doorId)
        get().isOpen = isOpenNow
    end

    local vehicle = setmetatable({ javaType = "BaseVehicle" }, { __index = function() return function() end end })
    local doorPart = { getDoor = function() return door end, getId = function() return doorId end, getVehicle = function() return vehicle end,
        getContainerSeatNumber = function() return -1 end }
    local area = isSeat and "SeatFrontLeft" or "TruckBed"
    local container = { corpse = corpse }
    local part = { getArea = function() return area end, getIndex = function() return 7 end, getVehicle = function() return vehicle end,
        getDoor = function() end }
    function vehicle:getSquare() return "the vehicle's square" end
    function vehicle:canAccessContainer() return player.isAtVehicle and get().isOpen end
    function vehicle:toggleLockedDoor(_, character)
        if not get().isLocked or not character.hasKey then return end
        addStep("unlock " .. doorId)
        get().isLocked = false
    end
    function vehicle:transmitPartDoor()
        doorNews[#doorNews + 1] = { door = door, isOpen = get().isOpen, isLocked = get().isLocked, framesLeft = doorDelay }
    end
    function vehicle:isPreviouslyEntered() return true end
    function vehicle:getPartById() return nil end
    function vehicle:getPartCount() return 0 end

    function container:getType() return area end
    function container:getParent() return vehicle end
    function container:getVehiclePart() return part end
    function container:isInCharacterInventory() return false end
    function container:contains(item) return self.corpse == item.name end
    function container:DoRemoveItem() self.corpse = nil end
    function container:findHumanCorpseItem()
        local item = { name = self.corpse }
        function item:getContainer() return container end
        function item:isHumanCorpse() return true end
        function item:getFullType() return "Base.CorpseMale" end
        function item:setJobDelta() end
        function item:setJobType() end
        return self.corpse and item
    end
    function container:doesVehicleDoorNeedOpening() return not get().isOpen end
    function container:canCharacterOpenVehicleDoor(character) return character ~= nil and (not get().isLocked or character.hasKey) end
    function container:canCharacterUnlockVehicleDoor(character) return character ~= nil and get().isLocked and character.hasKey end
    function container:getVehicleDoorPart() return doorPart end
    function container:getVehicleSeatDoorPart() return isSeat and doorPart or nil end
    return container
end

-- ---------------------------------------------------------------- the two entries of the menu
---The menu looks both functions up when it opens.
---@return string steps
local function grab(container)
    steps, errors = {}, {}
    corpseStorageCheck.onGrabCorpseFrom(0, container)
    workUntilDone(player)
    return table.concat(steps, ", ")
end
local function drop(container)
    steps, errors = {}, {}
    corpseStorageCheck.onDropCorpseInto(0, container)
    workUntilDone(player)
    return table.concat(steps, ", ")
end

for _, side in ipairs({ "single-player", "client" }) do
    SIDE = side
    local where = side == "client" and " (on a server)" or ""
    for _, doorId in ipairs({ "TrunkDoor", "DoorFrontLeft" }) do
        local walk = "walk to " .. (doorId == "TrunkDoor" and "TruckBed" or "SeatFrontLeft")
        local at = " at " .. doorId .. where

        newPlayer(false)
        local result = grab(newContainer(doorId, true, false, "Bob"))
        check("an open door: the player takes the corpse" .. at, result == walk .. ", take", result)

        newPlayer(false)
        result = grab(newContainer(doorId, false, false, "Bob"))
        checkBug("a closed door: the player only walks there" .. at, result == walk and not player.corpse, result)
        if IS_FIXED then
            check("the player opens the door and takes the corpse" .. at, result == walk .. ", open " .. doorId .. ", take" and player.corpse == "Bob", result)
        end

        newPlayer(true)
        result = grab(newContainer(doorId, false, true, "Bob"))
        checkBug("a locked door: even with the key, the player only walks there" .. at, result == walk, result)
        if IS_FIXED then
            check("the player unlocks the door first" .. at, result == walk .. ", unlock " .. doorId .. ", open " .. doorId .. ", take", result)
        end

        newPlayer(false)
        result = grab(newContainer(doorId, false, true, "Bob"))
        check("a locked door without the key stays closed" .. at, result == walk and not player.corpse, result)

        newPlayer(false, "Bob")
        local container = newContainer(doorId, true, false)
        result = drop(container)
        check("an open door: the player puts the corpse in" .. at, container.corpse == "Bob" and not result:contains("open"), result)

        newPlayer(false, "Bob")
        container = newContainer(doorId, false, false)
        result = drop(container)
        checkBug("a closed door: the player keeps the corpse" .. at, result == walk and player.corpse == "Bob", result)
        if IS_FIXED then
            check("the player opens the door and puts the corpse in" .. at, result == walk .. ", open " .. doorId .. ", put in" and container.corpse == "Bob", result)
            check("the game doesn't refuse anything" .. at, #player.says == 0, player.says[1])
        end

        newPlayer(true, "Bob")
        container = newContainer(doorId, false, true)
        result = drop(container)
        if IS_FIXED then
            check("the player unlocks the door first, with a corpse in the hands, too" .. at,
                result == walk .. ", unlock " .. doorId .. ", open " .. doorId .. ", put in" and container.corpse == "Bob", result)
        end
        check("no errors" .. at, #errors == 0, errors[1])
    end
end

if IS_FIXED then
    -- The door may stay closed, for example because somebody else has locked it.
    doorDelay = 100000
    newPlayer(false)
    local result = grab(newContainer("TrunkDoor", false, false, "Bob"))
    check("when the door doesn't open in the player's game, the player gives up", not player.corpse and not player.actions[1], result)
    check("without an error", #errors == 0, errors[1])
end
