-- Unofficial Project Zomboid Patch: a chicken that doesn't fit into a full hutch stays in the player's hands.
--
-- IsoHutch.addAnimalInside() says no when every place is taken. ISPutAnimalInHutch:complete() doesn't look at the answer, and removes the
-- chicken from the player's hands all the same. Then it is nowhere. The game's menu does check for a full hutch, but it counts only the
-- animals on the perches, and not the ones in nest boxes or the dead ones.

require("TimedActions/Animals/ISPutAnimalInHutch")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

---Follows IsoHutch.isHutchPositionOccupied().
---@param hutch IsoHutch
---@param place integer
---@return boolean
local function isTaken(hutch, place)
    if hutch:getAnimal(place) or hutch:getDeadBody(place) then return true end

    -- An animal in a nest box keeps its own place.
    for nestBox = 0, hutch:getMaxNestBox() do
        local animal = hutch:getAnimalInNestBox(nestBox)
        if animal and animal:getData():getPreferredHutchPosition() == place then return true end
    end
    return false
end

---Follows IsoHutch.addAnimalInside().
---@param hutch IsoHutch
---@param animal IsoAnimal
---@return boolean
local function hasRoomFor(hutch, animal)
    -- The animal's own place can come from a larger hutch, so it can lie outside this hutch's places.
    local ownPlace = animal:getData():getPreferredHutchPosition()
    if ownPlace ~= -1 and not isTaken(hutch, ownPlace) then return true end

    for place = 0, hutch:getMaxAnimals() - 1 do
        if not isTaken(hutch, place) then return true end
    end
    return false
end

---@param action ISPutAnimalInHutch
---@return boolean
local function isHutchFull(action)
    local item = action.character:getPrimaryHandItem()
    if not item or not instanceof(item, "AnimalInventoryItem") then return false end

    ---@cast item AnimalInventoryItem
    return not hasRoomFor(action.hutch, item:getAnimal())
end

---@param character IsoPlayer
local function sayHutchIsFull(character)
    HaloTextHelper.addBadText(character, getText("IGUI_PutAnimalInHutch_HutchFull"))
end

local originalComplete = ISPutAnimalInHutch.complete
local originalStop = ISPutAnimalInHutch.stop

---Runs in single-player and on a server.
---@return boolean success
function ISPutAnimalInHutch:complete()
    if not Switches.isOn("FullHutch") or not isHutchFull(self) then return originalComplete(self) end

    if not isServer() then sayHutchIsFull(self.character) end
    return false
end

---When a server says no, the action stops in the player's game. The message comes from there, in the player's own language.
function ISPutAnimalInHutch:stop()
    originalStop(self)
    if isClient() and Switches.isOn("FullHutch") and isHutchFull(self) then sayHutchIsFull(self.character) end
end
