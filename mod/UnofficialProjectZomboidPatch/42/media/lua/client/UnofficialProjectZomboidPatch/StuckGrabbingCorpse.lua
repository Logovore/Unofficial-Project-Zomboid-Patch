-- Unofficial Project Zomboid Patch: a character who loses a corpse while taking it out of a container isn't stuck.
--
-- For "Grab Corpse From", the game brings the character into the action state grabCorpseFromContainer. The only way out of it is to hold the
-- corpse. On a server, the corpse can slip away in that moment. Then the game stops everything that the character starts, until the player
-- leaves the server. The state for a corpse on the ground, pickUpBody, has a way back to idle. A mod can't add one, because the game reads these
-- states only from its own folder. So this file brings the character back to idle.

local Switches = require("UnofficialProjectZomboidPatch/Switches")

---The game writes the names of action states in lower case.
local GRAB_STATE = "grabcorpsefromcontainer"
---How long the game itself may take to change this, in milliseconds
local LONGEST_WAIT = 1000

---Since when a player has been in the state without a corpse, by the player's number
---@type table<integer, integer>
local stuckSince = {}

---@param player IsoPlayer
local function freeStuckPlayer(player)
    local playerNum = player:getIndex()
    if player:getCurrentActionContextStateName() ~= GRAB_STATE or player:isGrappling() then
        stuckSince[playerNum] = nil
        return
    end

    stuckSince[playerNum] = stuckSince[playerNum] or getTimestampMs()
    if getTimestampMs() - stuckSince[playerNum] < LONGEST_WAIT or not Switches.isOn("StuckGrabbingCorpse") then return end

    stuckSince[playerNum] = nil
    player:setDefaultState()
end

Events.OnPlayerUpdate.Add(freeStuckPlayer)
