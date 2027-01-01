-- Unofficial Project Zomboid Patch: players on a server see every zombie that is there.
--
-- A server gives each zombie to the game of one player, which moves the zombie and reports on it. The server uses the object of a dead zombie
-- again for the next one that comes into the world. Often it hasn't cleared the player of the dead zombie (NetworkZombieManager.moveZombie).
-- When the server then gives the new zombie to the same player, it takes that for done already, and this player's game never hears of it.
-- So the zombie stands still where nobody can see it, until the server gives it to somebody else. Then it appears out of nowhere.
--
-- This file clears the old player of each new zombie. A moment later, the server gives the zombie to a player as usual.

if not isServer() then return end

local Switches = require("UnofficialProjectZomboidPatch/Switches")

---@param zombie IsoZombie
local function clearOldPlayer(zombie)
    if not zombie:getOwner() and not zombie:getOwnerPlayer() then return end
    if not Switches.isOn("InvisibleZombies") then return end

    ---@diagnostic disable-next-line: param-type-mismatch
    zombie:setOwner(nil)
    ---@diagnostic disable-next-line: param-type-mismatch
    zombie:setOwnerPlayer(nil)
end

Events.OnZombieCreate.Add(clearOldPlayer)
