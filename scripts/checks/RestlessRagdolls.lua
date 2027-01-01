-- Test tool only, never part of the mod.
-- Zombies lie on the ground as ragdolls. Most of them have been shot, and some of them are dead. The game's physics need a whole world and a
-- screen, so the ragdolls here are stand-ins. They follow RagdollController.calculateSimulationData() and
-- AnimationPlayer.calculateDeferredMovementFromRagdolls(), with the numbers of the game.

local PHYSICS_STEP = 1 / 128
---In squares for each frame. Anything longer is a movement for the game.
local SHORTEST_MOVEMENT = 0.01
---In seconds without a movement
local TIME_TO_REST = 1.5

local framesPerSecond, speedOfTime = 120, 1
local gameTime = {}
function gameTime:getPhysicsSecondsSinceLastUpdate() return 1 / framesPerSecond end
function gameTime:getTrueMultiplier() return speedOfTime end
function gameTime:setMultiplier(speed) speedOfTime = speed end
function gameTime:getMultiplier() return speedOfTime * 0.8 * 60 / framesPerSecond end
function getGameTime() return gameTime end

-- ---------------------------------------------------------------- the land
-- From west to east: a field, a house with two stories and a cellar, and a slope.
local HOUSE, STAIRS, SLOPE = 20, 30, 40
local function newFloor(x, level)
    return {
        getZ = function() return level end,
        TreatAsSolidFloor = function() return x < HOUSE and level == 0 or x >= HOUSE and level >= -1 and level <= 1 end,
        HasStairs = function() return x >= STAIRS and x < SLOPE end,
        hasSlopedSurface = function() return x >= SLOPE end,
    }
end

local zombies = {}
function getCell()
    return {
        getZombieList = function() return javaList(zombies) end,
        getGridSquare = function(_, x, _, level) return level <= 2 and level >= -2 and newFloor(x, level) or nil end,
    }
end

-- ---------------------------------------------------------------- the zombies
---@param place number
---@return number rest how far the place is from the step that the physics takes for it
local function getRest(place) return place - math.floor(place / PHYSICS_STEP + 0.5) * PHYSICS_STEP end

---A zombie that has just become a ragdoll
---@class RagdollZombie
local RagdollZombie = {}
RagdollZombie.__index = RagdollZombie

