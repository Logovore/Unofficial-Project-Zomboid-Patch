-- Unofficial Project Zomboid Patch: a zombie that has been shot or has fallen gets up again, attacks, or becomes a corpse. It does so where it
-- lies, and not on another floor.
--
-- In single player, a zombie becomes a ragdoll when it's shot, when a car or an explosion throws it, and when it plays dead after a fall.
-- The physics moves the ragdoll, and in each frame, the game moves the zombie a part of the way to it. The game goes on with the zombie when
-- the ragdoll has come to rest. Two things go wrong there:
--
-- Some ragdolls never come to rest, although they lie still. The physics takes the zombie's place only in steps of 1/128 square. When the
-- zombie crosses the border between two steps, its ragdoll jumps by a whole step. So the zombie turns back, crosses the border again, and so
-- on forever. When it crosses two borders in one frame, one of its x and one of its y, the jump is so long that the game takes it for a
-- movement. This file puts a zombie that lies still on a whole step after each frame. There, its ragdoll stays where it is.
-- A few ragdolls really go on moving, for example along a wall. After a while, this file goes on with the zombie as if it had come to rest.
--
-- Some zombies end up at a wrong height. In each frame, the game adds the movement of the ragdoll to the zombie's height, and rounds the sum
-- to 0.1 floors. So short movements are lost, and longer ones count too much or too little. Then a zombie on an upper story falls through
-- the floor, or its corpse lies in the room below. One that has fallen off a roof is up there again, and falls a second time. This file gives
-- the zombie the height of its floor when its ragdoll has come to rest.
--
-- On a server, there are no ragdolls.

if isClient() or isServer() then return end

local Switches = require("UnofficialProjectZomboidPatch/Switches")

-- With 500 zombies around the player, each one has its turn once in 10 frames.
local ZOMBIES_PER_FRAME = 50

---In squares
local PHYSICS_STEP = 1 / 128

---In squares. A zombie that goes back and forth over a border stays within this distance.
local STILL_DISTANCE = 2 * PHYSICS_STEP

---In seconds
local STILL_TIME = 1

---In seconds. Nearly all ragdolls come to rest sooner, also after a long fall.
local LONGEST_RAGDOLL = 12

---The game has no floor below this one.
local LOWEST_FLOOR = -32

---A speed of time. With zero, the game could divide by zero.
local NO_TIME = 0.0001

---A zombie's ragdoll that the game still moves
---@class UnofficialProjectZomboidPatch.Ragdoll
---@field seconds number Since the zombie has become a ragdoll
---@field secondsStill number
---@field x number Where the zombie has been during secondsStill
---@field y number

---@type table<IsoZombie, UnofficialProjectZomboidPatch.Ragdoll>
local ragdolls = {}

---The place in the game's list of zombies where the search has stopped
local lastPlace = 0

---The game has no event for a zombie that becomes a ragdoll.
local function findRagdolls()
    if not Switches.isOn("RestlessRagdolls") then return end

    local zombies = getCell():getZombieList()
    local count = zombies:size()
    for _ = 1, math.min(count, ZOMBIES_PER_FRAME) do
        lastPlace = (lastPlace + 1) % count
        local zombie = zombies:get(lastPlace)
        if not ragdolls[zombie] and zombie:isRagdollSimulationActive() then
            ragdolls[zombie] = { seconds = 0, secondsStill = 0, x = zombie:getX(), y = zombie:getY() }
        end
    end
end

---@param zombie IsoZombie
---@param ragdoll UnofficialProjectZomboidPatch.Ragdoll
local function measure(zombie, ragdoll)
    -- This can't ask whether the zombie lies on the floor. isOnFloor() says no when the zombie's height is 0.4 floors or more too low.
    local x, y = zombie:getX(), zombie:getY()
    -- getTimeDelta() would be wrong here, because a ragdoll doesn't move faster when the player speeds up the time.
    local seconds = getGameTime():getPhysicsSecondsSinceLastUpdate()
    ragdoll.seconds = ragdoll.seconds + seconds
    ragdoll.secondsStill = ragdoll.secondsStill + seconds
    if math.abs(x - ragdoll.x) > STILL_DISTANCE or math.abs(y - ragdoll.y) > STILL_DISTANCE then
        ragdoll.secondsStill, ragdoll.x, ragdoll.y = 0, x, y
    end
end

---@param place number x or y of a zombie
---@return number
local function nearestStep(place)
    local step = math.floor(place / PHYSICS_STEP + 0.5) * PHYSICS_STEP
    -- There can be a wall before the next square.
    return math.min(step, math.floor(place) + 1 - PHYSICS_STEP)
end

---@param zombie IsoZombie
local function putOnStep(zombie)
    -- The game moves the zombie by half of this multiplier, as a part of the way to its ragdoll. With half of the way or more, the zombie can
    -- cross a border from anywhere, so a whole step is no help. That is so with fewer than 48 frames per second, and while time is sped up.
    if getGameTime():getMultiplier() >= 1 then return end

    zombie:setX(nearestStep(zombie:getX()))
    zombie:setY(nearestStep(zombie:getY()))
