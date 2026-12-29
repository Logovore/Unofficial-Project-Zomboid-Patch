-- Unofficial Project Zomboid Patch: the server sends a farm plant to the clients only when the plant has changed.
--
-- Every ten minutes of game time, SFarmingSystem:EveryTenMinutes() updates all plants. For each one, it calls
-- SPlantGlobalObject:saveData(), which sends the whole plant to every client nearby, even if nothing has changed. This file wraps both
-- functions. It compares each plant with what the server sent last, and puts only the changed ones in a queue. onTick() sends them, a few
-- per tick. What a player does to a plant still goes out at once.

-- Singleplayer and clients send no plants.
if not isServer() then return end

require("Farming/SFarmingSystem")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

---After this many updates, a plant goes out again even if it hasn't changed. Otherwise, a client that missed it would never get it.
local RESEND_INTERVAL = 12

---A client can't use a plant's data while it is still loading the chunk. So when a player has just arrived, all plants nearby go out with
---the next two updates. A player arrives by joining the server, or by getting this many squares away from the last arrival.
local ARRIVAL_DISTANCE = 40
---In squares. The server sends an object's modData to players who are up to 88 squares away.
local ARRIVAL_RADIUS = 90

---The changed plants of one update go out over this many ticks. A server has ten ticks per second.
local SENDING_TICKS = 50

---What the server sent last for a plant.
---@class UnofficialProjectZomboidPatch.SentPlant
---@field modData table<any, any>
---@field entryCount integer the number of entries in modData
---@field updateNumber integer the update that the plant went out with

---@class UnofficialProjectZomboidPatch.Arrival
---@field x number
---@field y number
---@field updateNumber integer the first update after the arrival

---Each update looks at the switch once, for all plants.
local isOn = false
---Counts the updates while the fix is on.
local updateNumber = 0
local isUpdating = false

---@type table<SPlantGlobalObject, UnofficialProjectZomboidPatch.SentPlant?>
local sentPlants = {}
---During an update, the plants from the previous one. Each plant that still exists moves to sentPlants, and the rest is forgotten.
---@type table<SPlantGlobalObject, UnofficialProjectZomboidPatch.SentPlant?>
local previousSentPlants = {}

---The plants that wait to be sent, from queueStart to queueEnd.
---@type table<integer, SPlantGlobalObject?>
local queue = {}
local queueStart, queueEnd = 1, 0
---@type table<SPlantGlobalObject, boolean?>
local isQueued = {}
local plantsPerTick = 1
---For how many ticks in a row at least one player has been awake.
local ticksAwake = 0

---@type table<IsoPlayer, UnofficialProjectZomboidPatch.Arrival?>
local lastArrivals = {}
---The arrivals that matter for the current update.
---@type UnofficialProjectZomboidPatch.Arrival[]
local recentArrivals = {}

local originalSaveData = SPlantGlobalObject.saveData
local originalEveryTenMinutes = SFarmingSystem.EveryTenMinutes

---While all players are asleep, the server fast-forwards, and GameServer.sendObjectModData() sends nothing.
---@return boolean
local function isEverybodyAsleep()
    if not getServerOptions():getBoolean("SleepAllowed") then return false end
    local players, isAnybodyAsleep = getOnlinePlayers(), false
    for i = 0, players:size() - 1 do
        local player = players:get(i)
        if player:isAlive() then
            if not player:isAsleep() then return false end
            isAnybodyAsleep = true
        end
    end
    return isAnybodyAsleep
end

