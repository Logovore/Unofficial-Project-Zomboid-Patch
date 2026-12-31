-- Test tool only, never part of the mod.
-- Zombies that play dead come back when a save is loaded. The zombies and the rules for their action states are the game's own. Only the ground
-- under them is a stand-in, because the game's needs a whole world.

load(TOOLS .. "/game_items.lua")
loadFix()
startGameWorld()

local FRAMES_IN_TEN_SECONDS = 600
local LIES_AND_WAITS, IS_RAGDOLL = "fakedead", "falldown-fakedead-ragdoll"

---@type table<IsoZombie, table?>
local squares = {}
local timesReported = 0
local zombieFunctions = __classmetatables[IsoZombie.class].__index
local originalReportEvent = zombieFunctions.reportEvent
function zombieFunctions.getCurrentSquare(zombie) return squares[zombie] end
function zombieFunctions.reportEvent(zombie, event)
    timesReported = timesReported + 1
    originalReportEvent(zombie, event)
end

---@type IsoZombie[]
local zombies = {}

---The game says only after OnZombieCreate that a zombie plays dead, see ZombiePopulationManager.addZombieStanding().
---@param zombie IsoZombie
---@param isPlayingDead boolean
---@return IsoZombie
local function bringIntoWorld(zombie, isPlayingDead)
    startActionStates(zombie, "zombie")
    zombie:setOnFloor(false)
    zombie:setFakeDead(false)
    squares[zombie] = {}
    fire("OnZombieCreate", zombie)
    zombie:setFakeDead(isPlayingDead)
    zombies[#zombies + 1] = zombie
    return zombie
end

---@param isPlayingDead boolean
---@return IsoZombie
local function newZombie(isPlayingDead) return bringIntoWorld(IsoZombie.new(nil, SurvivorDesc.new(), 0), isPlayingDead) end

---The game first moves the zombies that are there, and then it's the mods' turn.
---@param frames integer
local function pass(frames)
    for _ = 1, frames do
        for i = 1, #zombies do updateActionState(zombies[i]) end
        fire("OnTick")
    end
end

---@param zombie IsoZombie
---@return string
local function describe(zombie)
    return zombie:getActionStateName() .. (zombie:isFakeDead() and ", plays dead" or "") .. (zombie:isOnFloor() and ", on the floor" or "")
end

local first, second, standing = newZombie(true), newZombie(true), newZombie(false)
fire("OnTick")
pass(5)
checkBug("a zombie that plays dead becomes a ragdoll", first:getActionStateName() == IS_RAGDOLL and second:getActionStateName() == IS_RAGDOLL,
    describe(first))
if IS_FIXED then
    check("it lies on the floor and plays dead", describe(first) == LIES_AND_WAITS .. ", plays dead, on the floor", describe(first))
    check("so does the next one", describe(second) == describe(first), describe(second))
end
SAME("a zombie that stands", describe(standing))
timesReported = 0
local before = describe(first)
pass(FRAMES_IN_TEN_SECONDS)
check("it stays like that for ten seconds", describe(first) == before, describe(first))
check("the fix does nothing more", timesReported == 0, timesReported)

-- The game moves a zombie that nobody sees only now and then.
zombies = {}
local distant = newZombie(true)
zombies = {}
for _ = 1, FRAMES_IN_TEN_SECONDS do fire("OnTick") end
check("a zombie that the game doesn't move yet still stands", distant:getActionStateName() == "idle", describe(distant))
zombies = { distant }
pass(5)
checkBug("a zombie that moves ten seconds later becomes a ragdoll", distant:getActionStateName() == IS_RAGDOLL, describe(distant))
if IS_FIXED then check("it lies on the floor, too", describe(distant) == LIES_AND_WAITS .. ", plays dead, on the floor", describe(distant)) end

-- A zombie falls from a roof while the player looks on.
zombies = {}
local falling = newZombie(false)
pass(5)
timesReported = 0
falling:setFakeDead(true)
pass(5)
check("a zombie that falls from a roof is still a ragdoll", falling:getActionStateName() == IS_RAGDOLL and timesReported == 0, describe(falling))

-- A zombie leaves the world before the game has moved it, and the game uses the same object for one that stands.
zombies = {}
local used = newZombie(true)
fire("OnTick")
squares[used] = nil
fire("OnTick")
zombies = {}
bringIntoWorld(used, false)
timesReported = 0
fire("OnTick")
pass(5)
SAME("a zombie that the game uses again", describe(used))
check("the fix leaves it alone", timesReported == 0, timesReported)

check("no errors", #errors == 0, errors[1])
