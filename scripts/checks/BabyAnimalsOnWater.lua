-- Test tool only, never part of the mod.
-- A lake shore with stand-ins for land and animals. The game's error itself is in Java: AnimalData.grow() fails on a water square.

local WIDTH = 40
local squares, isLandLoaded = {}, true
---Each character of the map stands for a square: "~" is water, "#" is taken, and "." is free and dry.
local function setLand(getKind)
    squares = {}
    for x = 0, WIDTH - 1 do
        for y = 0, WIDTH - 1 do
            local kind = getKind(x, y)
            local square = { x = x, y = y, animals = {} }
            function square:getX() return self.x end
            function square:getY() return self.y end
            function square:isWaterSquare() return kind == "~" end
            function square:isFree() return kind ~= "#" end
            function square:getAnimals() return javaList(self.animals) end
            squares[x .. " " .. y] = square
        end
    end
end
function getSquare(x, y, z) return isLandLoaded and z == 0 and squares[x .. " " .. y] or nil end
---Each zone is a list of the numbers minX, minY, maxX and maxY.
local zones = {}
DesignationZoneAnimal = { getZone = function(x, y)
    for i = 1, #zones do
        local zone = zones[i]
        if x >= zone[1] and y >= zone[2] and x <= zone[3] and y <= zone[4] then return zone end
    end
    return nil
end }

local animals = {}
function getCell() return { getAnimals = function() return javaList(animals) end } end
local function newAnimal(x, y, isBaby, isOnHook)
    local animal = { x = x + 0.3, y = y + 0.8, hours = 100 }
    function animal:getXi() return math.floor(self.x) end
    function animal:getYi() return math.floor(self.y) end
    function animal:getZi() return 0 end
    function animal:setForceX(value) self.x = value end
    function animal:setForceY(value) self.y = value end
    function animal:setCurrent(square) self.square = square end
    function animal:setLast() end
    function animal:setMovingSquareNow() self.isMoved = true end
    function animal:isBaby() return isBaby end
    function animal:isOnHook() return isOnHook or false end
    function animal:getData() return {} end
    function animal:setHoursSurvived(hours) self.hours = hours end
    animals[#animals + 1] = animal
    local square = squares[x .. " " .. y]
    square.animals[#square.animals + 1] = animal
    return animal
end
---Follows IsoAnimal and AnimalData.grow(): an animal that is old enough and not on a hook grows up, and that fails on water.
local function doesGrowingFail(animal)
    local square = getSquare(animal:getXi(), animal:getYi(), 0)
    return animal:isBaby() and animal.hours >= 100 and square ~= nil and square:isWaterSquare()
end
local function place(animal) return animal:getXi() .. " " .. animal:getYi() end

loadFix()

-- The lake is on the left, and its shore ends at x = 9.
local function shore(x) return x < 10 and "~" or "." end
setLand(shore)
local calf = newAnimal(8, 20, true)
fire("EveryHours")
checkBug("a baby that grows up in shallow water stops the game", doesGrowingFail(calf), place(calf))
if IS_FIXED then check("it stands on the nearest dry square, in its middle", place(calf) == "10 18" and calf.x == 10.5 and calf.square ~= nil, place(calf)) end

local function newChunk(hasWater)
    return { hasWaterSquare = function() return hasWater end, getGridSquare = function(_, x, y, z) return getSquare(x + 4, y + 16, z) end }
end
animals = {}
setLand(shore)
calf = newAnimal(8, 20, true)
fire("LoadChunk", newChunk(true))
checkBug("the same in the first moment after its land is loaded", doesGrowingFail(calf), place(calf))

animals = {}
setLand(shore)
zones = { { 5, 15, 25, 25 } }
calf = newAnimal(6, 24, true)
fire("EveryHours")
if IS_FIXED then check("a baby in an animal zone stays in its zone", DesignationZoneAnimal.getZone(calf:getXi(), calf:getYi()) == zones[1] and not doesGrowingFail(calf), place(calf)) end
setLand(function(x) return x < 26 and "~" or "." end)
animals = {}
calf = newAnimal(24, 20, true)
fire("EveryHours")
if IS_FIXED then check("without dry land in its zone, it stays there and a baby for longer", place(calf) == "24 20" and calf.hours == 0, place(calf) .. " " .. calf.hours) end
zones = {}

setLand(function(x) return x < 10 and "~" or x < 13 and "#" or "." end)
animals = {}
calf = newAnimal(9, 20, true)
fire("EveryHours")
if IS_FIXED then check("it isn't put into a wall or a tree", calf:getXi() == 13, place(calf)) end
setLand(function() return "~" end)
animals = {}
calf = newAnimal(20, 20, true)
fire("EveryHours")
checkBug("in the middle of a lake, it stops the game as well", doesGrowingFail(calf), calf.hours)

setLand(shore)
animals = {}
local cow, hung, dry = newAnimal(5, 5, false), newAnimal(6, 6, true, true), newAnimal(15, 15, true)
fire("EveryHours")
fire("LoadChunk", newChunk(true))
check("grown animals, animals on a hook and animals on dry land stay where they are", not cow.isMoved and not hung.isMoved and not dry.isMoved
    and hung.hours == 100 and dry.hours == 100)
animals = {}
calf = newAnimal(8, 20, true)
isLandLoaded = false
fire("EveryHours")
check("an animal whose land isn't loaded stays as it is", not calf.isMoved and calf.hours == 100)
isLandLoaded = true
fire("LoadChunk", newChunk(false))
check("land without water isn't looked at", not calf.isMoved)
check("no errors", #errors == 0, errors[1])

if IS_FIXED then
    SIDE = "client"
    local count = countAllHandlers()
    load(FIX_FILE)
    check("a joined player's game leaves the animals to the server", countAllHandlers() == count)
end
