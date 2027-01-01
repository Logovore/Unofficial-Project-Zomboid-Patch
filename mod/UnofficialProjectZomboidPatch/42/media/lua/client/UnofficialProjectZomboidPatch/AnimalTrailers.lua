-- Unofficial Project Zomboid Patch: a trailer with animals doesn't vanish together with its car and the driver.
--
-- On a server, the messages about an animal can arrive in another order than they were sent. Then a player's game can have the animal in
-- the trailer and in the world at once, and keeps it exactly at the middle of the trailer (NetworkPlayerAI.parse, BaseVehicle.update). As soon
-- as the trailer moves, the game thinks that it has hit this animal, and pushes it away from the animal. Both are at the same place, so the
-- push has no direction, and the numbers for it are NaN (BaseVehicle.applyImpulseFromHitObject). That takes the trailer, the car and everybody
-- in it off the map, on the server, too.
--
-- This file takes such an animal out of both places. The server's next message puts it where it really is, usually within two seconds.

local Switches = require("UnofficialProjectZomboidPatch/Switches")

---In milliseconds, while no player sits in a vehicle. Nothing can go wrong then, but the animal can be seen in the trailer.
local SEARCH_INTERVAL = 1000

---@type integer
local lastSearch = 0

---@return boolean
local function isAnyoneInVehicle()
    for playerNum = 0, getNumActivePlayers() - 1 do
        local player = getSpecificPlayer(playerNum)
        if player and player:getVehicle() then return true end
    end
    return false
end

---@param animal IsoAnimal
---@param trailer BaseVehicle
local function removeFromBothPlaces(animal, trailer)
    local animals = trailer:getAnimals()
    -- The game can list an animal twice.
    while animals:contains(animal) do animals:remove(animal) end
    ---@type number
    local totalSize = 0
    for i = 0, animals:size() - 1 do totalSize = totalSize + animals:get(i):getAnimalTrailerSize() end
    trailer:setCurrentTotalAnimalSize(totalSize)
    -- The server's message only puts an animal into a trailer if it has none yet.
    ---@diagnostic disable-next-line: param-type-mismatch
    animal:setVehicle(nil)

    animal:removeFromWorld()
    animal:removeFromSquare()
end

local function findAnimalsInBothPlaces()
    if not isClient() or not Switches.isOn("AnimalTrailers") then return end
    local now = getTimestampMs()
    if now - lastSearch < SEARCH_INTERVAL and not isAnyoneInVehicle() then return end
    lastSearch = now

    -- These are only the animals in the world. Those in a trailer aren't among them.
    local animals = getCell():getAnimals()
    for i = 0, animals:size() - 1 do
        local animal = animals:get(i)
        local trailer = animal:getVehicle()
        if trailer then removeFromBothPlaces(animal, trailer) end
    end
end

-- This event comes in every frame after the server's messages and before anything moves. OnTick would be too late.
Events.OnTickEvenPaused.Add(findAnimalsInBothPlaces)
