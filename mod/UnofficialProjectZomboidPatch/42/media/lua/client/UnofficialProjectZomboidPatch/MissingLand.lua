-- Unofficial Project Zomboid Patch: on a server, the game asks again for land that never arrives.
--
-- A player's game asks the server for each chunk of land. WorldStreamer.updateMain() sends the requests first, and only then notes them
-- down. An answer that is there before that is thrown away, and the game waits for it forever. With more than 20 such requests, it sends
-- no new ones, so no land loads any more. It goes on only when the player has gone so far back that the game no longer needs the missing
-- land, or has joined again. This file notices that land is missing and none arrives, drops the missing chunks, and asks for them again.

local Switches = require("UnofficialProjectZomboidPatch/Switches")

---In squares.
local CHUNK_SIZE = 8

---In milliseconds.
local CHECK_INTERVAL = 1000

---How many checks in a row find missing land, and none that has arrived, before the game asks again. A server usually answers within a
---second or two, also when the connection is slow.
local FIRST_PATIENCE = 10

---Land around a player that the game waits for.
---@class UnofficialProjectZomboidPatch.MissingChunk
---@field map IsoChunkMap the land around this player
---@field x integer its place in the world, counted in chunks
---@field y integer

local nextCheck = 0
local checksWithoutNewLand = 0
local patience = FIRST_PATIENCE

---@return UnofficialProjectZomboidPatch.MissingChunk[]
local function findMissingChunks()
    local cell = getCell()
    ---@type UnofficialProjectZomboidPatch.MissingChunk[]
    local missingChunks = {}
    for playerIndex = 0, getNumActivePlayers() - 1 do
        -- There is no player here while somebody is still joining on a split screen.
        local map = getSpecificPlayer(playerIndex) and cell:getChunkMap(playerIndex)
        if map then
            local width, left, top = map:getWidthInTiles() / CHUNK_SIZE, map:getWorldXMin(), map:getWorldYMin()
            for x = left, left + width - 1 do
                for y = top, top + width - 1 do
                    -- The game calls a chunk corrupt when it doesn't wait for it: because the world ends there, or because it has tried in vain
                    -- to load the chunk.
                    if not cell:getChunk(x, y) and not cell:getChunkIsCorrupt(x, y) then
                        missingChunks[#missingChunks + 1] = { map = map, x = x, y = y }
                    end
                end
            end
        end
    end
    return missingChunks
end

---Asks the server for a chunk, unless the game already waits for it.
---@param missingChunk UnofficialProjectZomboidPatch.MissingChunk
---@return IsoChunk chunk the empty chunk that is waiting for its land
local function requestChunk(missingChunk)
    local map, x, y = missingChunk.map, missingChunk.x, missingChunk.y
    return map:LoadChunkForLater(x, y, x - map:getWorldXMin(), y - map:getWorldYMin())
end

---@param missingChunks UnofficialProjectZomboidPatch.MissingChunk[]
local function requestAgain(missingChunks)
    for i = 1, #missingChunks do IsoChunkMap.removeChunk(requestChunk(missingChunks[i])) end
    for i = 1, #missingChunks do requestChunk(missingChunks[i]) end
end

local function checkLand()
    local now = getTimestampMs()
    if now < nextCheck or not isClient() then return end

    nextCheck = now + CHECK_INTERVAL
    local missingChunks = findMissingChunks()
    if #missingChunks == 0 then
        checksWithoutNewLand, patience = 0, FIRST_PATIENCE
        return
    end

    checksWithoutNewLand = checksWithoutNewLand + 1
    if checksWithoutNewLand < patience or not Switches.isOn("MissingLand") then return end

    print("[UnofficialProjectZomboidPatch] No land has come from the server for " .. patience .. " seconds, so the game asks for it again. "
        .. "Missing chunks: " .. #missingChunks .. ". If they stay away, join the server again.")
    requestAgain(missingChunks)
    -- A busy server may need longer. Whoever asks again too soon each time never gets an answer.
    checksWithoutNewLand, patience = 0, patience * 2
end

local function onLandLoaded() checksWithoutNewLand = 0 end

Events.OnTick.Add(checkLand)
Events.LoadChunk.Add(onLandLoaded)
