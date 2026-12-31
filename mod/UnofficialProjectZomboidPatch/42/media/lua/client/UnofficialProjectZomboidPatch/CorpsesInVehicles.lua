-- Unofficial Project Zomboid Patch: "Grab Corpse From" and "Drop Corpse Into" work at a vehicle whose door is closed.
--
-- The game wants to open the door first. But it asks whether the character can unlock the door, and a door that isn't locked can't be
-- unlocked. So the character walks to the vehicle and does nothing. A closed trunk stays closed even with the key, because the game only
-- looks for the door of a seat.

require("BodyDragging/corpseStorageCheck")
require("TimedActions/ISQueueActionsAction")
require("TimedActions/ISTimedActionQueue")
require("Vehicles/TimedActions/ISOpenVehicleDoor")
require("Vehicles/TimedActions/ISUnlockVehicleDoor")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

---In milliseconds.
local LONGEST_WAIT = 2000

---@param action table
local function addAction(action)
    -- Without this, the game refuses the action while the character drags a corpse.
    action.allowedWhileDraggingCorpses = true
    ISTimedActionQueue.add(action)
end

---On a server, a player's game hears a moment after the action that the door is open.
---@param action ISQueueActionsAction
---@param doorPart VehiclePart
local function waitUntilOpen(action, doorPart)
    local originalWaitToStart = action.waitToStart
    ---@type integer?
    local waitingSince

    ---@return boolean
    function action:waitToStart()
        waitingSince = waitingSince or getTimestampMs()
        local isWaiting = not doorPart:getDoor():isOpen() and getTimestampMs() - waitingSince < LONGEST_WAIT
        return isWaiting or originalWaitToStart(self)
    end
end

---@param gameFunction fun(playerNum: integer, container: ItemContainer)
---@return fun(playerNum: integer, container: ItemContainer)
local function openDoorFirst(gameFunction)
    return function(playerNum, container)
        local player = getSpecificPlayer(playerNum)
        local isDoorInTheWay = container:doesVehicleDoorNeedOpening() and container:canCharacterOpenVehicleDoor(player)
        if not isDoorInTheWay or not Switches.isOn("CorpsesInVehicles") then
            gameFunction(playerNum, container)
            return
        end
        if not luautils.walkToContainer(container, playerNum) then return end

        local doorPart = container:getVehicleDoorPart()
        if doorPart:getDoor():isLocked() then addAction(ISUnlockVehicleDoor:new(player, doorPart)) end
        addAction(ISOpenVehicleDoor:new(player, doorPart:getVehicle(), doorPart))
        local rest = ISQueueActionsAction:new(player, function() gameFunction(playerNum, container) end)
        waitUntilOpen(rest, doorPart)
        addAction(rest)
    end
end

corpseStorageCheck.onGrabCorpseFrom = openDoorFirst(corpseStorageCheck.onGrabCorpseFrom)
corpseStorageCheck.onDropCorpseInto = openDoorFirst(corpseStorageCheck.onDropCorpseInto)
