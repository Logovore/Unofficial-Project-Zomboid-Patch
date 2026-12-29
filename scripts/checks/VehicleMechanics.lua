-- Test tool only, never part of the mod.
-- The game's own action, with a stand-in for PathFindBehavior2 that follows pathToVehicleAdjacent().

require("TimedActions/ISTimedActionQueue")
require("Vehicles/TimedActions/ISPathFindAction")
loadFix()

BehaviorResult = { Failed = "Failed", Succeeded = "Succeeded" }
fastfloor = math.floor

local javaErrors = 0
---@param lastTarget { x: number, y: number, z: number } where the character has walked to before
---@param freePlaces { x: number, y: number, z: number }[] the places beside the vehicle where somebody can stand
local function newPathFinder(character, lastTarget, freePlaces)
    local target = lastTarget
    local pathFinder = {}
    function pathFinder:pathToLocation(x, y, z) target = { x = x + 0.5, y = y + 0.5, z = z } end
    function pathFinder:pathToVehicleAdjacent()
        local places = {}
        for i = 1, #freePlaces do
            if freePlaces[i].z == math.floor(target.z) then places[#places + 1] = freePlaces[i] end
        end
        if #places == 0 then
            javaErrors = javaErrors + 1
            error("ArrayIndexOutOfBoundsException")
        end
        target = places[1]
    end
    -- For this check, a walk takes one step.
    function pathFinder:update()
        character.x, character.y, character.z = target.x, target.y, target.z
        return BehaviorResult.Succeeded
    end
    function pathFinder:cancel() end
    return pathFinder
end

---@return Character character
---@return boolean isThere whether the action after the walk has started
local function walkToTrailer(lastTarget, freePlaces)
    local character, isThere = newCharacter(), false
    character.x, character.y, character.z = 5, 5, 0
    local pathFinder = newPathFinder(character, lastTarget, freePlaces)
    function character:getPathFindBehavior2() return pathFinder end
    function character:setPath2() end
    function character:pressedMovement() return false end
    function character:pressedCancelAction() return false end
    local trailer = { getX = function() return 20.7 end, getY = function() return 30.2 end, getZ = function() return 0 end }
    local walk = ISPathFindAction:pathToVehicleAdjacent(character, trailer)
    walk:setOnComplete(function() isThere = true end)
    ISTimedActionQueue.add(walk)
    workUntilDone(character)
    return character, isThere
end

local BESIDE = { { x = 22, y = 30, z = 0 }, { x = 18, y = 30, z = 0 } }
local character, isThere = walkToTrailer({ x = 50, y = 60, z = 1 }, BESIDE)
checkBug("after a walk on another floor, the game causes an error", javaErrors == 1, javaErrors)
checkBug("and the character walks to the target of that walk", character.x == 50 and character.z == 1, character.x .. " " .. character.z)
if IS_FIXED then check("the character stands beside the trailer", character.x == 22 and character.y == 30 and character.z == 0 and isThere, character.x) end

character, isThere = walkToTrailer({ x = 50, y = 60, z = 0 }, BESIDE)
check("after a walk on the same floor, all is well as before", character.x == 22 and isThere, character.x)

character, isThere = walkToTrailer({ x = 50, y = 60, z = 0 }, {})
checkBug("with no free place beside the trailer, the character walks to an old target", character.x == 50, character.x)
if IS_FIXED then check("the character stays, and the menu for the mechanics doesn't open", character.x == 5 and not isThere, character.x) end

local other = newCharacter()
other.x, other.y, other.z = 5, 5, 0
local pathFinder = newPathFinder(other, { x = 1, y = 1, z = 0 }, {})
function pathFinder:pathToVehicleArea() self:pathToLocation(9, 9, 0) end
function other:getPathFindBehavior2() return pathFinder end
function other:setPath2() end
function other:pressedMovement() return false end
function other:pressedCancelAction() return false end
ISTimedActionQueue.add(ISPathFindAction:pathToVehicleArea(other, {}, "Engine"))
workUntilDone(other)
check("other walks stay as they are", other.x == 9.5 and other.y == 9.5, other.x)
