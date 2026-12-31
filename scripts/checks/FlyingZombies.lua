-- Test tool only, never part of the mod.
-- Zombies play dead: after a save is loaded, and after they have fallen from a roof. The zombies and the rules for their action states are
-- the game's own. The ground, the poses and the ragdolls are stand-ins, because the game's need a whole world and a screen.

load(TOOLS .. "/game_items.lua")
loadFix()
startGameWorld()

local FRAMES_IN_TEN_SECONDS = 600
local FRAMES_OF_A_RAGDOLL = 60
local LIES_AND_WAITS, IS_RAGDOLL = "fakedead", "falldown-fakedead-ragdoll"
local LIES_AS_IT_SHOULD, MOVES_AS_A_RAGDOLL = LIES_AND_WAITS .. ", plays dead, on the floor", IS_RAGDOLL .. ", plays dead, on the floor"

---What the game does with a zombie besides its action states
---@class Body
---@field isInWorld boolean
---@field isSeen boolean the game has a pose only for a zombie that the player sees
---@field ragdollFrames integer? how long the ragdoll has moved
---@field ragdollsWithoutPose integer ragdolls of a zombie that had no pose when it began to fall over. In the game, those can fly
---@field hadPose boolean
---@field restlessRagdolls integer how many of its ragdolls never come to rest

---@type table<IsoZombie, Body>
local bodies = {}
---@type IsoZombie[]
local zombies = {}
function getCell() return { getZombieList = function() return javaList(zombies) end } end

-- Ragdolls don't move faster when the player speeds up the time, see WorldSimulation.updatePhysic().
local speedOfTime = 1
function getGameTime()
    return { getTimeDelta = function() return speedOfTime / 60 end, getPhysicsSecondsSinceLastUpdate = function() return 1 / 60 end }
end

local timesReported, timesStoodUp, timesPoseForgotten, timesReleased = 0, 0, 0, 0
local zombieFunctions = __classmetatables[IsoZombie.class].__index
local originalReportEvent, originalSetDefaultState = zombieFunctions.reportEvent, zombieFunctions.setDefaultState
function zombieFunctions.getCurrentSquare(zombie) return bodies[zombie].isInWorld and {} or nil end
function zombieFunctions.canUseCurrentPoseForCorpse(zombie) return bodies[zombie].isSeen end
function zombieFunctions.isRagdoll(zombie) return bodies[zombie].ragdollFrames ~= nil end
function zombieFunctions.setSceneCulled() end
function zombieFunctions.releaseAnimationPlayer() timesPoseForgotten = timesPoseForgotten + 1 end
function zombieFunctions.releaseRagdollController(zombie)
    timesReleased = timesReleased + 1
    local body = bodies[zombie]
    body.ragdollFrames, body.restlessRagdolls = nil, math.max(body.restlessRagdolls - 1, 0)
end
function zombieFunctions.reportEvent(zombie, event)
    timesReported = timesReported + 1
    originalReportEvent(zombie, event)
end
function zombieFunctions.setDefaultState(zombie)
    timesStoodUp = timesStoodUp + 1
    originalSetDefaultState(zombie)
end

local function countAgain() timesReported, timesStoodUp, timesPoseForgotten, timesReleased = 0, 0, 0, 0 end

---@param name string
local function checkThatNothingIsDone(name)
    check(name, timesReported + timesStoodUp + timesPoseForgotten + timesReleased == 0,
        timesReported .. ", " .. timesStoodUp .. ", " .. timesPoseForgotten .. ", " .. timesReleased)
end

