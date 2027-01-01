-- Test tool only, never part of the mod.
-- A server that gives its zombies to two players. It follows the game's Java code: VirtualZombieManager creates the zombies and uses the objects of
-- dead ones again, and NetworkZombieManager notes which player's game gets each zombie.

SIDE = "server"

---@class CheckedPlayer
---@field name string
---@field connection table
---@field zombies table<table, boolean> the zombies that the server has told this player's game about

---@param name string
---@return CheckedPlayer player
local function newPlayer(name) return { name = name, connection = {}, zombies = {} } end

local ann, ben = newPlayer("Ann"), newPlayer("Ben")
local players = { ann, ben }
local zombies, unusedZombies = {}, {}

---@return table zombie
local function newZombie()
    local zombie = {}
    function zombie:getOwner() return self.owner end
    function zombie:setOwner(connection) self.owner = connection end
    function zombie:getOwnerPlayer() return self.ownerPlayer end
    function zombie:setOwnerPlayer(player) self.ownerPlayer = player end
    return zombie
end

---NetworkZombieManager.moveZombie()
---@param zombie table
---@param player CheckedPlayer?
local function moveZombie(zombie, player)
    if zombie.isDead then
        if zombie.isOnGround then zombie.owner, zombie.ownerPlayer = nil, nil end
        return
    end

    local connection = player and player.connection
    if zombie.owner == connection then return end

    for i = 1, #players do
        if players[i].connection == zombie.owner then players[i].zombies[zombie] = nil end
    end
    if player then player.zombies[zombie] = true end
    zombie.owner, zombie.ownerPlayer = connection, player
end

---@return table zombie
local function createZombie()
    local zombie = table.remove(unusedZombies, 1) or newZombie()
    zombie.isDead, zombie.isOnGround = false, false
    fire("OnZombieCreate", zombie)
    zombies[#zombies + 1] = zombie
    return zombie
end

---@param zombie table
---@param isOnGround boolean whether the player's game has reported in time that the zombie lies on the ground
local function kill(zombie, isOnGround)
    zombie.isDead, zombie.isOnGround = true, isOnGround
    if zombie.owner then moveZombie(zombie, nil) end
    for i = 1, #players do players[i].zombies[zombie] = nil end       -- a dead zombie has no number any more
    for i = #zombies, 1, -1 do
        if zombies[i] == zombie then table.remove(zombies, i) end
    end
    unusedZombies[#unusedZombies + 1] = zombie
end

---Two groups of zombies for the same player, one after the other
---@param count integer
---@param isOnGround boolean
---@param nextPlayer CheckedPlayer? the one who gets the second group
---@return integer known how many of the second group the player's game knows
local function killAndCreate(count, isOnGround, nextPlayer)
    for _ = 1, count do moveZombie(createZombie(), ann) end
    for i = #zombies, 1, -1 do kill(zombies[i], isOnGround) end
    local player, known = nextPlayer or ann, 0
    for _ = 1, count do
        local zombie = createZombie()
        moveZombie(zombie, player)
        if player.zombies[zombie] then known = known + 1 end
    end
    for i = #zombies, 1, -1 do kill(zombies[i], true) end
    return known
end

loadFix()
moveZombie(createZombie(), ann)
SAME("a first zombie is known", ann.zombies[zombies[1]] == true)
kill(zombies[1], true)
SAME("zombies after others that lay on the ground", killAndCreate(5, true))
SAME("zombies that go to another player", killAndCreate(5, false, ben))
local known = killAndCreate(5, false)
checkBug("a player doesn't hear of a new zombie after killing another one", known == 0, known)
if not IS_FIXED then return end

check("the player hears of each new zombie", known == 5, known)
SandboxVars.UnofficialProjectZomboidPatch[FIX] = false
known = killAndCreate(5, false)
check("when the fix is switched off, the game does what it did before", known == 0, known)
SandboxVars.UnofficialProjectZomboidPatch[FIX] = true

-- In single player and in the players' games, the file has nothing to do.
local sides = { "single-player", "client" }
for i = 1, #sides do
    SIDE = sides[i]
    removeHandlers("OnZombieCreate")
    loadFix()
    check("it does nothing in this game: " .. SIDE, countHandlers("OnZombieCreate") == 0)
end
