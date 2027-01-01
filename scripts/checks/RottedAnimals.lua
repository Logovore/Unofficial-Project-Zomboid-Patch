-- Test tool only, never part of the mod.
-- Animals' corpses on a server with two players. When the server takes one away follows IsoDeadBody.updateAnimalRotting() in the game's Java
-- code, and the land around a player follows IsoChunkMap.

SIDE = "client"
local CHUNK_SIZE = 8
---The land around a player, in chunks
local WIDTH = 5
---In hours, as in the setting "Time Before Corpse Removal"
local REMOVAL = 16

local worldAge = 1000
function getGameTime() return { getWorldAgeHours = function() return worldAge end } end
SandboxVars.HoursForCorpseRemoval = REMOVAL

---@type table<string, table> the land that is loaded in the player's game, by its place
local loadedChunks = {}
local searchedInFrame, messages = 0, 0

local function newSquare()
    local bodies = {}
    local square = { bodies = bodies }
    function square:getStaticMovingObjects() return javaList(bodies) end
    function square:removeCorpse(body, isFromServer)
        if not isFromServer then messages = messages + 1 end
        for i = 1, #bodies do if bodies[i] == body then table.remove(bodies, i) return end end
        error("this corpse isn't here")
    end
    return square
end

---@param x integer in chunks
---@param y integer in chunks
---@param minLevel integer
---@param maxLevel integer
local function loadChunk(x, y, minLevel, maxLevel)
    local chunk, squares = {}, {}
    function chunk:getMinLevel()
        searchedInFrame = searchedInFrame + 1
        return minLevel
    end
    function chunk:getMaxLevel() return maxLevel end
    function chunk:getGridSquare(squareX, squareY, z)
        if squareX < 0 or squareX >= CHUNK_SIZE or squareY < 0 or squareY >= CHUNK_SIZE or z < minLevel or z > maxLevel then error("outside") end
        return squares[squareX .. " " .. squareY .. " " .. z]
    end
    function chunk:addSquare(squareX, squareY, z)
        local square = newSquare()
        squares[squareX .. " " .. squareY .. " " .. z] = square
        return square
    end
    loadedChunks[x .. " " .. y] = chunk
    return chunk
end

---@type table<integer, integer> where the players on this computer are, in chunks
local centers = { [0] = 100 }
local hasCharacter = { [0] = true }
function getNumActivePlayers() return centers[1] and 2 or 1 end
function getSpecificPlayer(playerIndex) return hasCharacter[playerIndex] and {} or nil end
function getCell()
    return {
        getChunkMap = function(_, playerIndex)
            local first = centers[playerIndex] - (WIDTH - 1) / 2
            return {
                getWidthInTiles = function() return WIDTH * CHUNK_SIZE end,
                getWorldXMin = function() return first end, getWorldYMin = function() return first end,
            }
        end,
        getChunk = function(_, x, y) return loadedChunks[x .. " " .. y] end,
    }
end

---@param square table
---@param age number in hours
---@param isAnimal boolean
local function addCorpse(square, age, isAnimal)
    local body = { javaType = "IsoDeadBody" }
    local deathTime = worldAge - age
    function body:getDeathTime() return deathTime end
    function body:isAnimal() return isAnimal end
    square.bodies[#square.bodies + 1] = body
    return body
end

local function isThere(square, body)
    for i = 1, #square.bodies do if square.bodies[i] == body then return true end end
    return false
end

loadFix()

---Ten minutes pass in the game, and then enough frames.
---@return integer most the most chunks that were searched in one frame
local function wait()
    local most = 0
    fire("EveryTenMinutes")
    for _ = 1, 2 * WIDTH * WIDTH + 5 do
        searchedInFrame = 0
        fire("OnTick")
        most = math.max(most, searchedInFrame)
    end
    if errors[1] then error(errors[1]) end
    return most
end

-- The server takes an animal's corpse away when a fifth quarter of the time is over.
local pasture = loadChunk(100, 100, 0, 0):addSquare(7, 0, 0)
local cellar = loadChunk(98, 102, -2, 1):addSquare(0, 7, -2)
local roof = loadChunk(102, 98, 0, 3):addSquare(3, 3, 3)
local cow, calf, zombie = addCorpse(pasture, 21, true), addCorpse(pasture, 19.9, true), addCorpse(pasture, 500, false)
local pig, rat, chicken = addCorpse(pasture, 300, true), addCorpse(cellar, 22, true), addCorpse(roof, 400, true)
pasture.bodies[#pasture.bodies + 1] = { javaType = "IsoMannequin" }

local most = wait()
checkBug("a cow that has rotted away stays on the screen", isThere(pasture, cow))
checkBug("so does another one on the same square", isThere(pasture, pig))
checkBug("and a rat in a cellar", isThere(cellar, rat))
checkBug("and a chicken on a roof, in the last corner of the land", isThere(roof, chicken))
check("a calf that the server still has stays", isThere(pasture, calf))
check("a zombie stays. The server tells the players' games about these", isThere(pasture, zombie))
check("so does everything else", #pasture.bodies >= 3, #pasture.bodies)
check("the server isn't asked to do anything", messages == 0, messages)
check("the game searches one piece of land in a frame at most", most <= 1, most)

worldAge = worldAge + 0.2
wait()
check("the calf stays until the server has surely taken it away", isThere(pasture, calf))
worldAge = worldAge + 0.2
wait()
checkBug("then the calf has to go, too", isThere(pasture, calf))

-- With 0 or -1, corpses stay forever.
for _, hours in pairs({ 0, -1 }) do
    SandboxVars.HoursForCorpseRemoval = hours
    local sheep = addCorpse(pasture, 900, true)
    wait()
    check("with the setting at " .. hours .. ", corpses stay", isThere(pasture, sheep))
end
SandboxVars.HoursForCorpseRemoval = REMOVAL

SIDE = "single-player"
local goat = addCorpse(pasture, 100, true)
wait()
check("alone, the game does it by itself", isThere(pasture, goat))
SIDE = "client"

-- A second player on the same computer, first while joining.
local farAway = loadChunk(200, 200, 0, 0):addSquare(4, 4, 0)
local turkey = addCorpse(farAway, 100, true)
centers[1] = 200
wait()
check("a second player who is still joining is no error, and that land waits", isThere(farAway, turkey))
hasCharacter[1] = true
wait()
checkBug("a turkey near the second player stays, too", isThere(farAway, turkey))

-- The land can be gone by the time that its turn comes.
fire("EveryTenMinutes")
loadedChunks = {}
for _ = 1, 60 do fire("OnTick") end
check("land that is unloaded meanwhile is no error", not errors[1], errors[1])
