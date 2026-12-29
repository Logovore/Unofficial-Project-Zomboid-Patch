-- Test tool only, never part of the mod.
-- A server and the game of a player who has joined it. Both run the game's own farming code, farm jobs and queue.
-- They have their own land, and the player's game only knows what receiveResults() has brought from the server.

load(TOOLS .. "/farm.lua")
SIDE = "server"
loadFarming()
SIDE = "client"
for _, name in pairs({ "TimedActions/ISTimedActionQueue", "Farming/CPlantGlobalObject", "Farming/CFarmingSystem", "Farming/ISUI/ISFarmingMenu",
        "Farming/TimedActions/ISPlowAction", "Farming/TimedActions/ISSeedActionNew", "Farming/TimedActions/ISWaterPlantAction",
        "Farming/TimedActions/ISFertilizeAction", "Farming/TimedActions/ISCurePlantAction", "Farming/TimedActions/ISHarvestPlantAction",
        "Farming/TimedActions/ISShovelAction" }) do
    require(name)
end
loadFix()
local farm = startFarming()
fire("OnCGlobalObjectSystemInit")

-- ---------------------------------------------------------------- the land of the player's game
local squares, playerLand = {}, {}
local serverCell = getCell()
local playerCell = { getGridSquare = function(_, x, y, z) return playerLand[x .. "," .. y .. "," .. z] end }
function getCell() return isClient() and playerCell or serverCell end

---Brings the player's game up to date, as the server's messages do.
function receiveResults()
    for i = 1, #squares do
        local object, playerSquare = squares[i].objects[1], playerLand[nameOf(squares[i])]
        if object and not playerSquare.objects[1] then
            playerSquare.objects[1] = IsoObject.new(playerSquare)
            CFarmingSystem.instance:newLuaObjectAt(playerSquare.x, playerSquare.y, playerSquare.z)
        elseif not object and playerSquare.objects[1] then
            playerSquare.objects[1] = nil
            CFarmingSystem.instance:removeLuaObjectAt(playerSquare.x, playerSquare.y, playerSquare.z)
        end
        if object then playerSquare.objects[1].data = copyOf(object.data) end
    end
end
-- In single-player, the server's side of the farming code tells the player's side directly.
function farm.system:addGlobalObjectOnClient(object)
    if SIDE == "single-player" then CFarmingSystem.instance:newLuaObjectAt(object.x, object.y, object.z) end
end
function farm.system:removeGlobalObjectOnClient(object)
    if SIDE == "single-player" then CFarmingSystem.instance:removeLuaObjectAt(object.x, object.y, object.z) end
end
function CFarmingSystem.instance.system:sendCommand(command, player, args)
    if not isClient() then
        farm:OnClientCommand(command, player, args)
        return
    end
    onServer(function() farm:OnClientCommand(command, player, args) end)
    receiveResults()
end

-- ---------------------------------------------------------------- the player and the items
for _, name in pairs({ "syncPlayerStats", "sendRemoveItemFromContainer", "sendAddItemToContainer", "syncItemFields", "addSound", "addXp" }) do _G[name] = function() end end
BuildingHelper = { getShovelAnim = function() end }
DigType, CharacterStat, ComponentType, ItemTag, ItemKey = { TROWEL = { toString = function() return "trowel" end } }, {}, {}, {}, { Food = {} }
JoypadState = { players = {} }
function instanceItem() return {} end
function getSoundManager() return { PlayWorldSound = function() return { isPlaying = function() return false end } end } end

local character = newCharacter()
---What the player has harvested, and how often.
local vegetables, harvests = 0, 0
local items = {}
local inventory = {
    contains = function(_, item) return item ~= nil and items[item.id] == item end,
    containsID = function(_, id) return items[id] ~= nil end,
    getItemById = function(_, id) return items[id] end,
    Remove = function(_, item) items[item.id] = nil end,
    Find = function() return nil end,
    AddItem = function() end,
    AddItems = function(_, _, count) vegetables, harvests = vegetables + count, harvests + 1 return {} end,
}
function character:getInventory() return inventory end
function character:getStats() return { remove = function() end } end
for _, name in pairs({ "getX", "getY", "getZ" }) do character[name] = function() return 0 end end
for _, name in pairs({ "getPrimaryHandItem", "getSecondaryHandItem" }) do character[name] = function() return nil end end

