-- Unofficial Project Zomboid Patch: a player sees when the game refuses a sprint.
--
-- When a character is too slow or limps too much, IsoPlayer.updateInternal2() turns each sprint into a run. The moodle "Restricted Movement"
-- should say so, but the game shows it only to a character whose shoes are missing or broken. Wet ground, sand, bags, a heavy load, wounds
-- and heavy breathing slow a character down as well, and then nothing shows. An open umbrella forbids a sprint in another place,
-- IsoGameCharacter.canSprint(), where the game never shows the moodle. This file shows it in all these cases. It doesn't make anybody faster.

local Switches = require("UnofficialProjectZomboidPatch/Switches")

---The limits in updateInternal2(). It also refuses a sprint among trees and bushes, but there, a player sees the reason.
local SLOWEST_SPRINT, WORST_LIMP = 0.4, 0.5

---@param player IsoPlayer
---@return boolean
local function wantsToSprint(player)
    if player:isSprintButtonDown() or player:isForceSprint() then return true end

    -- After a double tap on the run key, only this tells it: the game counts how long a sprint lasts, and refuses the sprint only then.
    return player:getBeenSprintingFor() > 0
end

---@param item InventoryItem?
---@return boolean
local function forbidsSprint(item) return item ~= nil and item:isEquippedNoSprint() end

---@param player IsoPlayer a player who runs
---@return boolean
local function isSprintRefused(player)
    if player:canSprint() then
        -- While a character runs, "WalkSpeed" is the speed of the run.
        return player:getVariableFloat("WalkSpeed", 1) < SLOWEST_SPRINT or player:getVariableFloat("WalkInjury", 0) > WORST_LIMP
    end

    -- Exhaustion forbids a sprint, too, but it has a moodle of its own.
    return forbidsSprint(player:getPrimaryHandItem()) or forbidsSprint(player:getSecondaryHandItem())
end

---The game calls this before it reads the keys and moves the character, so everything is as the last frame has left it.
---@param player IsoPlayer
local function showRefusedSprint(player)
    -- A refused sprint is a run. isRunning() isn't enough to tell, because in a vehicle, it can still have its value from before.
    if player:getCurrentActionContextStateName() ~= "run" or not wantsToSprint(player) then return end
    if not isSprintRefused(player) or not Switches.isOn("CantSprintMoodle") then return end

    player:setMoodleCantSprint(true)
end

Events.OnPlayerUpdate.Add(showRefusedSprint)
