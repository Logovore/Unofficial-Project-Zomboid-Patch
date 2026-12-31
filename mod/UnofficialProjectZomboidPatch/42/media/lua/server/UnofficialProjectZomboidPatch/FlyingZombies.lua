-- Unofficial Project Zomboid Patch: a zombie that plays dead lies still where the player sees it, and attacks when a player comes close.
--
-- A zombie can play dead after a fall from a roof. The game lets it fall over as a ragdoll, and when the ragdoll has come to rest, the
-- zombie lies in the state fakedead and waits. That goes wrong in three ways:
-- - The ragdoll flies through the air. In the second frame that shows a zombie, the game takes the way of each bone from zero to its place
--   for the movement of one frame. So a zombie flies if it falls over just when the player begins to see it. That happens after each
--   loading, too, because the save doesn't say that the zombie lies already.
-- - The game takes the ragdoll away from a zombie that the player no longer sees. The state for the ragdoll, falldown-fakedead-ragdoll, has
--   no other way out then. So the zombie never attacks. When the player looks at it again, it gets a new ragdoll and begins its fall again.
-- - Some ragdolls never come to rest. They lie still, but rounding errors look like movement to the game. So these zombies don't attack
--   either, for as long as the player sees them. The more frames per second, the more often it happens.
--
-- This file lays down a zombie whose fall would go wrong, and gives it a new ragdoll when the first one doesn't come to rest. It leaves all
-- other ragdolls alone.
--
-- On a server, there are no ragdolls.

if isClient() or isServer() then return end

local Switches = require("UnofficialProjectZomboidPatch/Switches")

-- The game's action states on the way from standing to lying
local STANDING, FALLING_OVER, RAGDOLL, LYING = "idle", "falldown-fakedead", "falldown-fakedead-ragdoll", "fakedead"

-- With 500 zombies around the player, each one has its turn once in 10 frames.
local ZOMBIES_PER_FRAME = 50

---On the floor, in seconds. Most ragdolls come to rest after 4 to 8 seconds.
local LONGEST_RAGDOLL = 10

---The fall of a zombie that plays dead
---@class UnofficialProjectZomboidPatch.Fall
---@field isBroken boolean The game must not go on with this fall
---@field wasRagdoll boolean
---@field secondsOnFloor number as a ragdoll

---@type table<IsoZombie, UnofficialProjectZomboidPatch.Fall>
local falls = {}

---@param isBroken boolean
---@return UnofficialProjectZomboidPatch.Fall
local function newFall(isBroken) return { isBroken = isBroken, wasRagdoll = false, secondsOnFloor = 0 } end

---The place in the game's list of zombies where the search has stopped
local lastPlace = 0

---The game has no event for a zombie that begins to play dead.
local function findFalls()
    if not Switches.isOn("FlyingZombies") then return end

    local zombies = getCell():getZombieList()
    local count = zombies:size()
    for _ = 1, math.min(count, ZOMBIES_PER_FRAME) do
        lastPlace = (lastPlace + 1) % count
        local zombie = zombies:get(lastPlace)
        if zombie:isFakeDead() and not falls[zombie] then falls[zombie] = newFall(false) end
    end
end

---Takes the zombie out of the state for its ragdoll, as the game does when it loads its animations again. The zombie falls over once more
---in the next frame.
---@param zombie IsoZombie
local function standUp(zombie)
    zombie:setDefaultState()
    -- The game makes a corpse of a zombie that plays dead and stands, but counts as lying on the floor.
    zombie:setOnFloor(false)
end

---The game makes one picture of a zombie that lies in fakedead, and draws nothing else. This way, the picture shows a lying zombie, and not
---one in the middle of its fall.
---@param zombie IsoZombie
local function forgetPose(zombie)
    zombie:setSceneCulled(true)
    zombie:releaseAnimationPlayer()
end

---The game makes the new ragdoll in the pose that the zombie has. For the player, it looks as if the zombie stirs.
---@param zombie IsoZombie
---@param fall UnofficialProjectZomboidPatch.Fall
local function replaceRestlessRagdoll(zombie, fall)
    -- getTimeDelta() would be wrong here, because a ragdoll doesn't move faster when the player speeds up the time.
    local seconds = getGameTime():getPhysicsSecondsSinceLastUpdate()
    fall.secondsOnFloor = zombie:isOnFloor() and fall.secondsOnFloor + seconds or 0
    if fall.secondsOnFloor < LONGEST_RAGDOLL then return end

    fall.wasRagdoll, fall.secondsOnFloor = false, 0
    zombie:releaseRagdollController()
end

---@param zombie IsoZombie
---@param fall UnofficialProjectZomboidPatch.Fall
---@return boolean goesOn
local function watch(zombie, fall)
    -- A zombie without a square has left the world again.
    if not zombie:isFakeDead() or not zombie:getCurrentSquare() then return false end

    local state = zombie:getActionStateName()
    if state == LYING then
        if fall.isBroken then forgetPose(zombie) end
        return false
    end

    -- The game has a pose only for a zombie that the player sees. A ragdoll begins with that pose.
    local hasPose = zombie:canUseCurrentPoseForCorpse()
    if state == RAGDOLL then
        if zombie:isRagdoll() then
            fall.wasRagdoll = true
            replaceRestlessRagdoll(zombie, fall)
        elseif fall.wasRagdoll or not hasPose then
            fall.isBroken = true
            standUp(zombie)
        end
    elseif state == FALLING_OVER then
        fall.isBroken = fall.isBroken or not hasPose
        -- The game chooses the next state in the zombie's next frame, and it looks for this event before it asks for a ragdoll.
        if fall.isBroken then zombie:reportEvent("ActiveAnimFinishing") end
    end
    return state == RAGDOLL or state == FALLING_OVER or state == STANDING
end

local function watchFalls()
    findFalls()

    ---@type table<IsoZombie, UnofficialProjectZomboidPatch.Fall>
    local goingOn = {}
    for zombie, fall in pairs(falls) do
        if watch(zombie, fall) then goingOn[zombie] = fall end
    end
    falls = goingOn
end

---The game says only after this event whether the zombie plays dead. If it does, it's about to fall over again.
---@param zombie IsoZombie
local function onZombieCreate(zombie)
    if Switches.isOn("FlyingZombies") then falls[zombie] = newFall(true) end
end

Events.OnZombieCreate.Add(onZombieCreate)
Events.OnTick.Add(watchFalls)