local lastId = 0
---@param uses integer? how often the item can be used. After that, it is gone.
local function newItem(uses)
    lastId = lastId + 1
    local item = { id = lastId, uses = uses or 1000 }
    function item:getID() return self.id end
    function item:getContainer() return { setDrawDirty = function() end } end
    function item:hasTag() return false end
    function item:hasComponent() return false end
    function item:IsDrainable() return true end
    function item:isWaterSource() return true end
    function item:getCurrentUses() return self.uses end
    function item:getCurrentUsesFloat() return self.uses / 1000 end
    function item:UseAndSync()
        self.uses = self.uses - 1
        if self.uses == 0 then items[self.id] = nil end
    end
    for _, name in pairs({ "getDigType", "getStaticModel", "getPourType", "getType", "setJobDelta", "setJobType" }) do item[name] = function() end end
    items[lastId] = item
    return item
end

-- ---------------------------------------------------------------- the jobs
local function plantAt(square) return farm:getLuaObjectOnSquare(square) end
local function playersPlantAt(square) return CFarmingSystem.instance:getLuaObjectOnSquare(square) end

---Three new squares next to each other.
---@param prepare fun(square: table)? what the server does with each
local function newSquares(prepare)
    local three = {}
    for i = 1, 3 do
        local square = newSquare(#squares, 0, 0, true)
        squares[#squares + 1], three[i] = square, square
        square.AddWorldInventoryItem = function() end
        playerLand[nameOf(square)] = SIDE == "single-player" and square or makeSquare(square.x, square.y, square.z, true)
        if prepare and isClient() then onServer(function() prepare(square) end) elseif prepare then prepare(square) end
    end
    if isClient() then receiveResults() end
    return three
end
local function sow(square) growCrop(farm, square, "Cabbages").waterLvl = 45 end
local function ripen(square)
    sow(square)
    local plant = plantAt(square)
    plant.nbOfGrow, plant.hasVegetable = 5, true
    plant:saveData()
end
local function getSick(square)
    sow(square)
    plantAt(square).aphidLvl = 10
    plantAt(square):saveData()
end

---Queues a job for each of three squares, and works until the queue is empty.
---@param isDone fun(plant: table?, square: table): any
---@return integer count of the squares where the job is done
local function countDone(three, newJob, isDone)
    for i = 1, 3 do ISTimedActionQueue.add(newJob(three[i])) end
    workUntilDone(character)
    local count = 0
    for i = 1, 3 do if isDone(plantAt(three[i]), three[i]) then count = count + 1 end end
    return count
end

local shovel = newItem()
local function digJob(square) return ISPlowAction:new(character, square, shovel) end
local function isFurrow(plant) return plant and plant.state == "plow" end
local jobs = {
    { name = "digging furrows", newJob = digJob, isDone = isFurrow },
    { name = "sowing", prepare = function(square) farm:plow(square) end, isDone = function(plant) return plant and plant.typeOfSeed == "Carrots" end,
        newJob = function(square) return ISSeedActionNew:new(character, newItem(), "Carrots", playersPlantAt(square)) end },
    { name = "watering until the soil is wet", prepare = sow, isDone = function(plant) return plant.waterLvl == 100 end,
        newJob = function(square) return ISWaterPlantAction:new(character, newItem(), 6, square, 56) end },
    { name = "curing with a spray that is empty then", prepare = getSick, isDone = function(plant) return plant.aphidLvl == 0 end,
        newJob = function(square) return ISCurePlantAction:new(character, newItem(1), 1, playersPlantAt(square), 100, "Aphids") end },
    { name = "harvesting", prepare = ripen, isDone = function(plant) return plant.state == "harvested" end,
        newJob = function(square) return ISHarvestPlantAction:new(character, playersPlantAt(square), 100) end },
    { name = "digging up plants", prepare = sow, isDone = function(plant) return plant == nil end,
        newJob = function(square) return ISShovelAction:new(character, shovel, playersPlantAt(square), 40) end },
}
local fertilizing = { prepare = sow, isDone = function(plant) return plant.fertilizer == 1 end,
    newJob = function(square) return ISFertilizeAction:new(character, newItem(1), playersPlantAt(square), 100) end }

-- The server's results and its word can come in the same frame, or the word a bit or half a second later.
local delays = { 0, 3, 30 }
for i = 1, #jobs do
    local job, counts = jobs[i], {}
    for j = 1, #delays do
        answerDelay = delays[j]
        counts[j] = countDone(newSquares(job.prepare), job.newJob, job.isDone)
    end
    counts = table.concat(counts, " ")
    checkBug("on a server, the player does only the first of three queued jobs: " .. job.name, counts == "1 1 1", counts)
    if IS_FIXED then check("the player does all three, without an error", counts == "3 3 3" and #errors == 0, counts .. " " .. tostring(errors[1])) end
end
answerDelay = 3
local count = countDone(newSquares(fertilizing.prepare), fertilizing.newJob, fertilizing.isDone)
check("fertilizing doesn't have this bug, and works as before", count == 3, count)

-- ---------------------------------------------------------------- what still has to stop
local three = newSquares()
onServer(function() farm:plow(three[1]) end)
receiveResults()
ISTimedActionQueue.add(digJob(three[1]))
check("a job that makes no sense from the start ends at once, as before", workUntilDone(character) <= 2)

three = newSquares()
answerDelay = 100000
ISTimedActionQueue.add(digJob(three[1]))
ISTimedActionQueue.add(digJob(three[2]))
local frames = workUntilDone(character)
check("if the server's word never comes, the job ends within about a second, and the queue is empty", frames <= 110 + 70 and not isFurrow(plantAt(three[2])), frames)
answerDelay = 3

---Another player's game or the server changes something shortly before a job is done. That arrives between two frames.
local function interfere(luaAction, change)
    local originalUpdate, updates = luaAction.update, 0
    function luaAction:update()
        originalUpdate(self)
        updates = updates + 1
        if updates == luaAction.maxTime - 5 then
            onServer(change)
            receiveResults()
        end
    end
    ISTimedActionQueue.add(luaAction)
    workUntilDone(character)
end
three = newSquares(ripen)
harvests = 0
interfere(ISHarvestPlantAction:new(character, playersPlantAt(three[1]), 100), function() farm:harvest(plantAt(three[1]), character) end)
check("if another player is faster, a plant is harvested only once", harvests == 1 and plantAt(three[1]).state == "harvested", harvests)

three = newSquares(function(square) farm:plow(square) end)
local seeds = newItem()
interfere(ISSeedActionNew:new(character, seeds, "Carrots", playersPlantAt(three[1])), function() items[seeds.id] = nil end)
check("if the seeds are gone, nothing is sown", isFurrow(plantAt(three[1])), plantAt(three[1]).state)

three = newSquares(sow)
interfere(ISShovelAction:new(character, shovel, playersPlantAt(three[1]), 40), function() farm:removePlant(plantAt(three[1])) end)
check("if another player has dug up the plant, nothing goes wrong", plantAt(three[1]) == nil and #errors == 0, errors[1])

-- ---------------------------------------------------------------- without a server
SIDE = "single-player"
squares = {}
farm.system.objects, CFarmingSystem.instance.system.objects = {}, {}
for i = 1, #jobs do
    count = countDone(newSquares(jobs[i].prepare), jobs[i].newJob, jobs[i].isDone)
    check("in single-player, the player does all three: " .. jobs[i].name, count == 3, count)
end
count = countDone(newSquares(fertilizing.prepare), fertilizing.newJob, fertilizing.isDone)
check("in single-player, the player does all three: fertilizing", count == 3, count)
check("no errors", #errors == 0, errors[1])
