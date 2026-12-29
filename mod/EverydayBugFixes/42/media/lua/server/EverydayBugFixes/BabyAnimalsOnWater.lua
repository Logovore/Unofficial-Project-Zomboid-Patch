-- Everyday Bug Fixes: a baby animal that grows up on the shore doesn't stop the game.
--
-- When a baby is old enough, the game puts a new, grown animal in its place (AnimalData.grow). On a water square, such as the shore of a
-- lake, the game leaves a new animal without its data, and the next line fails. The game stops, and stops again each time the save loads.
-- This file takes babies off the water before they can grow up there.

if isClient() then return end

local Switches = require("EverydayBugFixes/Switches")

---How far to look for dry land, in squares.
local LONGEST_WAY = 20

---@param animal IsoAnimal
---@return IsoGridSquare?
local function findDrySquare(animal)
    local animalX, animalY, z = animal:getXi(), animal:getYi(), animal:getZi()
    -- An animal zone often has a fence, so the animal should stay on its side.
    local animalZone = DesignationZoneAnimal.getZone(animalX, animalY, z)
    for distance = 1, LONGEST_WAY do
        for x = animalX - distance, animalX + distance do
            -- The squares at this distance form a ring. It has all squares of its first and its last column, and two of each other one.
            local step = math.abs(x - animalX) == distance and 1 or 2 * distance
            for y = animalY - distance, animalY + distance, step do
                local square = getSquare(x, y, z)
                local isDry = square and square:isFree(false) and not square:isWaterSquare()
                if isDry and DesignationZoneAnimal.getZone(x, y, z) == animalZone then return square end
            end
        end
    end
    return nil
end

---Follows AnimalManagerMain, which puts animals on the map.
---@param animal IsoAnimal
---@param square IsoGridSquare
local function moveTo(animal, square)
    animal:setForceX(square:getX() + 0.5)
    animal:setForceY(square:getY() + 0.5)
    animal:setCurrent(square)
    animal:setLast(square)
    animal:setMovingSquareNow()
end

---@param animal IsoAnimal
local function takeOffWater(animal)
    local square = getSquare(animal:getXi(), animal:getYi(), animal:getZi())
    -- An animal on a butcher hook doesn't grow.
    if not square or not square:isWaterSquare() or animal:isOnHook() or not animal:getData() or not animal:isBaby() then return end

    local drySquare = findDrySquare(animal)
    if drySquare then
        moveTo(animal, drySquare)
    else
        -- With nowhere to go, it stays a baby for longer.
        animal:setHoursSurvived(0)
    end
end

---@param animals ArrayList<IsoAnimal>|List<IsoAnimal>
local function takeAllOffWater(animals)
    for i = 0, animals:size() - 1 do
        takeOffWater(animals:get(i))
    end
end

---An animal can grow up in its first moment on loaded land.
---@param chunk IsoChunk
local function checkLoadedLand(chunk)
    if not chunk:hasWaterSquare() or not Switches.isOn("BabyAnimalsOnWater") then return end

    for x = 0, 7 do
        for y = 0, 7 do
            local square = chunk:getGridSquare(x, y, 0)
            if square and square:isWaterSquare() then takeAllOffWater(square:getAnimals()) end
        end
    end
end

---After that, animals grow up only when a new hour begins. The game calls this just before.
local function checkAllAnimals()
    if Switches.isOn("BabyAnimalsOnWater") then takeAllOffWater(getCell():getAnimals()) end
end

Events.LoadChunk.Add(checkLoadedLand)
Events.EveryHours.Add(checkAllAnimals)
