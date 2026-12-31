-- Test tool only, never part of the mod.
-- A character takes a corpse out of a container, and the corpse slips away. The character and the rules for the action states are the game's own.
-- A second character stands in for the corpse, because a corpse needs a whole world.

load(TOOLS .. "/game_items.lua")
loadFix()
startGameWorld()

---How long a frame takes, in milliseconds
local FRAME = 20
local GRABS, DRAGS = "grabcorpsefromcontainer", "grabcorpsefromcontainer-headend-onback"

local playerFunctions = __classmetatables[IsoPlayer.class].__index
local originalSetDefaultState, timesFreed = playerFunctions.setDefaultState, 0
function playerFunctions.setDefaultState(character)
    timesFreed = timesFreed + 1
    originalSetDefaultState(character)
end

---@return IsoPlayer character one who stands still
local function newPlayer()
    local character = newGameCharacter()
    startActionStates(character, "player")
    return character
end

---@param character IsoPlayer
---@param milliseconds integer
---@return string stateName
local function pass(character, milliseconds)
    for _ = 1, milliseconds / FRAME do
        now = now + FRAME
        fire("OnPlayerUpdate", character)
        updateActionState(character)
    end
    return character:getCurrentActionContextStateName()
end

---The first frame of "Grab Corpse From"
---@param character IsoPlayer
local function grab(character)
    character:AcceptGrapple(newGameCharacter(), "PickUpCorpseItem")
    pass(character, FRAME)
end

---@param character IsoPlayer
local function loseCorpse(character) character:LetGoOfGrappled("GrappledDied") end

local character = newPlayer()
SAME("a character who stands still", pass(character, 5000))
grab(character)
SAME("the character reaches for a corpse", character:getCurrentActionContextStateName())
SAME("and holds it", pass(character, 5000))
loseCorpse(character)
SAME("the character lets go of it", pass(character, 5000))
check("the fix does nothing when all goes well", timesFreed == 0, timesFreed)

grab(character)
check("the character reaches for a corpse again", character:getCurrentActionContextStateName() == GRABS, character:getCurrentActionContextStateName())
loseCorpse(character)
check("the game gets time to change that itself", pass(character, 900) == GRABS, character:getCurrentActionContextStateName())
checkBug("a character without the corpse is stuck", pass(character, 60000) == GRABS, character:getCurrentActionContextStateName())
if IS_FIXED then
    check("the character stands still again", character:getCurrentActionContextStateName() == "idle", character:getCurrentActionContextStateName())
    check("the fix does it once", timesFreed == 1, timesFreed)

    grab(character)
    loseCorpse(character)
    check("it also works the next time, and not too early", pass(character, 900) == GRABS and pass(character, 200) == "idle" and timesFreed == 2, timesFreed)
end

-- The corpse comes back in time.
timesFreed = 0
character = newPlayer()
grab(character)
loseCorpse(character)
pass(character, 500)
character:AcceptGrapple(newGameCharacter(), "PickUpCorpseItem")
SAME("a character who gets the corpse after half a second", pass(character, 5000))
check("holds it", character:getCurrentActionContextStateName() == DRAGS and character:isGrappling(), character:getCurrentActionContextStateName())
check("the fix doesn't take it away", timesFreed == 0, timesFreed)
