-- Unofficial Project Zomboid Patch: on a server, an animal's corpse that has rotted away also goes from the players' screens.
--
-- The server takes such a corpse off the map, but it doesn't tell the players' games (IsoDeadBody.updateAnimalRotting()). They show it until
-- the land loads again, and nobody can do anything with it. This file looks for corpses that are too old to be on the server.

local Switches = require("UnofficialProjectZomboidPatch/Switches")

---In squares.
local CHUNK_SIZE = 8

---An animal's corpse rots in steps, and each of them takes a quarter of the setting "Time Before Corpse Removal". The server takes the
---corpse away after five steps, or sooner when somebody has butchered it.
local LONGEST_TIME = 5 / 4

---In hours. The clock in a player's game can be a little ahead of the server's.
local MARGIN = 0.25

---Loaded land that still has to be searched, one chunk in each frame.
---@type IsoChunk[]
local chunks = {}

local function startSearch()
    -- With 0 or less, corpses stay forever.
    if not isClient() or SandboxVars.HoursForCorpseRemoval <= 0 or not Switches.isOn("RottedAnimals") then return end

    chunks = {}
    for playerIndex = 0, getNumActivePlayers() - 1 do
        -- There is no player here while somebody is still joining on a split screen.
        local map = getSpecificPlayer(playerIndex) and getCell():getChunkMap(playerIndex)
        if map then
            local width, left, top = map:getWidthInTiles() / CHUNK_SIZE, map:getWorldXMin(), map:getWorldYMin()
            for x = left, left + width - 1 do
                for y = top, top + width - 1 do chunks[#chunks + 1] = getCell():getChunk(x, y) end
            end
        end
    end
end

---@param square IsoGridSquare
---@param firstDeathTime number whatever has died before that is no longer on the server, in hours since the world began
local function removeOldCorpses(square, firstDeathTime)
    local bodies = square:getStaticMovingObjects()
    for i = bodies:size() - 1, 0, -1 do
        local body = bodies:get(i)
        if instanceof(body, "IsoDeadBody") then
            ---@cast body IsoDeadBody
            -- true: the game doesn't ask the server to remove it, too.
            if body:isAnimal() and body:getDeathTime() < firstDeathTime then square:removeCorpse(body, true) end
        end
    end
end

local function searchNextChunk()
    local chunk = table.remove(chunks)
    if not chunk then return end

    local firstDeathTime = getGameTime():getWorldAgeHours() - SandboxVars.HoursForCorpseRemoval * LONGEST_TIME - MARGIN
    for z = chunk:getMinLevel(), chunk:getMaxLevel() do
        for x = 0, CHUNK_SIZE - 1 do
            for y = 0, CHUNK_SIZE - 1 do
                local square = chunk:getGridSquare(x, y, z)
                if square then removeOldCorpses(square, firstDeathTime) end
            end
        end
    end
end

Events.EveryTenMinutes.Add(startSearch)
Events.OnTick.Add(searchNextChunk)
