-- Test tool only, never part of the mod.
-- A small farm of the game's own farming code, on the ground, on a roof, in a house and in a cellar, with three players on a server.
-- After each step of ten minutes, the checks compare what the players' games know about each plant with the server.
-- The runs use the same chance, so the farms have to turn out the same.

load(TOOLS .. "/farm.lua")
SIDE = "server"
loadFarming()
require("Farming/ISUI/ISFarmingMenu")

-- ---------------------------------------------------------------- where the fix does nothing, and what it replaces
---@return table<string, function> all functions of the farming code by name
local function getFunctions()
    local all = {}
    for name, part in pairs({ SFarmingSystem = SFarmingSystem, SPlantGlobalObject = SPlantGlobalObject, SFarmingSystemCommands = SFarmingSystemCommands,
            SGlobalObjectSystem = SGlobalObjectSystem, SGlobalObject = SGlobalObject, farming_vegetableconf = farming_vegetableconf, ISFarmingMenu = ISFarmingMenu }) do
        for key, value in pairs(part) do if type(value) == "function" then all[name .. "." .. tostring(key)] = value end end
    end
    return all
end
if HAS_MOD then
    local before, handlerCount = getFunctions(), countAllHandlers()
    local function countReplaced()
        local replaced = {}
        for name, value in pairs(getFunctions()) do if before[name] ~= value then replaced[#replaced + 1] = name end end
        table.sort(replaced)
        return table.concat(replaced, " ")
    end
    for _, side in pairs({ "single-player", "client" }) do
        SIDE = side
        load(FIX_FILE)
        check("the fix does nothing here: " .. side, countReplaced() == "" and countAllHandlers() == handlerCount, countReplaced())
    end
    SIDE = "server"
    loadFix()
    check("on a server, the fix replaces two functions of the farming code", countReplaced() == "SFarmingSystem.EveryTenMinutes SPlantGlobalObject.saveData", countReplaced())
end

-- What the rule for digging asks a player's game. There is soil everywhere, but it doesn't count on a tile with a furrow or a plant.
CFarmingSystem = { instance = { getLuaObjectOnSquare = function(_, square) return SFarmingSystem.instance:getLuaObjectOnSquare(square) end } }
ISShovelGroundCursor = { GetDirtGravelSand = function(square) return not CFarmingSystem.instance:getLuaObjectOnSquare(square) and "dirt" or nil end }

-- ---------------------------------------------------------------- the farm on the ground: 100 plants of all kinds and 20 empty furrows
local SIZE, ROUNDS = 12, 52         -- the fix takes 50 rounds, and two to be sure that nobody sleeps
local order = SFarmingSystemCommands
local squares, kinds = {}, {}
for kind in pairs(farming_vegetableconf.props) do kinds[#kinds + 1] = kind end
table.sort(kinds)
for i = 0, SIZE * SIZE - 1 do squares[#squares + 1] = newSquare(i % SIZE, math.floor(i / SIZE), 0, i % SIZE ~= 11) end
-- Right above and below its first plants: a roof on floor 2 (squares 145 to 184), a room on floor 1 (185 to 194) and a cellar (195 to 199)
local ROOF, ROOM, LAST = 145, 185, 199
for i = 0, 39 do squares[#squares + 1] = newSquare(i % 8, math.floor(i / 8), 2, true) end
for i = 0, 9 do squares[#squares + 1] = newSquare(i, 0, 1, false) end
for i = 0, 4 do squares[#squares + 1] = newSquare(i, 0, -1, false) end

local ann, ben = addPlayer("Ann", true, 5, 13), addPlayer("Ben", true, 13, 5)
local farm = startFarming()

local function at(i, more)
    local args = { x = squares[i].x, y = squares[i].y, z = squares[i].z }
    for key, value in pairs(more or {}) do args[key] = value end
    return args
end
local function plantAt(i) return farm:getLuaObjectOnSquare(squares[i]) end
local function grow(i, kind)
    order.plow(ann, at(i))
    if kind then
        order.seed(ann, at(i, { typeOfSeed = kind, skill = 5 }))
        order.water(ann, at(i, { uses = 4 + i % 5 }))
    end
end
for i = 1, 120 do grow(i, i <= 100 and kinds[(i - 1) % #kinds + 1]) end

-- ---------------------------------------------------------------- the farm above and below the ground, and the game's rule for it
---On how many of these squares may a player dig?
local function countDiggable(first, last)
    local count = 0
    for i = first, last do if ISFarmingMenu.canDigHereSquare(squares[i]) then count = count + 1 end end
    return count
end
check("without the setting 'Farms not on Ground Level', digging is only possible on the ground", countDiggable(121, SIZE * SIZE) == 24 and countDiggable(ROOF, LAST) == 0,
    countDiggable(121, SIZE * SIZE) .. " " .. countDiggable(ROOF, LAST))
sandbox.PlaceDirtAboveground = true
check("with it, digging is possible on the other floors too", countDiggable(ROOF, LAST) == LAST - ROOF + 1, countDiggable(ROOF, LAST))
for i = ROOF, LAST do grow(i, i % 8 > 0 and kinds[(i * 7) % #kinds + 1]) end
local PLANTS = farm:getLuaObjectCount()

-- ---------------------------------------------------------------- what a player's game knows, compared with the server
local function isEqual(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for key, value in pairs(a) do if not isEqual(value, b[key]) then return false end end
    for key in pairs(b) do if a[key] == nil then return false end end
    return true
end
local function isKnown(player, i)
    local plant, copy = plantAt(i), player.copy[nameOf(squares[i])]
    local object = plant and plant:getIsoObject()
    if not object then return copy == nil end
    if copy == nil then return false end
    for j = 1, #savedKeys do if not isEqual(plant[savedKeys[j]], copy[savedKeys[j]]) then return false end end
    return isEqual(object:getModData(), copy)
end
local function countUnknown(player)
    local count = 0
    for i = 1, #squares do if squares[i].isLoaded and not isKnown(player, i) then count = count + 1 end end
    return count
end

local wrong, inItsRound, mostInOne, longest = 0, 0, 0, 0
---One step of ten minutes and the rounds after it. Now and then, the step comes last in its round.
local function step()
    local before = messages
    serverRound(true, tens % 3 == 0)
    inItsRound = math.max(inItsRound, messages - before)
    for _ = 1, ROUNDS do
        before = messages
        serverRound()
        mostInOne = math.max(mostInOne, messages - before)
    end
    wrong = wrong + countUnknown(ann) + countUnknown(ben)
    for i = 1, #squares do
        local plant = plantAt(i)
        local object = plant and plant.state ~= "destroyed" and plant.state ~= "harvested" and plant:getIsoObject()
        if object then longest = math.max(longest, tens - (object.lastMessage or tens)) end
    end
end
---@return integer sent how many messages went out
local function steps(count)
    wrong = 0
    local before = messages
    for _ = 1, count do step() end
    return messages - before
end

local function sumOfWater(first, last)
    local sum = 0
    for i = first, last do if plantAt(i) and plantAt(i).state == "seeded" then sum = sum + plantAt(i).waterLvl end end
    return sum
end

steps(1)
inItsRound, mostInOne, longest = 0, 0, 0
local sent = steps(72)
check("dry weather, 72 steps: both players know every plant after each step", wrong == 0, wrong)
checkBug("in dry weather, the server sends every plant in every step, although hardly anything changes", sent > 0.15 * 72 * PLANTS, sent)
print("COUNT messages in dry weather, 72 steps with " .. PLANTS .. " plants: " .. sent)
check("all furrows and plants above and below the ground are there", farm:getLuaObjectCount() == PLANTS and PLANTS == 120 + LAST - ROOF + 1, farm:getLuaObjectCount())
local onRoof, inside = sumOfWater(ROOF, ROOM - 1), sumOfWater(ROOM, LAST)
rain = 0.4
sent = steps(12)
rain = 0
check("rain, 12 steps: both players know every plant after each step", wrong == 0, wrong)
check("the rain reaches the plants on the roof, and not the ones in the house and in the cellar", sumOfWater(ROOF, ROOM - 1) > onRoof and sumOfWater(ROOM, LAST) <= inside,
    onRoof .. " " .. sumOfWater(ROOF, ROOM - 1) .. " " .. inside .. " " .. sumOfWater(ROOM, LAST))
print("COUNT messages in the rain, 12 steps with " .. PLANTS .. " plants: " .. sent)
checkBug("the server sends all plants at once", mostInOne == 0 and inItsRound > 100, inItsRound)
if IS_FIXED then
    check("nothing goes out in the round of the step itself, and at most 4 plants in one round", inItsRound == 0 and mostInOne <= math.ceil(PLANTS / 50) and mostInOne > 0, mostInOne)
    check("every plant goes out at least every 12 steps, which is two hours", longest < 12 and longest > 6, longest)
end

-- ---------------------------------------------------------------- what players do
local function act(label, i, does)
    local key = nameOf(squares[i])
    local before = ann.copy[key]
    does()
    local isNew = not isEqual(before, ann.copy[key]) and isKnown(ann, i) and isKnown(ben, i)
    local plant = plantAt(i)
    local object = plant and plant.state ~= "destroyed" and plant.state ~= "harvested" and plant:getIsoObject()
    local count = object and object.messages or 0
    step()
    if object then
        check(label .. ": both players know it at once, and it goes out again with the next step", isNew and (object.messages or 0) > count, isNew)
    else
        check(label .. ": both players know it at once", isNew)
    end
end
wrong = 0
act("a new furrow", 121, function() order.plow(ann, at(121)) end)
act("sowing", 121, function() order.seed(ann, at(121, { typeOfSeed = "Potatoes", skill = 5 })) end)
act("watering", 121, function() order.water(ann, at(121, { uses = 3 })) end)
act("fertilizing", 121, function() order.fertilize(ann, at(121, { skill = 5, uses = 1 })) end)
act("a plant gets aphids", 121, function() order.cheat(ann, at(121, { var = "aphidLvl", count = 40 })) end)
act("spraying against them", 121, function() order.cureAphids(ann, at(121, { uses = 2, skill = 5 })) end)
local ripe
for i = 1, 100 do
    local plant = plantAt(i)
    if not ripe and plant and plant:isAlive() and plant.state == "seeded" and not farming_vegetableconf.props[plant.typeOfSeed].growBack then ripe = i end
end
plantAt(ripe).hasVegetable = true
act("harvesting", ripe, function() order.harvest(ann, at(ripe)) end)
local alive
for i = ripe + 1, 100 do if not alive and plantAt(i) and plantAt(i).state == "seeded" then alive = i end end
act("trampling a plant", alive, function() order.destroy(ann, at(alive)) end)
act("digging up a plant", 100, function() order.removePlant(ann, at(100)) end)

---The same on the roof. Some furrows up there are still empty.
local function workOnRoof(setting)
    sandbox.PlaceDirtAboveground = setting == "on"
    local tile, furrow
    for i = ROOF, ROOM - 1 do
        local plant = plantAt(i)
        if not furrow and plant and plant.state == "plow" then furrow = i end
        if not tile and plant and plant.state == "seeded" and not farming_vegetableconf.props[plant.typeOfSeed].growBack then tile = i end
    end
    local label = "on the roof, with the setting " .. setting .. ": "
    act(label .. "watering", tile, function() plantAt(tile).waterLvl = 20 order.water(ann, at(tile, { uses = 3 })) end)
    act(label .. "fertilizing", tile, function() order.fertilize(ann, at(tile, { skill = 5, uses = 1 })) end)
    act(label .. "sowing in an empty furrow", furrow, function() order.seed(ann, at(furrow, { typeOfSeed = "Potatoes", skill = 5 })) end)
    plantAt(tile).hasVegetable = true
    act(label .. "harvesting", tile, function() order.harvest(ann, at(tile)) end)
    act(label .. "clearing the harvested square", tile, function() order.removePlant(ann, at(tile)) end)
    return tile
end
local tile = workOnRoof("on")
check("with the setting on, digging is possible on the cleared square", countDiggable(tile, tile) == 1)
act("on the roof, with the setting on: a new furrow in that place", tile, function() order.plow(ann, at(tile)) end)
act("on the roof, with the setting on: sowing there", tile, function() order.seed(ann, at(tile, { typeOfSeed = "Carrots", skill = 5 })) end)
local plantCount = farm:getLuaObjectCount()
tile = workOnRoof("off")
check("with the setting off, digging isn't possible there", countDiggable(tile, tile) == 0)
steps(6)
check("and all the other plants stay where they are", farm:getLuaObjectCount() == plantCount - 1, farm:getLuaObjectCount() .. " of " .. plantCount - 1)
sandbox.PlaceDirtAboveground = true
check("on again: digging is possible again", countDiggable(tile, tile) == 1)
act("on again: a new furrow in that place", tile, function() order.plow(ann, at(tile)) end)
check("and the other plants stay right meanwhile", wrong == 0, wrong)

-- ---------------------------------------------------------------- players who arrive. Their games miss what changes while the land is loading.
local function loadLand(player)
    player.copy = copyOf(ann.copy)
end
local function arrive(label, player)
    local missed = countUnknown(player)
    player.sees = true
    local count = steps(1)
    check(label .. " knows all plants after the next step", missed > 50 and countUnknown(player) == 0, missed .. " missed, " .. countUnknown(player) .. " still wrong")
    check("and no plant is sent more than once in a step for that", math.max(count, steps(1), steps(1)) <= PLANTS, count)
end
-- The server hears of a player who joins only when the land has loaded.
local cleo = addPlayer("Cleo", false, 2, 3)
table.remove(players)
loadLand(cleo)
rain = 0.4 steps(2) rain = 0
players[#players + 1] = cleo
arrive("a player who joins", cleo)
local quiet = steps(12)
-- Somebody who comes back can be there before the land is.
cleo.sees, cleo.x = false, 900
steps(1)
loadLand(cleo)
cleo.x = 30
rain = 0.4 steps(1) rain = 0
arrive("a player who comes back from far away, to land that takes a whole step to load,", cleo)
check("after that, there are as few messages as before", steps(12) <= quiet * 1.1)

-- Something is missed in another way, by a player who has been here all along.
cleo.sees = false
rain = 0.4 steps(2) rain = 0
local missed = countUnknown(cleo)
cleo.sees = true
steps(12)
check("whatever else a game misses, it knows all plants after 12 steps at the latest", missed > 50 and countUnknown(cleo) == 0,
    missed .. " missed, " .. countUnknown(cleo) .. " still wrong")

-- ---------------------------------------------------------------- everybody sleeps, and the server throws away what it should send about objects
serverOptions.SleepAllowed = true
for i = 1, #players do players[i].asleep = true end
serverRound() serverRound()
lost = 0
rain = 0.2
for i = 1, 30 do serverRound(true, i % 2 == 0) for _ = 1, 5 do serverRound() end end
rain = 0
local staleThen, lostThen = countUnknown(ann), lost
ben.asleep = false
for _ = 1, ROUNDS + 1 do serverRound() end
checkBug("after a night's sleep, the players see old plants", countUnknown(ann) > 50, countUnknown(ann))
if IS_FIXED then
    check("while everybody sleeps, nothing is sent that would be thrown away", lostThen == 0 and lost == 0 and staleThen > 50, lost .. " " .. staleThen)
    -- falling asleep while the last step is still on its way
    rain = 0.4 serverRound(true) rain = 0
    for _ = 1, 10 do serverRound() end
    ben.asleep = true
    for _ = 1, 20 do serverRound() end
    ben.asleep = false
    for _ = 1, ROUNDS + 1 do serverRound() end
    check("the same if everybody falls asleep while plants still wait for their turn", countUnknown(ann) == 0 and lost <= 3, countUnknown(ann) .. " " .. lost)
else
    rain = 0.4 serverRound(true) rain = 0
end
for i = 1, #players do players[i].asleep = false end
serverOptions.SleepAllowed = false
steps(1)

-- ---------------------------------------------------------------- plants that go away or change places while they wait
-- Dry plants change in the rain, so they have to wait. Number 45 is one of them, and it stays.
for i = 40, 45 do plantAt(i).waterLvl = 20 end
local staying = plantAt(45):getIsoObject()
local sentBefore, errorsBefore = staying.messages, #errors
rain = 0.4 serverRound(true) rain = 0
if IS_FIXED then check("dry plants wait to be sent after the rain", staying.messages == sentBefore, staying.messages - sentBefore) end
for i = 40, 44 do order.removePlant(ann, at(i)) end
for i = 40, 42 do grow(i, "Carrots") end
for _ = 1, ROUNDS do serverRound() end
check("plants that are dug up or replaced while they wait: everything right", countUnknown(ann) == 0 and plantAt(43) == nil and plantAt(41).typeOfSeed == "Carrots", countUnknown(ann))
check("and no error, and the plant after them went out", #errors == errorsBefore and staying.messages > sentBefore, errors[errorsBefore + 1])
steps(3)
check("and in the steps after that", wrong == 0, wrong)

-- ---------------------------------------------------------------- land that is not loaded for a while, with everything above and below it
local gone = {}
for i = 1, #squares do if squares[i].y < 3 then gone[#gone + 1] = squares[i] end end
for i = 1, #gone do gone[i].isLoaded = false end
rain = 0.3 steps(3) rain = 0
steps(3)
local wrongMeanwhile = wrong
for i = 1, #gone do
    gone[i].isLoaded = true
    if gone[i].objects[1] then farm:loadIsoObject(gone[i].objects[1]) end
end
check("land that comes back after six steps: every plant right at once, and the others were right meanwhile", wrongMeanwhile == 0 and countUnknown(ann) == 0,
    wrongMeanwhile .. " " .. countUnknown(ann))
steps(3)
check("and in the steps after that as well", wrong == 0, wrong)

-- ---------------------------------------------------------------- what other mods keep on the same squares
local first, second = plantAt(60):getIsoObject(), plantAt(61):getIsoObject()
first:getModData().otherMod = 1
second:getModData().otherMod = { level = 1 }
steps(1)
first:getModData().otherMod = 2
second:getModData().otherMod.level = 2
steps(1)
first:getModData().otherMod = nil
second:getModData().otherMod.level = 3
steps(1)
check("values that another mod keeps with a plant arrive as before, also in tables", wrong == 0, wrong)
second:getModData().otherMod = nil

-- ---------------------------------------------------------------- another mod's error in the middle of a step
local getSpriteName, calls, before = farming_vegetableconf.getSpriteName, 0, #errors
farming_vegetableconf.getSpriteName = function(plant)
    calls = calls + 1
    if calls == 20 then error("another mod's error") end
    return getSpriteName(plant)
end
serverRound(true)
farming_vegetableconf.getSpriteName = getSpriteName
check("an error of another mod ends a step early", #errors == before + 1, #errors)
serverRound()
order.water(ann, at(70, { uses = 1 }))
check("after it, what players do still arrives at once", isKnown(ann, 70))
table.remove(errors)
steps(2)
check("and the next steps are right", wrong == 0, wrong)

-- ---------------------------------------------------------------- plants that grow fast, get ripe and rot. Some are sick, and every third one gets no water.
sandbox.FarmingSpeedNew = 200
for i = 1, #squares do
    local plant = plantAt(i)
    if plant and plant.state == "seeded" then
        plant.nextGrowing = farm.hoursElapsed + 1 + i % 3
        if i % 10 == 0 then plant.mildewLvl = 70 end
    end
end
local mostRipe, states = 0, {}
wrong = 0
for n = 1, 96 do
    for i = 1, #squares do
        local plant = plantAt(i)
        if plant and plant.state == "seeded" and i % 3 > 0 and (n + i) % 6 == 0 then plant.waterLvl = math.max(plant.waterLvl, 85) end
    end
    step()
    local ripeCount = 0
    for i = 1, #squares do
        local plant = plantAt(i)
        if plant then
            states[plant.state] = true
            if plant.hasVegetable then ripeCount = ripeCount + 1 end
        end
    end
    mostRipe = math.max(mostRipe, ripeCount)
end
check("plants that grow, get ripe, get sick, die and rot within 96 steps: both players know every plant after each step",
    wrong == 0 and mostRipe > 20 and states.rotten and states.dead,
    wrong .. " wrong, " .. mostRipe .. " ripe at once, rotten: " .. tostring(states.rotten) .. ", dead: " .. tostring(states.dead))
check("no errors", #errors == 0, errors[1])

-- ---------------------------------------------------------------- the farm itself, which has to be the same in all runs
local names = {}
for i = 1, #squares do
    local plant = plantAt(i)
    if plant then
        local values = {}
        for key, value in pairs(plant) do
            names[tostring(key)] = true
            if type(value) ~= "table" then values[#values + 1] = tostring(key) .. "=" .. tostring(value) end
        end
        table.sort(values)
        SAME("plant " .. i, table.concat(values, " "))
    end
end
local sortedNames = {}
for name in pairs(names) do sortedNames[#sortedNames + 1] = name end
table.sort(sortedNames)
SAME("the names of a plant's values", table.concat(sortedNames, " "))