---@param values table what is different from a zombie that is alive and lies still
---@return RagdollZombie
local function newZombie(values)
    local zombie = setmetatable({ x = 10.5, y = 10.5, z = 0, health = 1.5, reanimateTimer = 30, hasRagdoll = true, timeout = TIME_TO_REST,
        isSeen = true, square = {}, falls = {}, timesMoved = 0, timesPosed = 0 }, RagdollZombie)
    for name, value in pairs(values) do zombie[name] = value end
    -- Where the ragdoll's hips are, and where the game wants to have the zombie.
    zombie.hipsX, zombie.hipsY = zombie.hipsX or zombie.x, zombie.hipsY or zombie.y
    zombie.lastX, zombie.lastY = zombie.hipsX + getRest(zombie.x), zombie.hipsY + getRest(zombie.y)
    zombie.wantedX, zombie.wantedY, zombie.wantedZ = zombie.hipsX, zombie.hipsY, zombie.z
    zombie.startZ = zombie.z
    zombies[#zombies + 1] = zombie
    return zombie
end

function RagdollZombie:getX() return self.x end
function RagdollZombie:getY() return self.y end
function RagdollZombie:getZ() return self.z end
function RagdollZombie:getXi() return math.floor(self.x) end
function RagdollZombie:getYi() return math.floor(self.y) end
function RagdollZombie:setX(x) if self.x ~= x then self.x, self.timesMoved = x, self.timesMoved + 1 end end
function RagdollZombie:setY(y) if self.y ~= y then self.y, self.timesMoved = y, self.timesMoved + 1 end end
function RagdollZombie:setZ(z) if self.z ~= z then self.z, self.timesMoved = z, self.timesMoved + 1 end end
function RagdollZombie:setCurrentSquareFromPosition() self.squareZ = math.floor(self.z) end
function RagdollZombie:getCurrentSquare() return self.square end
function RagdollZombie:getHealth() return self.health end
function RagdollZombie:setHealth(health) self.health = health end
function RagdollZombie:isDead() return self.health <= 0 end
function RagdollZombie:getReanimateTimer() return self.reanimateTimer end
function RagdollZombie:setReanimateTimer(timer) self.reanimateTimer = timer end
function RagdollZombie:isFakeDead() return self.playsDead or false end
function RagdollZombie:isBeingGrappled() return self.isDragged or false end
function RagdollZombie:isUnderVehicle() return self.isUnderCar or false end
function RagdollZombie:isAnimationUpdatingThisFrame() return self.isSeen end
function RagdollZombie:isRagdoll() return self.hasRagdoll end
function RagdollZombie:isRagdollSimulationActive() return self.hasRagdoll and self.timeout > 0 end
function RagdollZombie:releaseRagdollController() self.hasRagdoll, self.wasReleased = false, true end
function RagdollZombie:die() self.corpseZ, self.hasCorpsePose, self.square = self.z, self.hasRagdoll, nil end

---The game moves the zombie a part of the way to its ragdoll. Then it asks the physics where the ragdoll is, and how far it has moved.
function RagdollZombie:moveWithRagdoll()
    local part = math.min(0.5 * gameTime:getMultiplier(), 1)
    self.x = self.x + (self.wantedX - self.x) * part
    self.y = self.y + (self.wantedY - self.y) * part
    self.z = self.z + (self.wantedZ - self.z) * part

    self.hipsX = self.hipsX + (self.creeps or 0)
    local x, y, fall = self.hipsX + getRest(self.x), self.hipsY + getRest(self.y), table.remove(self.falls, 1) or 0
    local distance = math.sqrt((x - self.lastX) ^ 2 + (y - self.lastY) ^ 2 + fall ^ 2)
    self.wantedX, self.wantedY = self.wantedX + x - self.lastX, self.wantedY + y - self.lastY
    self.wantedZ = math.floor((self.wantedZ + fall) * 10 + 0.5) / 10
    self.lastX, self.lastY = x, y
    self.timeout = distance > SHORTEST_MOVEMENT and TIME_TO_REST or self.timeout - 1 / framesPerSecond
end

---The game chooses the zombie's next action here, and computes its pose for the height that it has.
function RagdollZombie:postupdate()
    if self.hasError then error("a mistake in the game") end
    if self:isDead() or self.reanimateTimer <= 0 then self.hasRagdoll = false end
    if self:isRagdollSimulationActive() then self:moveWithRagdoll() end
    self.poseZ, self.timesPosed = self.z, self.timesPosed + 1
end

---The game first moves the zombies, and then it's the mods' turn.
---@param seconds number
local function pass(seconds)
    for _ = 1, seconds * framesPerSecond do
        for i = #zombies, 1, -1 do
            local zombie = zombies[i]
            if zombie:isRagdollSimulationActive() then
                zombie:moveWithRagdoll()
                zombie.poseZ = zombie.z
            elseif zombie:isDead() and zombie.square then
                zombie:die()
            end
            if not zombie.square then table.remove(zombies, i) end
        end
        fire("OnTick")
    end
end

---@param zombie RagdollZombie
---@return string
local function describe(zombie)
    return (zombie.corpseZ and "a corpse at height " .. zombie.corpseZ or "a zombie at height " .. zombie.z)
        .. (zombie:isRagdollSimulationActive() and ", restless" or ", at rest") .. (zombie.wasReleased and ", without its ragdoll" or "")
end

loadFix()

-- ---------------------------------------------------------------- ragdolls that don't come to rest
-- The zombie is just beside the border between two steps in both directions, and its ragdoll is just behind it.
local ON_BORDER = { x = 10.5 + 0.49 * PHYSICS_STEP, y = 10.5 + 0.49 * PHYSICS_STEP, hipsX = 10.5 + 0.9 * PHYSICS_STEP, hipsY = 10.5 + 0.9 * PHYSICS_STEP }
---@param values table
---@return table
local function onBorder(values)
    for name, place in pairs(ON_BORDER) do values[name] = place end
    return values
end

local quiet = newZombie({})
pass(3)
check("most ragdolls come to rest by themselves", describe(quiet) == "a zombie at height 0, at rest", describe(quiet))
check("the fix leaves them alone", quiet.timesMoved == 0 and quiet.timesPosed == 0, quiet.timesMoved .. ", " .. quiet.timesPosed)

zombies = {}
local shot, dead = newZombie(onBorder({})), newZombie(onBorder({ health = 0 }))
pass(10)
checkBug("a zombie that has been shot lies there forever", shot:isRagdollSimulationActive(), describe(shot))
checkBug("a dead zombie doesn't become a corpse", not dead.corpseZ, describe(dead))
if IS_FIXED then
    check("the zombie still has its ragdoll, so it gets up as the game wants it", shot:isRagdoll() and not shot.wasReleased, describe(shot))
    check("the corpse has the pose of the ragdoll", dead.hasCorpsePose)
    check("the zombie lies where its ragdoll lies", math.abs(shot.x - shot.hipsX) < 2 * PHYSICS_STEP and math.abs(shot.y - shot.hipsY) < 2 * PHYSICS_STEP,
        shot.x .. ", " .. shot.y)
end

-- There can be a wall before the next square.
zombies = {}
local atWall = newZombie({ x = 11 - 0.3 * PHYSICS_STEP, y = 11 - 0.3 * PHYSICS_STEP })
pass(1.2)
check("a zombie beside a wall stays in its square", atWall:getXi() == 10 and atWall:getYi() == 10, atWall.x .. ", " .. atWall.y)
if IS_FIXED then check("the fix has put it on a whole step", atWall.timesMoved > 0, atWall.timesMoved) end

-- With less than 48 frames per second, a whole step is no help.
framesPerSecond, zombies = 30, {}
local slow = newZombie(onBorder({}))
pass(5)
check("with few frames per second, the fix doesn't move a zombie", slow.timesMoved == 0, slow.timesMoved)
framesPerSecond = 120

-- These ragdolls really move on, for example along a wall.
local CREEPS = 1.5 * SHORTEST_MOVEMENT
zombies = {}
local creeping, creepingDead = newZombie({ creeps = CREEPS }), newZombie({ creeps = CREEPS, health = 0 })
local playsDead, underCar = newZombie({ creeps = CREEPS, playsDead = true }), newZombie({ creeps = CREEPS, isUnderCar = true })
local dragged, unseen = newZombie({ creeps = CREEPS, isDragged = true }), newZombie({ creeps = CREEPS, isSeen = false })
pass(11)
check("a ragdoll has 12 seconds to come to rest", creeping:isRagdollSimulationActive() and not creepingDead.corpseZ, describe(creeping))
pass(2)
checkBug("a zombie whose ragdoll creeps along never gets up", creeping:isRagdollSimulationActive(), describe(creeping))
checkBug("a dead one never becomes a corpse", not creepingDead.corpseZ, describe(creepingDead))
if IS_FIXED then
    check("the game goes on with the zombie", creeping.wasReleased, describe(creeping))
    check("the corpse has the pose of its ragdoll, too", creepingDead.hasCorpsePose)
end
check("FlyingZombies.lua takes care of a zombie that plays dead", playsDead:isRagdollSimulationActive(), describe(playsDead))
check("a zombie can't get up under a car", underCar:isRagdollSimulationActive(), describe(underCar))
check("a player who drags a zombie decides about it", dragged:isRagdollSimulationActive() and dragged.timesMoved == 0, describe(dragged))
check("the pose of a zombie that the player doesn't see can't be computed", unseen:isRagdollSimulationActive(), describe(unseen))
underCar.isUnderCar, unseen.isSeen = false, true
pass(1)
checkBug("it's the same after the car has gone", underCar:isRagdollSimulationActive(), describe(underCar))
checkBug("and when the player sees the zombie again", unseen:isRagdollSimulationActive(), describe(unseen))

-- When the player speeds up the time, a ragdoll doesn't move faster.
zombies, speedOfTime = {}, 40
local hurried = newZombie({ creeps = CREEPS })
pass(11)
check("it also has 12 seconds when the player speeds up the time", hurried:isRagdollSimulationActive(), describe(hurried))
speedOfTime = 1

-- ---------------------------------------------------------------- ragdolls at a wrong height
---A zombie falls over in so many frames that none of its hips' movements counts, or in so few that they count too much.
---@param count integer
---@return number[]
local function fallIn(count)
    local falls = {}
    for i = 1, count do falls[i] = -0.3 / count end
    return falls
end

zombies = {}
local smooth = newZombie({ x = HOUSE + 2.5, z = 1, falls = fallIn(20) })
pass(4)
check("with short frames, a zombie on an upper story stays on its floor", smooth.z == 1, smooth.z)
check("the fix leaves it alone", smooth.timesMoved == 0 and smooth.timesPosed == 0, smooth.timesMoved .. ", " .. smooth.timesPosed)

zombies = {}
local upstairs, deadUpstairs = newZombie({ x = HOUSE + 2.5, z = 1, falls = fallIn(4) }), newZombie({ x = HOUSE + 4.5, z = 1, falls = fallIn(4), health = 0 })
local inCellar, onField = newZombie({ x = HOUSE + 2.5, z = -1, falls = fallIn(4) }), newZombie({ falls = fallIn(4) })
-- It was shot off a roof. Its ragdoll has fallen two floors in many short movements, and none of them has counted.
local offRoof = newZombie({ z = 2 })
pass(4)
checkBug("with long frames, a zombie on an upper story gets below its floor", upstairs.z < 1, describe(upstairs))
checkBug("a corpse lies below the upper story", (deadUpstairs.corpseZ or 0) < 1, describe(deadUpstairs))
checkBug("a zombie in a cellar gets below its floor", inCellar.z < -1, describe(inCellar))
checkBug("a zombie on a field gets into the ground", onField.z < 0, describe(onField))
checkBug("a zombie that was shot off a roof is up there again", offRoof.z == 2, describe(offRoof))
if IS_FIXED then
    for name, zombie in pairs({ upstairs = upstairs, inCellar = inCellar, onField = onField, offRoof = offRoof }) do
        local floor = name == "offRoof" and 0 or zombie.startZ
        check(name .. ": it's on its floor", zombie.z == floor and zombie.squareZ == floor, describe(zombie))
        check(name .. ": its body stays where the player sees it", zombie.poseZ == floor and zombie.timesPosed == 1, zombie.poseZ)
        check(name .. ": it's as healthy as before, and gets up when the game wants it", zombie.health == 1.5 and zombie.reanimateTimer == 30
            and zombie:isRagdoll(), zombie.health .. ", " .. zombie.reanimateTimer)
    end
    check("the corpse lies on the upper story, in its pose", deadUpstairs.corpseZ == 1 and deadUpstairs.hasCorpsePose, describe(deadUpstairs))
end
check("the time goes on", speedOfTime == 1, speedOfTime)

-- On stairs and slopes, a zombie can have any height.
zombies = {}
local onStairs, onSlope = newZombie({ x = STAIRS + 2.5, z = 0.4 }), newZombie({ x = SLOPE + 2.5, z = 0.4 })
pass(4)
check("a zombie on stairs keeps its height", onStairs.z == 0.4, onStairs.z)
check("a zombie on a slope does, too", onSlope.z == 0.4, onSlope.z)

-- The game takes the ragdoll away from a zombie that the player no longer sees.
zombies = {}
local lost, lostDead, lostBelow = newZombie({ z = 2 }), newZombie({ z = 2, health = 0 }), newZombie({ x = HOUSE + 2.5, z = 0.7 })
local lostPlaysDead = newZombie({ z = 2, playsDead = true })
pass(0.5)
for _, zombie in pairs({ lost, lostDead, lostBelow, lostPlaysDead }) do zombie.hasRagdoll = false end
fire("OnTick")
check("a living zombie falls by itself, as the game wants it", lost.z == 2, lost.z)
check("FlyingZombies.lua takes care of one that plays dead", lostPlaysDead.z == 2, lostPlaysDead.z)
pass(0.1)
checkBug("a dead one becomes a corpse in the air", lostDead.corpseZ == 2, describe(lostDead))
checkBug("one below its floor falls to the story below", lostBelow.z < 1, describe(lostBelow))

-- ---------------------------------------------------------------- what can go wrong in the fix itself
-- The game computes the pose with the zombie's own code, and other mods can have a part in that.
zombies = {}
local broken = newZombie({ x = HOUSE + 2.5, z = 0.7, hasError = true, health = 0 })
pass(2)
check("after an error, the time goes on", speedOfTime == 1, speedOfTime)
check("after an error, a dead zombie is still dead", broken.health == 0, broken.health)
check("the log has the error", #errors == (IS_FIXED and 1 or 0) and (not IS_FIXED or errors[1]:find("a mistake in the game") ~= nil), errors[1])
errors = {}

-- The fix looks at 50 zombies in each frame. The last one of 170 has to have its turn, too.
zombies = {}
for _ = 1, 169 do newZombie({ timeout = 0 }) end
local last = newZombie(onBorder({}))
pass(10)
checkBug("one of many zombies lies there forever", last:isRagdollSimulationActive(), describe(last))

if HAS_MOD then
    for _, side in pairs({ "server", "client" }) do
        SIDE = side
        local count = countHandlers("OnTick")
        load(MOD_LUA .. "/server/UnofficialProjectZomboidPatch/RestlessRagdolls.lua")
        check("nothing runs on the side of a " .. side .. ", because it has no ragdolls", countHandlers("OnTick") == count)
    end
end

check("no errors", #errors == 0, errors[1])