local function findRecentArrivals()
    local players, previousArrivals = getOnlinePlayers(), lastArrivals
    lastArrivals, recentArrivals = {}, {}
    for i = 0, players:size() - 1 do
        local player = players:get(i)
        local x, y, arrival = player:getX(), player:getY(), previousArrivals[player]
        if not arrival or math.abs(arrival.x - x) >= ARRIVAL_DISTANCE or math.abs(arrival.y - y) >= ARRIVAL_DISTANCE then
            arrival = { x = x, y = y, updateNumber = updateNumber }
        end
        lastArrivals[player] = arrival
        if updateNumber - arrival.updateNumber < 2 then recentArrivals[#recentArrivals + 1] = arrival end
    end
end

---@param plant SPlantGlobalObject
---@return boolean
local function isNearRecentArrival(plant)
    for i = 1, #recentArrivals do
        local arrival = recentArrivals[i]
        if math.abs(arrival.x - plant.x) <= ARRIVAL_RADIUS and math.abs(arrival.y - plant.y) <= ARRIVAL_RADIUS then return true end
    end
    return false
end

---Sends a plant, and remembers what went out. That is the whole modData of its object, including the data of other mods.
---@param plant SPlantGlobalObject
---@param object IsoObject
---@param sentWith integer the number of the update that the plant goes out with
local function sendPlant(plant, object, sentWith)
    originalSaveData(plant)
    ---@type table<any, any>
    local modData, entryCount = {}, 0
    for key, value in pairs(object:getModData()) do
        modData[key] = value
        entryCount = entryCount + 1
    end
    sentPlants[plant] = { modData = modData, entryCount = entryCount, updateNumber = sentWith }
end

---@param plant SPlantGlobalObject
---@param object IsoObject
---@return boolean
local function needsSending(plant, object)
    local sentPlant = sentPlants[plant]
    if not sentPlant or updateNumber - sentPlant.updateNumber >= RESEND_INTERVAL then return true end
    local entryCount = 0
    for key, value in pairs(object:getModData()) do
        -- Another mod can keep a table there. It stays the same table when its content changes, so it always counts as changed.
        if sentPlant.modData[key] ~= value or type(value) == "table" then return true end
        entryCount = entryCount + 1
    end
    return entryCount ~= sentPlant.entryCount
end

---The game calls this for every plant during an update, and also whenever a player does something to a plant.
function SPlantGlobalObject:saveData()
    local object = isOn and self:getIsoObject()
    if not object then
        originalSaveData(self)
        return
    end

    -- What a player does goes out at once. The number makes it old enough to go out again with the next update, in case a client missed it.
    if not isUpdating and not isEverybodyAsleep() then
        sendPlant(self, object, updateNumber + 1 - RESEND_INTERVAL)
        return
    end

    -- The object gets the new values now, although they go out later. Clients that load the chunk in the meantime get them with it.
    self:toModData(object:getModData())
    sentPlants[self] = not isNearRecentArrival(self) and (sentPlants[self] or previousSentPlants[self]) or nil
    if isQueued[self] or not needsSending(self, object) then return end
    queueEnd = queueEnd + 1
    queue[queueEnd] = self
    isQueued[self] = true
end

function SFarmingSystem:EveryTenMinutes()
    isOn = Switches.isOn("FarmUpdates")
    if not isOn then
        originalEveryTenMinutes(self)
        return
    end

    updateNumber = updateNumber + 1
    sentPlants, previousSentPlants = {}, sentPlants
    findRecentArrivals()
    isUpdating = true
    originalEveryTenMinutes(self)
    isUpdating = false
    previousSentPlants, recentArrivals = {}, {}
    ticksAwake = 0
end

local function sendNextPlant()
    local plant = queue[queueStart]
    queue[queueStart] = nil
    queueStart = queueStart + 1
    if not plant then return end
    isQueued[plant] = nil
    -- The plant can be gone by now, or another one can be in its place.
    local object = plant:getIsoObject()
    if not object or plant.luaSystem:getLuaObjectAt(plant.x, plant.y, plant.z) ~= plant then return end
    if needsSending(plant, object) then sendPlant(plant, object, updateNumber) end
end

local function onTick()
    isUpdating = false          -- if another mod caused an error, the update has ended without this
    if queueStart > queueEnd then return end

    -- The server decides at the end of a tick whether it fast-forwards the next one. So this waits until a second tick with a player awake.
    ticksAwake = isEverybodyAsleep() and 0 or ticksAwake + 1
    if ticksAwake < 2 then return end
    if ticksAwake == 2 then plantsPerTick = math.ceil((queueEnd - queueStart + 1) / SENDING_TICKS) end

    for _ = 1, math.min(plantsPerTick, queueEnd - queueStart + 1) do
        sendNextPlant()
    end
end

Events.OnTick.Add(onTick)
