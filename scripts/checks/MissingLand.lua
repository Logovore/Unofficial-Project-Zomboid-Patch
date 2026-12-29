-- Test tool only, never part of the mod.
-- Land that a player's game asks the server for. The grid follows IsoChunkMap and IsoCell in the game's Java code, and the requests follow
-- WorldStreamer.

SIDE = "client"
---The land around a player, in chunks, and a chunk in squares
local WIDTH, CHUNK_SIZE = 19, 8
---The game sends requests only while it waits for no more than 20 answers, and then up to 40.
local FEW_REQUESTS, MOST_REQUESTS = 20, 40
---In milliseconds.
local FRAME = 100

---The chunks that the game has or waits for, by their place
local sharedChunks = {}
local maps, players = {}, {}
local waitingChunks, sentRequests, requestCount = {}, {}, 0

---How long the server needs for an answer, in milliseconds, and how many answers it can send in a frame
local answerTime, answersInFrame = 200, 20
---The game throws away the answers to the requests with these numbers.
local firstLost, lastLost = 0, -1
---The server can't read this chunk any more.
local corruptPlace = "none"

local function getPlace(x, y) return x .. " " .. y end
local function isInWorld(x, y) return x >= 0 and y >= 0 end

---Whether the chunk is still in the grid of a player.
local function isNeeded(chunk)
    for _ in pairs(chunk.refs) do return true end
    return false
end