end

---@param x number
---@param y number
---@param first number level
---@param last number level
---@param step number
---@return IsoGridSquare? square The first one that has a floor
local function findSquareWithFloor(x, y, first, last, step)
    for level = first, last, step do
        local square = getCell():getGridSquare(x, y, level)
        if square and square:TreatAsSolidFloor() then return square end
    end
    return nil
end

---@param zombie IsoZombie
---@return number? floor The one on which its ragdoll lies. Nothing on stairs and slopes, where a zombie can have any height.
local function findFloor(zombie)
    local x, y, nearest = zombie:getXi(), zombie:getYi(), math.floor(zombie:getZ() + 0.5)
    local square = findSquareWithFloor(x, y, nearest, LOWEST_FLOOR, -1)
        -- The zombie is under the ground.
        or findSquareWithFloor(x, y, nearest + 1, 0, 1)
    if not square or square:HasStairs() or square:hasSlopedSurface() then return nil end
    return square:getZ()
end

---@param zombie IsoZombie
---@param floor number
local function setFloor(zombie, floor)
    zombie:setZ(floor)
    zombie:setCurrentSquareFromPosition()
end

---The game has a zombie's pose relative to its height. This computes the pose again, so that the ragdoll stays where it is.
---@param zombie IsoZombie
local function updatePose(zombie)
    local time = getGameTime()
    local health, timer, speed = zombie:getHealth(), zombie:getReanimateTimer(), time:getTrueMultiplier()
    -- Besides the pose, postupdate() chooses the next action. A dead zombie would lose its ragdoll there, and another one would get up. So for
    -- now, this one is alive, and it's too early for it to get up.
    zombie:setHealth(1)
    zombie:setReanimateTimer(1)
    -- While the ragdoll still moves, postupdate() also moves the zombie back to the wrong height, as far as the time allows.
    time:setMultiplier(NO_TIME)
    -- pcall, because an error must not stop the time, or leave a dead zombie alive.
    local isDone, message = pcall(function() zombie:postupdate() end)
    time:setMultiplier(speed)
    zombie:setHealth(health)
    zombie:setReanimateTimer(timer)
    if not isDone then error(message) end
end

---@param zombie IsoZombie
local function putOnFloor(zombie)
    local floor = findFloor(zombie)
    if not floor or zombie:getZ() == floor then return end

    if zombie:isRagdoll() then
        setFloor(zombie, floor)
        updatePose(zombie)
        -- While the ragdoll still moves, updatePose() can move the zombie a tiny bit off the floor again.
        setFloor(zombie, floor)
    elseif zombie:getZ() < floor or zombie:isDead() then
        -- The game takes the ragdoll away from a zombie that the player no longer sees. Such a zombie falls by itself if it's too high, but a
        -- dead one becomes a corpse before.
        setFloor(zombie, floor)
    end
end

---@param zombie IsoZombie whose ragdoll still moves
---@return boolean
local function canGoOn(zombie)
    -- FlyingZombies.lua gives a zombie that plays dead a new ragdoll when the first one doesn't come to rest.
    if zombie:isFakeDead() then return false end
    -- When the player doesn't see the zombie, the game computes its pose only in some frames. updatePose() works only in these.
    if not zombie:isAnimationUpdatingThisFrame() then return false end
    -- Under a car, a zombie can't get up, so it would become a ragdoll again.
    return zombie:isDead() or not zombie:isUnderVehicle()
end

---The zombie gets up, or it becomes a corpse.
---@param zombie IsoZombie
local function goOnWith(zombie)
    if zombie:isDead() then
        -- Without its ragdoll, it would become a corpse in another pose.
        zombie:die()
    else
        zombie:releaseRagdollController()
    end
end

---@param zombie IsoZombie
---@param ragdoll UnofficialProjectZomboidPatch.Ragdoll
---@return boolean goesOn
local function calm(zombie, ragdoll)
    -- A zombie without a square has left the world. And a player who drags a zombie decides about its place.
    if not zombie:getCurrentSquare() or zombie:isBeingGrappled() then return false end

    if not zombie:isRagdollSimulationActive() then
        -- FlyingZombies.lua takes care of a zombie that plays dead and has lost its ragdoll.
        if zombie:isRagdoll() or not zombie:isFakeDead() then putOnFloor(zombie) end
        return false
    end

    measure(zombie, ragdoll)
    if ragdoll.seconds > LONGEST_RAGDOLL and canGoOn(zombie) then
        putOnFloor(zombie)
        goOnWith(zombie)
        return false
    end

    if ragdoll.secondsStill > STILL_TIME then putOnStep(zombie) end
    return true
end

local function calmRagdolls()
    findRagdolls()

    ---@type table<IsoZombie, UnofficialProjectZomboidPatch.Ragdoll>
    local goingOn = {}
    for zombie, ragdoll in pairs(ragdolls) do
        if calm(zombie, ragdoll) then goingOn[zombie] = ragdoll end
    end
    ragdolls = goingOn
end

Events.OnTick.Add(calmRagdolls)
