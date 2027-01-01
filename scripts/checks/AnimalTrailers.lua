-- Test tool only, never part of the mod.
-- A player drives a trailer with two hens, with stand-ins that follow the game's Java code. The server's messages can come in any order.

SIDE = "client"
---How long a frame takes, in milliseconds
local FRAME = 20
---What the server's messages call the places of an animal (NetworkPlayerAI.AnimalLocationFlags)
local IN_WORLD, IN_TRAILER = 0, 2

---Like the game's ArrayList
local function newList()
    local list, items = {}, {}
    function list:size() return #items end
    function list:get(i) return items[i + 1] end
    function list:add(item) items[#items + 1] = item end
    function list:contains(item)
        for i = 1, #items do
            if items[i] == item then return true end
        end
        return false
    end
    function list:remove(item)
        for i = 1, #items do
            if items[i] == item then return table.remove(items, i) ~= nil end
        end
        return false
    end
    return list
end

local world, player, playerCount = newList(), nil, 1
function getCell() return { getAnimals = function()
    local copy = newList()
    for i = 0, world:size() - 1 do copy:add(world:get(i)) end
    return copy
end } end
function getNumActivePlayers() return playerCount end
function getSpecificPlayer(playerNum) return playerNum == 0 and player or nil end

local function newVehicle(x, y)
    local vehicle = { x = x, y = y, animals = newList(), totalSize = 0 }
    function vehicle:getAnimals() return self.animals end
    function vehicle:setCurrentTotalAnimalSize(size) self.totalSize = size end
    ---Follows BaseVehicle.addAnimalInTrailer().
    function vehicle:addAnimalInTrailer(animal)
        self.animals:add(animal)
        animal:setVehicle(self)
        animal:removeFromWorld()
        animal:removeFromSquare()
        animal.x, animal.y, self.totalSize = self.x, self.y, 0
        for i = 0, self.animals:size() - 1 do self.totalSize = self.totalSize + self.animals:get(i):getAnimalTrailerSize() end
    end
    return vehicle
end

local function newAnimal(trailerSize)
    local animal = { x = 0, y = 0 }
    function animal:getVehicle() return self.vehicle end
    function animal:setVehicle(vehicle) self.vehicle = vehicle end
    function animal:getAnimalTrailerSize() return trailerSize end
    function animal:removeFromWorld() world:remove(self) end
    function animal:removeFromSquare() self.isOnSquare = false end
    return animal
end

---Follows NetworkPlayerAI.parse(IsoAnimal) and tryAddAnimalToWorld().
local function receive(animal, place, trailer, x, y)
    if place == IN_TRAILER and not animal:getVehicle() then trailer:addAnimalInTrailer(animal) end
    if place == IN_WORLD and not animal.isOnSquare then
        animal.x, animal.y, animal.square, animal.isOnSquare = x, y, {}, true
        world:add(animal)
    end
end

---A frame of the game, after the server's messages. Follows BaseVehicle.update(), IsoAnimal.testCollideWithVehicles() and
---BaseVehicle.applyImpulseFromHitObject(). The physics move the trailer less often than the game draws it, so it stands still in every second
---frame, as on a fast computer.
local function runFrame(trailer, speed, frame)
    now = now + FRAME
    fire("OnTickEvenPaused", frame)
    for i = 0, trailer.animals:size() - 1 do trailer.animals:get(i).x, trailer.animals:get(i).y = trailer.x, trailer.y end
    if frame % 2 == 0 then trailer.y = trailer.y + speed end
    for i = 0, world:size() - 1 do
        local animal = world:get(i)
        local pushX, pushY = trailer.x - animal.x, trailer.y - animal.y
        local distance = math.sqrt(pushX * pushX + pushY * pushY)
        if speed > 0 and distance < 2 then
            trailer.pushes = (trailer.pushes or 0) + 1
            trailer.x, trailer.y = trailer.x + pushX / distance, trailer.y + pushY / distance
        end
    end
end
local function run(trailer, speed, frames)
    for frame = 1, frames do runFrame(trailer, speed, frame) end
end

local function isNowhere(vehicle) return vehicle.x ~= vehicle.x or vehicle.y ~= vehicle.y end
local function tell(trailer, animal)
    return string.format("trailer at %s %s, %d in it with the size %s, %d in the world, its animal has a vehicle: %s", tostring(trailer.x), tostring(trailer.y),
        trailer.animals:size(), tostring(trailer.totalSize), world:size(), tostring(animal:getVehicle() ~= nil))
end

---A trailer with two hens, and its driver
local function start()
    world = newList()
    local trailer, hen, otherHen = newVehicle(100, 200), newAnimal(10), newAnimal(15)
    receive(hen, IN_TRAILER, trailer)
    receive(otherHen, IN_TRAILER, trailer)
    player = { getVehicle = function(self) return self.vehicle end, vehicle = newVehicle(100, 196) }
    run(trailer, 0, 10)
    return trailer, hen, otherHen
end

loadFix()

local trailer, hen, otherHen = start()
run(trailer, 0.1, 200)
SAME("a drive when all messages come in the right order", tell(trailer, hen))

trailer, hen, otherHen = start()
receive(hen, IN_WORLD, trailer, 100, 200)
run(trailer, 0.1, 50)
checkBug("a trailer vanishes when a message about its animal comes too late", isNowhere(trailer), tell(trailer, hen))
if IS_FIXED then
    check("the hen waits for the server's next message, and nothing has pushed the trailer", not trailer.pushes and world:size() == 0 and trailer.animals:size() == 1 and trailer.totalSize == 15, tell(trailer, hen))
    receive(hen, IN_TRAILER, trailer)
    run(trailer, 0.1, 50)
    check("when it is in the trailer, it comes back there", trailer.animals:contains(hen) and trailer.animals:contains(otherHen) and trailer.totalSize == 25 and world:size() == 0 and not trailer.pushes, tell(trailer, hen))
end

trailer, hen, otherHen = start()
receive(hen, IN_WORLD, trailer, 100, 200)
runFrame(trailer, 0.1, 1)
if IS_FIXED then
    receive(hen, IN_WORLD, trailer, 103, 200)
    run(trailer, 0.1, 50)
    check("when it is beside the trailer, it comes back there", world:contains(hen) and hen.x == 103 and not hen:getVehicle() and not trailer.animals:contains(hen) and not isNowhere(trailer), tell(trailer, hen))
end

trailer, hen, otherHen = start()
trailer:addAnimalInTrailer(hen)
receive(hen, IN_WORLD, trailer, 100, 200)
run(trailer, 0.1, 50)
checkBug("the same when the game has listed the animal twice", isNowhere(trailer), tell(trailer, hen))
if IS_FIXED then check("it's gone from the list", not trailer.animals:contains(hen) and trailer.totalSize == 15, tell(trailer, hen)) end

-- The game takes an animal out of a trailer by making a new one. When the old one is in the world already, it stays there.
trailer, hen, otherHen = start()
receive(hen, IN_WORLD, trailer, 100, 200)
trailer.animals:remove(hen)
run(trailer, 0.1, 50)
checkBug("the same when the animal has just been taken out", isNowhere(trailer), tell(trailer, hen))

trailer, hen, otherHen = start()
player.vehicle = nil
receive(hen, IN_WORLD, trailer, 100, 200)
run(trailer, 0, 2000 / FRAME)
if IS_FIXED then
    check("nobody has to drive for that", world:size() == 0 and not trailer.animals:contains(hen), tell(trailer, hen))
    local searches, getCellBefore = 0, getCell
    function getCell()
        searches = searches + 1
        return getCellBefore()
    end
    run(trailer, 0, 10000 / FRAME)
    check("but then the fix looks only once a second", searches == 10, searches)
    getCell = getCellBefore
end

player, playerCount = nil, 0
run(trailer, 0, 100)
check("no player, no error", #errors == 0, errors[1])

for _, side in ipairs({ "single-player", "server" }) do
    trailer, hen = start()
    SIDE = side
    receive(hen, IN_WORLD, trailer, 100, 200)
    run(trailer, 0, 100)
    SAME("in " .. side .. ", the fix does nothing", tell(trailer, hen))
    SIDE = "client"
end