local function newMap(centerX, centerY)
    local map = { centerX = centerX, centerY = centerY }
    function map:getWidthInTiles() return WIDTH * CHUNK_SIZE end
    function map:getWorldXMin() return self.centerX - (WIDTH - 1) / 2 end
    function map:getWorldYMin() return self.centerY - (WIDTH - 1) / 2 end
    function map:covers(x, y)
        return math.abs(x - self.centerX) <= (WIDTH - 1) / 2 and math.abs(y - self.centerY) <= (WIDTH - 1) / 2
    end
    function map:LoadChunkForLater(x, y, gridX, gridY)
        if x - self:getWorldXMin() ~= gridX or y - self:getWorldYMin() ~= gridY then error("wrong place in the grid") end
        if not isInWorld(x, y) then return nil end

        local chunk = sharedChunks[getPlace(x, y)]
        if not chunk then
            chunk = { x = x, y = y, refs = {}, isLoaded = false }
            sharedChunks[getPlace(x, y)] = chunk
            waitingChunks[#waitingChunks + 1] = chunk
        end
        chunk.refs[self] = true
        return chunk
    end
    return map
end

IsoChunkMap = {}
function IsoChunkMap.removeChunk(chunk)
    if chunk.isLoaded then error("this chunk has its land already") end
    sharedChunks[getPlace(chunk.x, chunk.y)] = nil
    chunk.refs = {}
end

local cell = {}
function getCell() return cell end
function cell:getChunkMap(playerIndex) return maps[playerIndex + 1] end
function cell:getChunk(x, y)
    local chunk = sharedChunks[getPlace(x, y)]
    return chunk and chunk.isLoaded and chunk or nil
end
function cell:getChunkIsCorrupt(x, y)
    if sharedChunks[getPlace(x, y)] then return false end
    for i = 1, #maps do if maps[i]:covers(x, y) then return true end end
    return false
end
function getNumActivePlayers() return #maps end
function getSpecificPlayer(playerIndex) return players[playerIndex + 1] end

---Asks for all land around the players that the game doesn't have or wait for, and forgets what is too far away.
local function updateGrid()
    for place, chunk in pairs(sharedChunks) do
        for i = 1, #maps do if not maps[i]:covers(chunk.x, chunk.y) then chunk.refs[maps[i]] = nil end end
        if not isNeeded(chunk) then sharedChunks[place] = nil end
    end
    for i = 1, #maps do
        local map = maps[i]
        for gridX = 0, WIDTH - 1 do
            for gridY = 0, WIDTH - 1 do map:LoadChunkForLater(map:getWorldXMin() + gridX, map:getWorldYMin() + gridY, gridX, gridY) end
        end
    end
end

local function sendRequests()
    if #sentRequests > FEW_REQUESTS then return end

    while #waitingChunks > 0 and #sentRequests < MOST_REQUESTS do
        local chunk = table.remove(waitingChunks, 1)
        if isNeeded(chunk) then
            requestCount = requestCount + 1
            local isLost = requestCount >= firstLost and requestCount <= lastLost
            sentRequests[#sentRequests + 1] = { chunk = chunk, sentAt = now, isLost = isLost }
        end
    end
end

local function receiveAnswers()
    local answers = 0
    for i = #sentRequests, 1, -1 do
        local request = sentRequests[i]
        local chunk = request.chunk
        if not isNeeded(chunk) then
            table.remove(sentRequests, i)
        elseif not request.isLost and now - request.sentAt >= answerTime and answers < answersInFrame then
            answers = answers + 1
            table.remove(sentRequests, i)
            if getPlace(chunk.x, chunk.y) == corruptPlace then
                IsoChunkMap.removeChunk(chunk)
            else
                chunk.isLoaded = true
                fire("LoadChunk", chunk)
            end
        end
    end
end

---@param seconds integer
local function pass(seconds)
    for _ = 1, seconds * 1000 / FRAME do
        now = now + FRAME
        sendRequests()
        receiveAnswers()
        fire("OnTick")
    end
end

---@return integer missing how much land that the server could send isn't there
local function countMissing()
    local count = 0
    for i = 1, #maps do
        local left, top = maps[i]:getWorldXMin(), maps[i]:getWorldYMin()
        for x = left, left + WIDTH - 1 do
            for y = top, top + WIDTH - 1 do
                if isInWorld(x, y) and getPlace(x, y) ~= corruptPlace and not cell:getChunk(x, y) then count = count + 1 end
            end
        end
    end
    return count
end

---Lets the player walk east, a chunk in two seconds.
---@param chunks integer
local function walk(chunks)
    for _ = 1, chunks do
        maps[1].centerX = maps[1].centerX + 1
        updateGrid()
        pass(2)
    end
end

---@param lostCount integer how many of the next answers get lost
local function loseAnswers(lostCount) firstLost, lastLost = requestCount + 1, requestCount + lostCount end

---Puts one player on new land, with a server that works well.
local function startAt(x, y)
    sharedChunks, waitingChunks, sentRequests = {}, {}, {}
    maps, players = { newMap(x, y) }, { {} }
    answerTime, answersInFrame, firstLost, lastLost, corruptPlace = 200, 20, 0, -1, "none"
    updateGrid()
end

loadFix()

startAt(100, 100)
pass(20)
check("the land loads", countMissing() == 0, countMissing())

loseAnswers(25)
walk(5)
pass(60)
-- In the real game, it's the same number.
checkBug("after 25 lost answers, no land loads any more", countMissing() == 82, countMissing())
walk(3)
checkBug("walking on doesn't help", countMissing() == 82 + 3 * WIDTH, countMissing())

startAt(200, 100)
pass(20)
loseAnswers(1)
walk(1)
pass(60)
checkBug("after one lost answer, a hole stays in the land", countMissing() == 1, countMissing())

startAt(300, 100)
loseAnswers(100000)
pass(200)
loseAnswers(0)
pass(200)
checkBug("the land stays away when the server works again after three minutes", countMissing() == WIDTH * WIDTH, countMissing())

startAt(400, 100)
answerTime = 25000
pass(600)
check("a very slow server gets the time that it needs", countMissing() == 0, countMissing())

---@param label string
---@param seconds integer
local function countRequests(label, seconds)
    local before = requestCount
    pass(seconds)
    check(label .. ": the land is there", countMissing() == 0, countMissing())
    SAME(label .. ": requests", requestCount - before)
end

startAt(500, 100)
countRequests("a good server", 60)
startAt(600, 100)
answersInFrame, answerTime = 1, 8000
countRequests("a slow server", 300)
startAt(3, 5)
countRequests("at the edge of the world", 60)
startAt(700, 100)
corruptPlace = "702 101"
countRequests("around a chunk that the server can't read", 60)

-- Two players on a split screen, close to each other
startAt(800, 100)
maps[2], players[2] = newMap(806, 102), {}
updateGrid()
pass(20)
check("the land loads for two players on a split screen", countMissing() == 0, countMissing())
loseAnswers(25)
maps[2].centerX = maps[2].centerX + 4
walk(4)
pass(60)
checkBug("on a split screen, the land stops loading for both", countMissing() > 25, countMissing())

startAt(900, 100)
pass(20)
local before = requestCount
loseAnswers(100000)
maps[2] = newMap(2000, 2000)
updateGrid()
pass(60)
check("the mod waits for a player who is still joining on a split screen", requestCount - before == MOST_REQUESTS, requestCount - before)

SIDE = "single-player"
startAt(1000, 100)
loseAnswers(100000)
before = requestCount
pass(60)
check("in single player, the mod does nothing", requestCount - before == MOST_REQUESTS, requestCount - before)
check("no errors", #errors == 0, errors[1])