---The game says only after OnZombieCreate that a zombie plays dead, see ZombiePopulationManager.addZombieStanding().
---@param zombie IsoZombie
---@param isPlayingDead boolean
---@return IsoZombie
local function bringIntoWorld(zombie, isPlayingDead)
    startActionStates(zombie, "zombie")
    zombie:setOnFloor(false)
    zombie:setFakeDead(false)
    bodies[zombie] = { isInWorld = true, isSeen = false, ragdollsWithoutPose = 0, hadPose = false, restlessRagdolls = 0 }
    fire("OnZombieCreate", zombie)
    zombie:setFakeDead(isPlayingDead)
    zombies[#zombies + 1] = zombie
    return zombie
end

---@param isPlayingDead boolean
---@return IsoZombie
local function newZombie(isPlayingDead) return bringIntoWorld(IsoZombie.new(nil, SurvivorDesc.new(), 0), isPlayingDead) end

---The ragdoll begins with the zombie's pose, moves for a second and lies still, unless it is restless. Without a pose, the game takes it
---away again, see AnimationPlayer.updateRagdoll().
---@param zombie IsoZombie
local function moveRagdoll(zombie)
    local body, state = bodies[zombie], zombie:getActionStateName()
    if state == "falldown-fakedead" then body.hadPose = body.isSeen end
    if not body.isSeen or (state ~= IS_RAGDOLL and state ~= LIES_AND_WAITS) then
        body.ragdollFrames = nil
    elseif body.ragdollFrames then
        body.ragdollFrames = body.ragdollFrames + 1
    elseif state == IS_RAGDOLL then
        body.ragdollFrames = 1
        if not body.hadPose then body.ragdollsWithoutPose = body.ragdollsWithoutPose + 1 end
    end
    local hasRagdoll = body.ragdollFrames ~= nil
    zombie:setVariable("isRagdoll", hasRagdoll)
    zombie:setVariable("isSimulationActive", hasRagdoll and (body.ragdollFrames < FRAMES_OF_A_RAGDOLL or body.restlessRagdolls > 0))
    if hasRagdoll then zombie:setOnFloor(true) end
end

---The game first moves the zombies that are there, and then it's the mods' turn.
---@param frames integer
local function pass(frames)
    for _ = 1, frames do
        for i = 1, #zombies do
            updateActionState(zombies[i])
            moveRagdoll(zombies[i])
        end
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
checkBug("a zombie that plays dead becomes a ragdoll",
    first:getActionStateName() == IS_RAGDOLL and second:getActionStateName() == IS_RAGDOLL, describe(first))
if IS_FIXED then
    check("it lies on the floor and plays dead", describe(first) == LIES_AS_IT_SHOULD, describe(first))
    check("so does the next one", describe(second) == LIES_AS_IT_SHOULD, describe(second))
    check("the game makes the picture of both with its own lying pose", timesPoseForgotten == 2, timesPoseForgotten)
end
SAME("a zombie that stands", describe(standing))
countAgain()
local before = describe(first)
bodies[first].isSeen, bodies[second].isSeen = true, false
pass(FRAMES_IN_TEN_SECONDS)
if IS_FIXED then check("it stays like that for ten seconds, also when the player sees it", describe(first) == before, describe(first)) end
checkBug("the ragdoll begins without a pose when the player sees it", bodies[first].ragdollsWithoutPose == 1,
    bodies[first].ragdollsWithoutPose)
checkBug("a zombie that the player doesn't see never gets out of its fall", second:getActionStateName() == IS_RAGDOLL, describe(second))
checkThatNothingIsDone("the fix does nothing more")

-- The game moves a zombie that nobody sees only now and then.
zombies = {}
local distant = newZombie(true)
zombies = {}
for _ = 1, FRAMES_IN_TEN_SECONDS do fire("OnTick") end
check("a zombie that the game doesn't move yet still stands", distant:getActionStateName() == "idle", describe(distant))
zombies = { distant }
pass(5)
checkBug("a zombie that moves ten seconds later becomes a ragdoll", distant:getActionStateName() == IS_RAGDOLL, describe(distant))
if IS_FIXED then check("it lies on the floor, too", describe(distant) == LIES_AS_IT_SHOULD, describe(distant)) end

---The zombie falls for half a second, and then the game does what it does when a zombie lands, see IsoZombie.handleLandingImpact().
---@param playsDead boolean
---@param isSeen boolean
---@return IsoZombie
local function letFall(playsDead, isSeen)
    zombies = {}
    local zombie = newZombie(false)
    bodies[zombie].isSeen = isSeen
    pass(5)
    zombie:setZ(2)
    zombie:setbFalling(true)
    pass(30)
    check("a zombie falls through the air", zombie:getActionStateName() == "falling", describe(zombie))
    countAgain()
    zombie:setZ(0)
    zombie:setbFalling(false)
    zombie:setFakeDead(playsDead)
    zombie:setFallOnFront(playsDead)
    return zombie
end

local seen = letFall(true, true)
pass(FRAMES_OF_A_RAGDOLL / 2)
check("a zombie that falls in front of the player is a ragdoll", describe(seen) == MOVES_AS_A_RAGDOLL, describe(seen))
pass(FRAMES_OF_A_RAGDOLL)
check("it comes to rest by itself", describe(seen) == LIES_AS_IT_SHOULD, describe(seen))
check("its ragdoll had a pose to begin with", bodies[seen].ragdollsWithoutPose == 0, bodies[seen].ragdollsWithoutPose)
bodies[seen].isSeen = false
pass(FRAMES_IN_TEN_SECONDS)
check("it still lies there when the player has looked away", describe(seen) == LIES_AS_IT_SHOULD, describe(seen))
checkThatNothingIsDone("the fix leaves such a fall alone")

-- For the game, a ragdoll that trembles by 1/128 of a square still moves, see RagdollController.calculateSimulationData().
local restless = letFall(true, true)
bodies[restless].restlessRagdolls = 1
pass(FRAMES_IN_TEN_SECONDS - FRAMES_OF_A_RAGDOLL)
check("a restless ragdoll has ten seconds to come to rest", describe(restless) == MOVES_AS_A_RAGDOLL, describe(restless))
pass(FRAMES_IN_TEN_SECONDS)
checkBug("a zombie with a restless ragdoll never gets out of its fall", restless:getActionStateName() == IS_RAGDOLL, describe(restless))
if IS_FIXED then
    check("it comes to rest with its second ragdoll", describe(restless) == LIES_AS_IT_SHOULD and timesReleased == 1,
        describe(restless) .. ", " .. timesReleased)
    check("the fix does nothing else with it", timesReported + timesStoodUp + timesPoseForgotten == 0,
        timesReported .. ", " .. timesStoodUp .. ", " .. timesPoseForgotten)
end

local veryRestless = letFall(true, true)
bodies[veryRestless].restlessRagdolls = 2
pass(3 * FRAMES_IN_TEN_SECONDS)
if IS_FIXED then
    check("a zombie can need three ragdolls", describe(veryRestless) == LIES_AS_IT_SHOULD and timesReleased == 2,
        describe(veryRestless) .. ", " .. timesReleased)
end

-- At the game's highest speed, ten seconds of its time are over long before a ragdoll has come to rest.
speedOfTime = 40
local hurried = letFall(true, true)
pass(3 * FRAMES_OF_A_RAGDOLL)
check("a ragdoll comes to rest by itself when the player speeds up the time, too", describe(hurried) == LIES_AS_IT_SHOULD, describe(hurried))
checkThatNothingIsDone("the fix leaves that fall alone, too")
speedOfTime = 1

local unseen = letFall(true, false)
pass(FRAMES_IN_TEN_SECONDS)
checkBug("a zombie that falls behind the player never gets out of its fall", unseen:getActionStateName() == IS_RAGDOLL, describe(unseen))
if IS_FIXED then
    check("a zombie that falls behind the player lies on the floor and plays dead", describe(unseen) == LIES_AS_IT_SHOULD, describe(unseen))
    check("it lies on its front, as the game wants it", unseen:isFallOnFront())
    check("the game makes its picture with its own lying pose", timesPoseForgotten == 1, timesPoseForgotten)
end
bodies[unseen].isSeen = true
pass(FRAMES_IN_TEN_SECONDS)
checkBug("its ragdoll begins without a pose when the player turns around", bodies[unseen].ragdollsWithoutPose == 1,
    bodies[unseen].ragdollsWithoutPose)
if IS_FIXED then check("it still lies there when the player turns around", describe(unseen) == LIES_AS_IT_SHOULD, describe(unseen)) end

local turnedAway = letFall(true, true)
pass(FRAMES_OF_A_RAGDOLL / 2)
check("nothing is wrong while the player looks", describe(turnedAway) == MOVES_AS_A_RAGDOLL, describe(turnedAway))
bodies[turnedAway].isSeen = false
pass(FRAMES_IN_TEN_SECONDS)
checkBug("a zombie loses its ragdoll when the player turns away, and never gets out of its fall",
    turnedAway:getActionStateName() == IS_RAGDOLL, describe(turnedAway))
if IS_FIXED then
    check("it lies on the floor and plays dead then", describe(turnedAway) == LIES_AS_IT_SHOULD, describe(turnedAway))
    check("the fix has laid it down once", timesStoodUp == 1 and timesPoseForgotten == 1, timesStoodUp .. ", " .. timesPoseForgotten)
end

local unhurt = letFall(false, true)
pass(5)
SAME("a zombie that stands up again after a fall", describe(unhurt))
checkThatNothingIsDone("the fix leaves that one alone")

-- The fix looks at 50 zombies in each frame. The last one of 170 has to have its turn, too.
zombies = {}
for _ = 1, 170 do newZombie(false) end
pass(5)
local last = zombies[170]
countAgain()
last:setFakeDead(true)
pass(FRAMES_IN_TEN_SECONDS)
checkBug("one of many zombies never gets out of its fall", last:getActionStateName() == IS_RAGDOLL, describe(last))
if IS_FIXED then check("one of many zombies lies on the floor and plays dead", describe(last) == LIES_AS_IT_SHOULD, describe(last)) end
if IS_FIXED then check("the fix has done something only for that one", timesPoseForgotten == 1, timesPoseForgotten) end

-- A zombie leaves the world before the game has moved it, and the game uses the same object for one that stands.
zombies = {}
local used = newZombie(true)
fire("OnTick")
bodies[used].isInWorld = false
fire("OnTick")
zombies = {}
fire("OnTick")
bringIntoWorld(used, false)
countAgain()
fire("OnTick")
pass(5)
SAME("a zombie that the game uses again", describe(used))
checkThatNothingIsDone("the fix leaves it alone")

check("no errors", #errors == 0, errors[1])
